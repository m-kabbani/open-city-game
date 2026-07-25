extends CanvasLayer
## Glue for the on-screen mobile controls. Forwards button events to GameInput
## and hides the whole overlay on non-touch desktop platforms (where keyboard
## and mouse are used instead).

func _ready() -> void:
	# Show touch controls only where a touchscreen is available. Web builds on a
	# phone report a touchscreen; desktop browsers and PCs do not.
	visible = DisplayServer.is_touchscreen_available()


func _on_jump_button_button_down() -> void:
	GameInput.request_jump()


func _on_run_button_button_down() -> void:
	GameInput.run_button = true


func _on_run_button_button_up() -> void:
	GameInput.run_button = false
