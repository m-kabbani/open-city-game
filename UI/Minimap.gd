extends Control
## Lightweight 2D minimap. Draws the neighborhood's flat footprints (read from
## the world builder) centered on the player, north-up, with a rotating heading
## arrow. No second 3D viewport is rendered, so it stays cheap on mobile/HTML5.

@export var view_range: float = 130.0   ## Metres shown across the minimap width.
@export var ground_color: Color = Color(0.30, 0.36, 0.26, 1.0)
@export var road_color: Color = Color(0.16, 0.16, 0.18, 1.0)
@export var building_color: Color = Color(0.72, 0.72, 0.74, 1.0)
@export var player_color: Color = Color(0.20, 0.75, 1.0, 1.0)
@export var border_color: Color = Color(0.0, 0.0, 0.0, 0.5)

var _world: Node = null
var _player: Node3D = null
var _buildings: Array = []
var _roads: Array = []


func _ready() -> void:
	var scene := get_tree().current_scene
	if scene:
		_player = scene.get_node_or_null("Player")
		_world = scene.get_node_or_null("World")
	_fetch_footprints()


func _process(_delta: float) -> void:
	# The map is player-centered and updates every frame.
	queue_redraw()


func _fetch_footprints() -> void:
	if _world:
		_buildings = _world.building_footprints
		_roads = _world.road_footprints


func _draw() -> void:
	var box := size
	var center := box * 0.5

	# Background.
	draw_rect(Rect2(Vector2.ZERO, box), ground_color, true)

	if _player == null:
		return
	if _buildings.is_empty():
		_fetch_footprints()

	var player_pos := Vector2(_player.global_position.x, _player.global_position.z)
	var px_per_m := box.x / view_range

	# World metres -> minimap pixels, centered on the player (north-up).
	draw_set_transform(center, 0.0, Vector2(px_per_m, px_per_m))
	for rect in _roads:
		draw_rect(Rect2((rect as Rect2).position - player_pos, (rect as Rect2).size), road_color, true)
	for rect in _buildings:
		draw_rect(Rect2((rect as Rect2).position - player_pos, (rect as Rect2).size), building_color, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Player heading arrow at the centre.
	var facing := Vector2(0.0, -1.0)
	if _player.has_method("get_facing_direction"):
		var f: Vector2 = _player.get_facing_direction()
		if f.length() > 0.01:
			facing = f.normalized()
	var side := Vector2(-facing.y, facing.x)
	var tip := center + facing * 9.0
	var left := center - facing * 6.0 + side * 5.0
	var right := center - facing * 6.0 - side * 5.0
	draw_colored_polygon(PackedVector2Array([tip, left, right]), player_color)

	# Frame.
	draw_rect(Rect2(Vector2.ZERO, box), border_color, false, 2.0)
