extends Control
## Touch "look" area. Dragging anywhere inside this control rotates the camera
## by feeding the drag delta to GameInput. Used on the right side of the screen
## on mobile; harmless on desktop (desktop uses mouse capture instead).

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		GameInput.add_look(event.relative)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		GameInput.add_look(event.relative)
