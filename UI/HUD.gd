extends CanvasLayer
## Minimal heads-up display: the contextual "Press E to ..." prompt and, on
## touch devices, an interact button that maps to the same action. Decoupled
## from gameplay - the player finds it via the "hud" group and calls
## show_prompt() / hide_prompt().

@onready var _label: Label = $Prompt
@onready var _button: Button = $InteractButton


func _ready() -> void:
	add_to_group("hud")
	hide_prompt()


func show_prompt(text: String) -> void:
	_label.text = text
	_label.visible = true
	_button.visible = DisplayServer.is_touchscreen_available()


func hide_prompt() -> void:
	_label.visible = false
	_button.visible = false


func _on_interact_button_pressed() -> void:
	GameInput.request_interact()
