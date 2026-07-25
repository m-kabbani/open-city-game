extends AnimatableBody3D
class_name TrafficCar
## One ambient AI car. Follows a shared Curve3D loop at a moderate speed, eases
## its heading toward the path so corners look smooth, and loops forever. A
## forward raycast detects the car ahead (other traffic OR the player's car) and
## scales speed down to keep spacing / stop briefly - no pathfinding involved.
##
## It is an AnimatableBody3D so it is a solid, kinematic obstacle the player can
## coexist with (drive around, get blocked by) without any physics simulation.

@export var speed: float = 7.0            ## Cruising speed (m/s).
@export var acceleration: float = 6.0
@export var steer_smoothness: float = 4.0 ## Higher = snappier cornering.
@export var stop_distance: float = 3.5    ## Full stop when the car ahead is this close.
@export var slow_distance: float = 8.0    ## Start slowing at this distance.

var _curve: Curve3D
var _length: float = 0.0
var _offset: float = 0.0
var _current_speed: float = 0.0

@onready var _ray: RayCast3D = $ForwardRay


func _ready() -> void:
	_ray.add_exception(self)


## Assign this car to a loop, starting at a distance offset along it.
func setup(curve: Curve3D, start_offset: float) -> void:
	_curve = curve
	_length = curve.get_baked_length()
	_offset = fmod(start_offset, _length)
	_apply_transform(0.0)


func _physics_process(delta: float) -> void:
	if _curve == null:
		return

	# Slow down / stop for whatever is ahead (traffic or the player's vehicle).
	var target_speed := speed
	if _ray.is_colliding():
		var dist := global_position.distance_to(_ray.get_collision_point())
		var factor := clampf((dist - stop_distance) / (slow_distance - stop_distance), 0.0, 1.0)
		target_speed = speed * factor

	_current_speed = move_toward(_current_speed, target_speed, acceleration * delta)
	_offset = fmod(_offset + _current_speed * delta, _length)
	_apply_transform(delta)


## Sample the loop for position and face along it. With delta > 0 the heading is
## eased for smooth cornering; delta == 0 snaps (used for initial placement).
func _apply_transform(delta: float) -> void:
	var pos := _curve.sample_baked(_offset)
	var ahead := _curve.sample_baked(fmod(_offset + 1.5, _length))
	var direction := ahead - pos
	direction.y = 0.0

	global_position = pos
	if direction.length() > 0.01:
		var target_yaw := atan2(-direction.x, -direction.z)   # car front = -Z
		if delta > 0.0:
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(steer_smoothness * delta, 0.0, 1.0))
		else:
			rotation.y = target_yaw
