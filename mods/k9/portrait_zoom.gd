extends CanvasLayer

func _ready() -> void:
	name = "K9Zoom"
	layer = 90
	hide()
	set_process_input(false)
	visibility_changed.connect(func(): set_process_input(visible))

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		hide()
