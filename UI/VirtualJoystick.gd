extends Control
## On-screen virtual joystick for touch (and mouse) movement input.
##
## Dynamic style: the joystick base appears wherever the player first touches
## inside this control, which feels natural on phones. The resulting direction
## is written to GameInput.joystick_vector for the player to read.
## Drawn with primitives only — no textures required.

@export var max_radius: float = 90.0     ## Max knob travel from the base centre.
@export var base_color: Color = Color(1, 1, 1, 0.15)
@export var knob_color: Color = Color(1, 1, 1, 0.45)

var _active: bool = false
var _pointer_id: int = -1                # Touch index (-1 = mouse).
var _center: Vector2 = Vector2.ZERO
var _knob: Vector2 = Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and not _active:
			_start(event.position, event.index)
		elif not event.pressed and _active and event.index == _pointer_id:
			_stop()
	elif event is InputEventScreenDrag and _active and event.index == _pointer_id:
		_move(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and not _active:
			_start(event.position, -1)
		elif not event.pressed and _active and _pointer_id == -1:
			_stop()
	elif event is InputEventMouseMotion and _active and _pointer_id == -1:
		_move(event.position)


func _start(pos: Vector2, id: int) -> void:
	_active = true
	_pointer_id = id
	_center = pos
	_knob = pos
	queue_redraw()


func _move(pos: Vector2) -> void:
	var offset := pos - _center
	_knob = _center + offset.limit_length(max_radius)
	var normalized := (_knob - _center) / max_radius
	# Screen-up is negative Y; expose it as "forward +".
	GameInput.joystick_vector = Vector2(normalized.x, -normalized.y)
	queue_redraw()


func _stop() -> void:
	_active = false
	_pointer_id = -1
	GameInput.joystick_vector = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	if not _active:
		return
	draw_circle(_center, max_radius, base_color)
	draw_circle(_knob, max_radius * 0.45, knob_color)
