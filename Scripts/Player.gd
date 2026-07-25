extends CharacterBody3D
## Third-person player controller with a modern GTA/PUBG-style camera.
##
## Movement is camera-relative: the player moves in the direction the camera
## faces, and the visual model smoothly rotates to face that direction.
##
## The camera rig is a SpringArm3D so it never clips through buildings or the
## ground, and the rig follows the player with a little positional lag while the
## look rotation stays instant for responsive aiming. Mouse-wheel zooms.

@export_group("Movement")
@export var walk_speed: float = 4.0
@export var run_speed: float = 8.0
@export var jump_velocity: float = 7.5
@export var acceleration: float = 12.0
@export var rotation_speed: float = 12.0

@export_group("Camera Look")
@export var mouse_sensitivity: float = 0.003
@export var touch_sensitivity: float = 0.006
@export var min_pitch: float = -1.2   ## Lowest camera angle (radians), avoids flipping.
@export var max_pitch: float = 0.5    ## Highest camera angle (radians), avoids flipping.

@export_group("Camera Rig")
@export var camera_height: float = 1.5   ## Height of the look target above the player origin.
@export var camera_lag_speed: float = 12.0   ## Higher = tighter follow, lower = more lag.

@export_group("Smart Camera")
@export var free_look_return_delay: float = 1.5   ## Idle seconds before re-centering.
@export var recenter_speed: float = 4.0           ## How fast the camera returns behind.
@export var resting_pitch: float = -0.35          ## Pitch the camera returns to.

@export_group("Camera Zoom")
@export var zoom_min: float = 2.0
@export var zoom_max: float = 8.0
@export var zoom_default: float = 5.0
@export var zoom_step: float = 0.5       ## Distance change per mouse-wheel notch.
@export var zoom_lerp_speed: float = 10.0

# Gravity is pulled from the project settings so tuning stays in one place.
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 18.0)

var _yaw: float = 0.0
var _pitch: float = -0.35
var _zoom_target: float = 5.0

# Smart camera: seconds since the last look input (drives auto re-centering).
var _look_idle_time: float = 0.0
var _mouse_looked: bool = false

# Vehicle interaction state.
enum State { ON_FOOT, DRIVING }
var _state: int = State.ON_FOOT
var _vehicles_in_range: Array = []
var _current_vehicle: Node = null

@onready var _camera_rig: Node3D = $CameraRig
@onready var _spring_arm: SpringArm3D = $CameraRig/SpringArm3D
@onready var _model: CharacterAnimator = $Model
@onready var _collision: CollisionShape3D = $Collision
@onready var _camera: Camera3D = $CameraRig/SpringArm3D/Camera3D
var _hud: Node = null


func _ready() -> void:
	_zoom_target = zoom_default
	_spring_arm.spring_length = zoom_default
	# Don't let the spring arm collide with the player's own body.
	_spring_arm.add_excluded_object(get_rid())
	# Snap the (top-level) rig into place so it doesn't ease in from the origin.
	_camera_rig.global_position = _look_target()
	_camera_rig.rotation = Vector3(_pitch, _yaw, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _state == State.DRIVING:
		return
	# Desktop mouse-look while the mouse is captured.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * mouse_sensitivity
		_pitch -= event.relative.y * mouse_sensitivity
		_mouse_looked = true
	elif event is InputEventMouseButton and event.pressed \
			and not DisplayServer.is_touchscreen_available():
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom_target = clampf(_zoom_target - zoom_step, zoom_min, zoom_max)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_target = clampf(_zoom_target + zoom_step, zoom_min, zoom_max)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				# Click to capture the mouse for look control.
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Escape releases the mouse.
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if _state == State.DRIVING:
		_update_driving()
		return
	_update_look(delta)
	_update_camera_rig(delta)
	_update_movement(delta)
	_update_interaction()


## Applies look input, clamps the pitch, and smart-recenters the camera behind
## the player after a short idle. Yaw is free (360 degrees); pitch is limited to
## avoid flipping.
func _update_look(delta: float) -> void:
	var look := GameInput.consume_look()
	var had_input := _mouse_looked or look != Vector2.ZERO
	_mouse_looked = false

	_yaw -= look.x * touch_sensitivity
	_pitch -= look.y * touch_sensitivity
	_pitch = clampf(_pitch, min_pitch, max_pitch)

	# Track idle time and, once past the delay, ease the camera back behind the
	# player (heading + resting pitch) for a modern open-world feel.
	if had_input:
		_look_idle_time = 0.0
	else:
		_look_idle_time += delta
		if _look_idle_time >= free_look_return_delay:
			var w := clampf(recenter_speed * delta, 0.0, 1.0)
			_yaw = lerp_angle(_yaw, _model.rotation.y, w)
			_pitch = lerpf(_pitch, resting_pitch, w)


## Moves the camera rig toward the player with positional lag, applies the look
## rotation instantly, and smoothly resolves the zoom distance. The SpringArm3D
## itself keeps the camera from clipping through geometry.
func _update_camera_rig(delta: float) -> void:
	# Framerate-independent smoothing toward the look target (camera lag).
	var follow := 1.0 - exp(-camera_lag_speed * delta)
	_camera_rig.global_position = _camera_rig.global_position.lerp(_look_target(), follow)
	_camera_rig.rotation = Vector3(_pitch, _yaw, 0.0)

	# Smooth zoom.
	var zoom := clampf(zoom_lerp_speed * delta, 0.0, 1.0)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, _zoom_target, zoom)


func _update_movement(delta: float) -> void:
	# Gravity.
	if not is_on_floor():
		velocity.y -= _gravity * delta

	# Jump (keyboard action or on-screen button), only while grounded.
	if is_on_floor() and (Input.is_action_just_pressed("jump") or GameInput.consume_jump()):
		velocity.y = jump_velocity

	# Camera-relative movement direction.
	var move := _get_movement_input()
	var input_dir := Vector3(move.x, 0.0, -move.y)
	var direction := Basis(Vector3.UP, _yaw) * input_dir

	var running := Input.is_action_pressed("run") or GameInput.run_button
	var speed := run_speed if running else walk_speed
	var target := direction * speed

	# Smoothly accelerate the horizontal velocity toward the target.
	var t := clampf(acceleration * delta, 0.0, 1.0)
	velocity.x = lerpf(velocity.x, target.x, t)
	velocity.z = lerpf(velocity.z, target.z, t)

	# Rotate the visual model toward the movement direction (model front = -Z).
	if direction.length() > 0.05:
		var target_angle := atan2(-direction.x, -direction.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, target_angle, clampf(rotation_speed * delta, 0.0, 1.0))

	move_and_slide()

	# Drive the procedural idle/walk/run animation from the resulting speed.
	_model.animate(delta, Vector2(velocity.x, velocity.z).length())


## World-space point the camera rig eases toward (player position + eye height).
func _look_target() -> Vector3:
	return global_position + Vector3.UP * camera_height


## Combined movement input from keyboard and the virtual joystick.
## Returns a vector where x = strafe (right +) and y = forward (+).
func _get_movement_input() -> Vector2:
	var keys := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# get_vector's y is +1 when "move_back" is pressed, so negate for "forward +".
	var move := Vector2(keys.x, -keys.y)
	move += GameInput.joystick_vector
	return move.limit_length(1.0)


## The character's facing as a 2D direction on the ground plane (x = world X,
## y = world Z). Used by the minimap to draw the heading arrow.
func get_facing_direction() -> Vector2:
	return Vector2(-sin(_model.rotation.y), -cos(_model.rotation.y))


# --- Vehicle interaction -------------------------------------------------------

## On foot: offer to enter the nearest vehicle in range.
func _update_interaction() -> void:
	_current_vehicle = _nearest_vehicle()
	if _current_vehicle:
		_set_prompt("Press E to enter vehicle")
	else:
		_clear_prompt()

	if _current_vehicle and _interact_pressed():
		_enter_vehicle(_current_vehicle)


## While driving: only listen for the exit request.
func _update_driving() -> void:
	_set_prompt("Press E to exit vehicle")
	if _interact_pressed():
		_exit_vehicle()


func _interact_pressed() -> bool:
	return Input.is_action_just_pressed("interact") or GameInput.consume_interact()


func _enter_vehicle(vehicle: Node) -> void:
	_state = State.DRIVING
	_current_vehicle = vehicle
	_model.visible = false
	# Disable player collision while riding (deferred: we're inside physics).
	_collision.set_deferred("disabled", true)
	velocity = Vector3.ZERO
	vehicle.start_drive()


func _exit_vehicle() -> void:
	var exit_xform: Transform3D = _current_vehicle.get_exit_transform()
	_current_vehicle.stop_drive()

	global_position = exit_xform.origin
	velocity = Vector3.ZERO
	_model.visible = true
	_collision.set_deferred("disabled", false)
	_camera.current = true

	# Return the camera behind the freshly-placed player and snap the rig to it
	# so it doesn't pan across the map from where it was left.
	_yaw = _model.rotation.y
	_look_idle_time = free_look_return_delay
	_camera_rig.global_position = _look_target()
	_camera_rig.rotation = Vector3(_pitch, _yaw, 0.0)

	_current_vehicle = null
	_state = State.ON_FOOT
	_clear_prompt()


func _nearest_vehicle() -> Node:
	var best: Node = null
	var best_dist := INF
	for vehicle in _vehicles_in_range:
		if not is_instance_valid(vehicle):
			continue
		var dist := global_position.distance_to(vehicle.global_position)
		if dist < best_dist:
			best_dist = dist
			best = vehicle
	return best


func _on_interact_area_body_entered(body: Node3D) -> void:
	if body.is_in_group("vehicles") and not _vehicles_in_range.has(body):
		_vehicles_in_range.append(body)


func _on_interact_area_body_exited(body: Node3D) -> void:
	_vehicles_in_range.erase(body)


func _get_hud() -> Node:
	if _hud == null or not is_instance_valid(_hud):
		_hud = get_tree().get_first_node_in_group("hud")
	return _hud


func _set_prompt(text: String) -> void:
	var hud := _get_hud()
	if hud and hud.has_method("show_prompt"):
		hud.show_prompt(text)


func _clear_prompt() -> void:
	var hud := _get_hud()
	if hud and hud.has_method("hide_prompt"):
		hud.hide_prompt()
