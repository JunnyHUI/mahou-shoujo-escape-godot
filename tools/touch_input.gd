extends SceneTree

func finger(id: int, at: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	event.canceled = canceled
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func drag(id: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(button: Control) -> void:
	var at := button.get_global_rect().get_center()
	finger(0,at,true)
	finger(0,at,false)
