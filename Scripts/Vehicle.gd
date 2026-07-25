extends CharacterBody3D
## Simple, self-contained drivable vehicle (MVP).
##
## Each vehicle owns everything about itself: arcade driving, its own chase
## camera (collision-avoiding SpringArm3D), and the seat/exit markers. The player
## only calls start_drive() / stop_drive() / get_exit_transform(), so dropping
## more Vehicle instances into the scene "just works" - no shared code to change.
##
## Deliberately excluded (per scope): traffic, NPCs, damage, fuel, sound and
## advanced physics. Driving is intentionally arcade-simple.

@export var max_speed: float = 14.0
@export var acceleration: float = 8.0
@export var braking: float = 16.0
@export var steer_speed: float = 1.6      ## Turn rate (rad/s) at speed.

@export_group("Chase Camera")
@export var cam_height: float = 3.0        ## Rig height above the car (m).
@export var cam_distance: float = 11.0     ## Distance behind the car (m).
@export var cam_pitch: float = -0.55       ## Downward tilt (radians).
@export var cam_follow_lag: float = 6.0    ## Position smoothing (higher = tighter).
@export var cam_yaw_lag: float = 4.0       ## Heading smoothing (higher = tighter).

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 18.0)
var _active: bool = false
var _speed: float = 0.0
var _cam_yaw: float = 0.0

@onready var _camera: Camera3D = $CameraRig/SpringArm3D/Camera3D
@onready var _cam_rig: Node3D = $CameraRig
@onready var _cam_spring: SpringArm3D = $CameraRig/SpringArm3D
@onready var _exit_marker: Marker3D = $DriverExit
@onready var _passenger_marker: Marker3D = $PassengerExit


func _ready() -> void:
	add_to_group("vehicles")
	# High, distant, collision-avoiding chase arm; exclude the car itself.
	_cam_spring.spring_length = cam_distance
	_cam_spring.add_excluded_object(get_rid())
	# Snap the top-level rig into place so it doesn't ease in from the origin.
	_cam_yaw = rotation.y
	_cam_rig.global_position = global_position + Vector3.UP * cam_height
	_cam_rig.rotation = Vector3(cam_pitch, _cam_yaw, 0.0)


## Called by the player when they get in.
func start_drive() -> void:
	_active = true
	_camera.current = true


## Called by the player when they get out.
func stop_drive() -> void:
	_active = false


## Where to place the player when they exit. Prefers the driver's side, but
## falls back to the passenger side if the driver's side is blocked by a wall,
## building or another car. The vehicle itself is never moved or recreated.
func get_exit_transform() -> Transform3D:
	for marker in [_exit_marker, _passenger_marker]:
		if _is_exit_clear(marker.global_transform.origin):
			return marker.global_transform
	# Both sides blocked: least-bad fallback (driver's side).
	return _exit_marker.global_transform


## True if a person-sized space at `pos` is free of obstacles. The test sphere
## sits at torso height so the ground plane is ignored; the vehicle is excluded.
func _is_exit_clear(pos: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.45
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.transform = Transform3D(Basis(), pos + Vector3.UP * 1.0)
	params.collision_mask = 1
	params.exclude = [get_rid()]
	return space.intersect_shape(params, 1).is_empty()


func _physics_process(delta: float) -> void:
	# Gravity keeps the car resting on the ground whether driven or parked.
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if _active:
		_drive(delta)
	else:
		# Roll to a stop when unoccupied.
		_speed = move_toward(_speed, 0.0, braking * delta)
		_apply_planar_velocity()

	move_and_slide()
	_update_camera(delta)


## Smoothly follows the car from a high, distant, downward angle. The rig eases
## its position and heading (camera lag) while the SpringArm3D keeps it clear of
## walls. This is the same rig used whether parked or driven, so it is already in
## place the instant the player enters.
func _update_camera(delta: float) -> void:
	var target := global_position + Vector3.UP * cam_height
	var pos_weight := 1.0 - exp(-cam_follow_lag * delta)
	_cam_rig.global_position = _cam_rig.global_position.lerp(target, pos_weight)

	var yaw_weight := 1.0 - exp(-cam_yaw_lag * delta)
	_cam_yaw = lerp_angle(_cam_yaw, rotation.y, yaw_weight)
	_cam_rig.rotation = Vector3(cam_pitch, _cam_yaw, 0.0)


func _drive(delta: float) -> void:
	# Reuse the shared movement input so keyboard and the mobile joystick both work.
	var throttle := Input.get_axis("move_back", "move_forward") + GameInput.joystick_vector.y
	var steer := Input.get_axis("move_left", "move_right") + GameInput.joystick_vector.x
	throttle = clampf(throttle, -1.0, 1.0)
	steer = clampf(steer, -1.0, 1.0)

	var target_speed := throttle * max_speed
	var rate := acceleration if absf(target_speed) >= absf(_speed) else braking
	_speed = move_toward(_speed, target_speed, rate * delta)

	# Steer only while rolling; scale by speed and invert when reversing.
	if absf(_speed) > 0.2:
		var speed_factor := clampf(absf(_speed) / max_speed, 0.2, 1.0)
		rotation.y -= steer * steer_speed * delta * signf(_speed) * speed_factor

	_apply_planar_velocity()


func _apply_planar_velocity() -> void:
	var forward := -transform.basis.z
	velocity.x = forward.x * _speed
	velocity.z = forward.z * _speed
