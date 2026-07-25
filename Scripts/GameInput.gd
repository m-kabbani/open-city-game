extends Node
## Autoloaded input hub (singleton).
##
## Unifies input coming from the keyboard/mouse and from the on-screen mobile
## controls (virtual joystick, look area, action buttons). Gameplay code reads
## from here so it never needs to care where the input originated. Adding new
## input sources later (gamepad, remapping, etc.) touches only this file.

## Movement from the virtual joystick. x = right, y = forward (screen-up).
var joystick_vector: Vector2 = Vector2.ZERO

## Held state of the on-screen RUN button.
var run_button: bool = false

# Edge-triggered / accumulated values are consumed once per frame by the reader.
var _jump_requested: bool = false
var _interact_requested: bool = false
var _look_delta: Vector2 = Vector2.ZERO


## Called by the on-screen JUMP button.
func request_jump() -> void:
	_jump_requested = true


## Returns true once if a jump was requested since the last call.
func consume_jump() -> bool:
	var requested := _jump_requested
	_jump_requested = false
	return requested


## Called by the on-screen interact (E) button.
func request_interact() -> void:
	_interact_requested = true


## Returns true once if interact was requested since the last call.
func consume_interact() -> bool:
	var requested := _interact_requested
	_interact_requested = false
	return requested


## Called by the touch "look" area to rotate the camera.
func add_look(delta: Vector2) -> void:
	_look_delta += delta


## Returns the accumulated look delta and resets it.
func consume_look() -> Vector2:
	var delta := _look_delta
	_look_delta = Vector2.ZERO
	return delta
