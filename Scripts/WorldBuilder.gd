extends Node3D
## Builds the mapped neighborhood: the area inside the red boundary of the
## Google Maps reference (a ~190 m x 140 m block cut by an irregular street
## grid), now with low-poly street furniture (sidewalks + curbs) and buildings
## detailed with doors, windows and roof variations.
##
## The layout is an approximation, not a GIS trace. Everything is data-driven
## below (road-line arrays + per-block fill) so this world can later be swapped
## for real geographic geometry without touching the player, camera or input.
##
## The builder also records flat footprints (building_footprints / road_footprints)
## that the minimap reads to draw the map - no second 3D render required.
##
## Coordinate convention (matches the screenshot):
##   +X = east  (right),  +Z = south (down).  Origin = neighborhood centre.
##   Scale estimated from the map's 20 m bar: ~0.2 m per pixel.

# --- Street grid (world metres) ------------------------------------------------
const X_LINES: Array = [-88.0, -64.0, -24.0, 8.0, 39.0, 90.0]
const X_WIDTHS: Array = [8.0, 6.0, 6.0, 6.0, 9.0, 8.0]   # 9.0 = the major road
const Z_LINES: Array = [-64.0, -29.0, 0.0, 39.0, 66.0]
const Z_WIDTHS: Array = [8.0, 6.0, 6.0, 6.0, 8.0]

const ROAD_Y: float = 0.03
const ROAD_HEIGHT: float = 0.05
const ROAD_OVERLAP: float = 8.0
const FLOOR_HEIGHT: float = 3.0
const CURB_TOP: float = 0.10          # Curb height above the road (metres).
const SIDEWALK_TOP: float = 0.08
const SIDEWALK_INSET: float = 0.6     # Curb width exposed around the sidewalk.

@export var random_seed: int = 20260725
@export var min_floors: int = 2
@export var max_floors: int = 5
@export var target_building_size: float = 16.0
@export var building_gap: float = 2.0
@export var block_margin: float = 1.5
@export var courtyard_chance: float = 0.15
@export var empty_block_chance: float = 0.10

# Flat footprints for the minimap (Rect2 in world XZ; position = top-left corner).
var building_footprints: Array[Rect2] = []
var road_footprints: Array[Rect2] = []

var _road_material: Material = preload("res://Materials/road.tres")
var _building_material: Material = preload("res://Materials/building.tres")
var _sidewalk_material: Material = preload("res://Materials/sidewalk.tres")
var _curb_material: Material = preload("res://Materials/curb.tres")
var _window_material: Material = preload("res://Materials/window.tres")
var _door_material: Material = preload("res://Materials/door.tres")
var _roof_material: Material = preload("res://Materials/roof.tres")

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = random_seed
	_build_roads()
	_build_blocks()


# --- Roads ---------------------------------------------------------------------

func _build_roads() -> void:
	var z_min: float = Z_LINES.front()
	var z_max: float = Z_LINES.back()
	var x_min: float = X_LINES.front()
	var x_max: float = X_LINES.back()

	# Vertical roads (run north-south).
	for i in X_LINES.size():
		var center := Vector3(X_LINES[i], ROAD_Y, (z_min + z_max) * 0.5)
		var size := Vector3(X_WIDTHS[i], ROAD_HEIGHT, (z_max - z_min) + ROAD_OVERLAP)
		_spawn_road(center, size)

	# Horizontal roads (run east-west).
	for j in Z_LINES.size():
		var center := Vector3((x_min + x_max) * 0.5, ROAD_Y, Z_LINES[j])
		var size := Vector3((x_max - x_min) + ROAD_OVERLAP, ROAD_HEIGHT, Z_WIDTHS[j])
		_spawn_road(center, size)


## A flat, non-colliding road slab. The player walks on the ground plane, so
## roads and pavements need no collision; they are the walkable visual surface.
func _spawn_road(center: Vector3, size: Vector3) -> void:
	_add_slab(center, size, _road_material)
	road_footprints.append(Rect2(center.x - size.x * 0.5, center.z - size.z * 0.5, size.x, size.z))


# --- Blocks: pavements + buildings --------------------------------------------

func _build_blocks() -> void:
	for c in range(X_LINES.size() - 1):
		for r in range(Z_LINES.size() - 1):
			# Parcel extent = between the inner edges of the surrounding roads.
			var px0: float = X_LINES[c] + X_WIDTHS[c] * 0.5
			var px1: float = X_LINES[c + 1] - X_WIDTHS[c + 1] * 0.5
			var pz0: float = Z_LINES[r] + Z_WIDTHS[r] * 0.5
			var pz1: float = Z_LINES[r + 1] - Z_WIDTHS[r + 1] * 0.5

			_spawn_pavement(px0, px1, pz0, pz1)

			if _rng.randf() < empty_block_chance:
				continue
			_fill_block(px0 + block_margin, px1 - block_margin, pz0 + block_margin, pz1 - block_margin)


## Raised curb slab with an inset sidewalk slab on top; the exposed curb border
## reads as the kerb around each block. Purely cosmetic (no collision).
func _spawn_pavement(px0: float, px1: float, pz0: float, pz1: float) -> void:
	var w := px1 - px0
	var d := pz1 - pz0
	if w <= 1.0 or d <= 1.0:
		return
	var cx := (px0 + px1) * 0.5
	var cz := (pz0 + pz1) * 0.5
	_add_slab(Vector3(cx, CURB_TOP * 0.5, cz), Vector3(w, CURB_TOP, d), _curb_material)
	var iw := w - SIDEWALK_INSET * 2.0
	var id := d - SIDEWALK_INSET * 2.0
	if iw > 1.0 and id > 1.0:
		_add_slab(Vector3(cx, SIDEWALK_TOP * 0.5, cz), Vector3(iw, SIDEWALK_TOP, id), _sidewalk_material)


func _fill_block(x0: float, x1: float, z0: float, z1: float) -> void:
	var width := x1 - x0
	var depth := z1 - z0
	if width < 4.0 or depth < 4.0:
		return

	var cols: int = max(1, int(round(width / target_building_size)))
	var rows: int = max(1, int(round(depth / target_building_size)))
	var cell_w := width / float(cols)
	var cell_d := depth / float(rows)

	for i in cols:
		for j in rows:
			if _rng.randf() < courtyard_chance:
				continue
			var size_x := cell_w - building_gap
			var size_z := cell_d - building_gap
			if size_x < 3.0 or size_z < 3.0:
				continue
			var pos := Vector3(x0 + (i + 0.5) * cell_w, 0.0, z0 + (j + 0.5) * cell_d)
			var floors: int = _rng.randi_range(min_floors, max_floors)
			_spawn_building(pos, Vector3(size_x, float(floors) * FLOOR_HEIGHT, size_z), floors)


# --- Buildings -----------------------------------------------------------------

## A single low-poly building: a StaticBody3D with matching box collision, plus
## door / window / roof detail meshes (no collision) parented to the body.
func _spawn_building(base_center: Vector3, size: Vector3, floors: int) -> void:
	var body := StaticBody3D.new()
	body.position = base_center + Vector3(0.0, size.y * 0.5, 0.0)

	# Neutral, low-saturation urban tint (beige / grey) per building.
	var material := _building_material.duplicate() as StandardMaterial3D
	material.albedo_color = Color.from_hsv(
		_rng.randf_range(0.07, 0.12),
		_rng.randf_range(0.04, 0.18),
		_rng.randf_range(0.55, 0.85))

	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	body.add_child(mesh)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)

	_add_building_details(body, size, floors, material)

	add_child(body)
	building_footprints.append(Rect2(
		base_center.x - size.x * 0.5, base_center.z - size.z * 0.5, size.x, size.z))


## Door on the front face, window strips on front/back per floor, random roof.
## All detail meshes are local to the body centre.
func _add_building_details(body: Node3D, size: Vector3, floors: int, tint: Material) -> void:
	var half := size * 0.5

	# Door (ground floor, front = -Z).
	var door := BoxMesh.new()
	door.size = Vector3(1.0, 2.0, 0.12)
	_add_detail(body, door, _door_material, Vector3(0.0, -half.y + 1.0, -half.z - 0.02))

	# Windows (one strip per upper floor, front and back).
	var window := BoxMesh.new()
	window.size = Vector3(maxf(size.x * 0.7, 0.5), 1.1, 0.08)
	for f in range(1, floors):
		var y := -half.y + float(f) * FLOOR_HEIGHT + 1.5
		_add_detail(body, window, _window_material, Vector3(0.0, y, -half.z - 0.02))
		_add_detail(body, window, _window_material, Vector3(0.0, y, half.z + 0.02))

	# Roof variation.
	match _rng.randi_range(0, 2):
		0:
			# Parapet cap.
			var cap := BoxMesh.new()
			cap.size = Vector3(size.x * 1.02, 0.5, size.z * 1.02)
			_add_detail(body, cap, _curb_material, Vector3(0.0, half.y + 0.1, 0.0))
		1:
			# Pyramid roof (a 4-sided cylinder rotated to align with the walls).
			var pyramid := CylinderMesh.new()
			pyramid.top_radius = 0.0
			pyramid.bottom_radius = minf(size.x, size.z) * 0.62
			pyramid.height = 2.0
			pyramid.radial_segments = 4
			_add_detail(body, pyramid, _roof_material,
				Vector3(0.0, half.y + 1.0, 0.0), Vector3(0.0, PI * 0.25, 0.0))
		2:
			# Rooftop penthouse box (reuses the building tint).
			var penthouse := BoxMesh.new()
			penthouse.size = Vector3(size.x * 0.5, 2.2, size.z * 0.5)
			_add_detail(body, penthouse, tint, Vector3(0.0, half.y + 1.1, 0.0))


# --- Primitive helpers ---------------------------------------------------------

## A flat visual slab (road / sidewalk / curb) with no collision.
func _add_slab(center: Vector3, size: Vector3, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = center
	add_child(mesh)


## A detail mesh parented to a building body (local space, no collision).
func _add_detail(body: Node3D, mesh: Mesh, material: Material, position: Vector3,
		rotation: Vector3 = Vector3.ZERO) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	instance.rotation = rotation
	body.add_child(instance)
