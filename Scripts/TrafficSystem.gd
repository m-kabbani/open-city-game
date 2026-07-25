extends Node3D
## Spawns and owns the ambient traffic. Each route is a closed loop of waypoints
## (world XZ) turned into a smooth rounded-corner Curve3D at load time, offset to
## one lane so opposing routes on the same streets read as two-way traffic. Cars
## are spread evenly along their loop and driven by TrafficCar.gd.
##
## Modular by design: add another entry to `_routes` (points, car count, lane
## offset, direction) to grow the network - nothing else needs to change. The
## waypoints follow the existing road grid from WorldBuilder; the player's own
## car spawns off these loops so it never blocks a lane.

@export var traffic_car_scene: PackedScene = preload("res://Scenes/TrafficCar.tscn")
@export var corner_rounding: float = 4.0   ## Bezier handle length at corners (m).

# Two rectangular blocks from the road grid. R1 is driven in BOTH directions on
# opposite lanes (two-way); R2 adds more life on the left side of the map.
const _R1: Array = [Vector3(8, 0, -29), Vector3(39, 0, -29), Vector3(39, 0, 39), Vector3(8, 0, 39)]
const _R2: Array = [Vector3(-64, 0, -29), Vector3(-24, 0, -29), Vector3(-24, 0, 39), Vector3(-64, 0, 39)]

# lane > 0 hugs the inside of the loop; reversed flips travel direction. Running
# R1 forward on the inside lane and reversed on the outside lane = two-way.
var _routes: Array = [
	{"points": _R1, "cars": 2, "lane": 2.0, "reversed": false},
	{"points": _R1, "cars": 2, "lane": -2.0, "reversed": true},
	{"points": _R2, "cars": 2, "lane": 2.0, "reversed": false},
]


func _ready() -> void:
	for route in _routes:
		_spawn_route(route)


func _spawn_route(route: Dictionary) -> void:
	var car_count: int = int(route["cars"])
	var points := _lane_points(route["points"], float(route.get("lane", 0.0)), bool(route.get("reversed", false)))
	if points.size() < 2 or car_count <= 0:
		return

	var curve := _build_loop_curve(points)
	var length := curve.get_baked_length()
	for i in car_count:
		var car := traffic_car_scene.instantiate() as TrafficCar
		add_child(car)
		car.setup(curve, length * float(i) / float(car_count))


## Offset the rectangle's corners toward (lane > 0) or away from (lane < 0) its
## centre to make a lane, and optionally reverse the travel direction.
func _lane_points(points: Array, lane: float, reversed: bool) -> Array:
	var center := Vector3.ZERO
	for p in points:
		center += p
	center /= float(points.size())

	var result: Array = []
	for p in points:
		var nx: float = p.x - signf(p.x - center.x) * lane
		var nz: float = p.z - signf(p.z - center.z) * lane
		result.append(Vector3(nx, p.y, nz))
	if reversed:
		result.reverse()
	return result


## Build a closed Curve3D through the waypoints with rounded corners.
func _build_loop_curve(points: Array) -> Curve3D:
	var curve := Curve3D.new()
	var n := points.size()
	for i in n:
		curve.add_point(points[i], _in_handle(points, i), _out_handle(points, i))
	curve.add_point(points[0], _in_handle(points, 0), _out_handle(points, 0))
	return curve


func _in_handle(points: Array, i: int) -> Vector3:
	var n := points.size()
	var to_prev: Vector3 = points[(i - 1 + n) % n] - points[i]
	return to_prev.normalized() * corner_rounding


func _out_handle(points: Array, i: int) -> Vector3:
	var n := points.size()
	var to_next: Vector3 = points[(i + 1) % n] - points[i]
	return to_next.normalized() * corner_rounding
