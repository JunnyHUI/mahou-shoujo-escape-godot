extends Button

const Face := preload("res://factory/command_face.gd")
const Style := Face.Style

signal swap_requested(source: Button, destination: Button)
signal charge_started
signal charge_released

const HOLD_SECONDS := 0.2
var charge_slot := false
var _waiting := false
var _charging := false
var _elapsed := 0.0
var _targeted := false
var aiming := false:
	set(value):
		aiming = value
		queue_redraw()
var _remaining := 0.0
var _full := 1.0
var _charges := false
var _cast_tween: Tween
var _pulse := 0.0
var _show_state := false
var _named := false

func _ready() -> void:
	set_process(false)
	mouse_exited.connect(_clear_target)

func fit_tile(tile: Vector2, split: bool) -> void:
	custom_minimum_size = tile
	var edge := 42 if _named else 56
	var top := 17 if _named else 23
	var bottom := 47 if _named else 25
	var left := 2.0
	var right := 2.0
	if split and _named:
		# Leave the middle line free for the timer or success chance.
		edge = 16 if _show_state else clampi(int(tile.x) - 52, 18, 30)
		edge = mini(edge, int(tile.x) - 40)
		top = 1
		bottom = 33 if _show_state else 21
		left = 10
		right = clampf(tile.x - left - edge, 2, 44)
	elif split:
		edge = clampi(int(tile.x) - 39, 23, 42)
		top = 5
		bottom = 2
		right = minf(tile.x - edge - left, 36)
	add_theme_constant_override("icon_max_width", edge)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := get_theme_stylebox(state) as StyleBoxFlat
		box.content_margin_top = top
		box.content_margin_bottom = bottom
		box.content_margin_left = left
		box.content_margin_right = right

func set_layout(named: bool, with_state: bool) -> void:
	if _named == named and _show_state == with_state: return
	_named = named
	_show_state = with_state
	fit_tile(custom_minimum_size, custom_minimum_size.y < Face.CommandHeight)

func glyph_center() -> Vector2:
	var skin := get_theme_stylebox("normal")
	return (skin.get_offset() + (size - skin.get_minimum_size()) * .5).round()

func _gui_input(event: InputEvent) -> void:
	if not charge_slot or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_waiting = not disabled
		_elapsed = 0.0
		# The number corner remains a drag handle even after a long press.
		set_process(_waiting and not Rect2(0, 0, 22, 22).has_point(event.position))
	else:
		if _waiting and not event.canceled and not disabled and Rect2(Vector2.ZERO, size).has_point(event.position):
			charge_started.emit()
			charge_released.emit()
		elif _charging:
			charge_released.emit()
		_clear_press()

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= HOLD_SECONDS:
		_waiting = false
		_charging = not disabled
		set_process(false)
		if _charging:
			charge_started.emit()

func _clear_press() -> void:
	set_process(false)
	_waiting = false
	_charging = false

func _get_drag_data(_at_position: Vector2) -> Variant:
	if _charging or get_tree().paused:
		return null
	_clear_press()
	var preview := Control.new()
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glyph := TextureRect.new()
	glyph.texture = icon
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.modulate = Style.Paper
	glyph.size = Vector2(44, 44)
	glyph.position = -glyph.size * 0.5
	preview.add_child(glyph)
	set_drag_preview(preview)
	return self

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var accepts: bool = data is Button and data != self and data.get_parent() == get_parent() and not get_tree().paused
	if accepts != _targeted:
		_targeted = accepts
		queue_redraw()
	return accepts

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(at_position, data):
		swap_requested.emit(data, self)

func _clear_target() -> void:
	if _targeted:
		_targeted = false
		queue_redraw()

func set_remaining(left: float, full: float, charges: bool) -> void:
	if _remaining == left: return
	_remaining = left
	_full = full
	_charges = charges
	queue_redraw()

func remaining_hint() -> String:
	if _remaining <= 0.0: return ""
	return ("剩余 %d 次" if _charges else "剩余 %d 秒") % ceili(_remaining)

func pulse() -> void:
	if _cast_tween: _cast_tween.kill()
	_cast_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_cast_tween.tween_method(_cast_frame, 0.0, 1.0, 0.055)
	_cast_tween.tween_method(_cast_frame, 1.0, 0.0, 0.19)

func _cast_frame(strength: float) -> void:
	_pulse = strength
	queue_redraw()

func _draw() -> void:
	# The button and its drag handle stay fixed as the cast briefly lights the glyph.
	if _pulse > 0.0:
		var center := glyph_center()
		var edge := get_theme_constant("icon_max_width") * (1.0 + _pulse * 0.12)
		var radius := edge * 0.5 + 1.0 + 3.0 * (1.0 - _pulse)
		for side in [0.0, PI]:
			draw_arc(center, radius, side - 0.69, side + 0.69, 16, Color(Style.Mint, _pulse), 1.5, true)
		draw_texture_rect(icon, Rect2(center - Vector2.ONE * edge * 0.5, Vector2.ONE * edge), false, Color(1.3, 1.55, 1.5, _pulse))
	if _remaining > 0.0:
		var track := Rect2(3, size.y - 6, size.x - 6, 4)
		draw_rect(track, Face.Track)
		var fill := track
		fill.size.x = maxf(1.0, roundf(track.size.x * _remaining / _full))
		if _charges:
			draw_rect(fill, Style.Mint)
			for i in range(1, int(_full)):
				draw_rect(Rect2(roundf(track.position.x + i * track.size.x / _full) - 1, track.position.y, 2, 4), Face.Track)
		else:
			draw_rect(fill, Style.Gold if _remaining <= minf(10.0, _full * 0.2) else Style.Mint)
			draw_rect(Rect2(fill.end.x - 1, track.position.y, 1, 4), Color.WHITE)
	if aiming:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-1), Style.Gold, false, 2.0)
	elif _targeted:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-2), Style.Mint, false, 2.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_clear_target()
	elif what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_press()
		if is_inside_tree() and get_viewport().gui_get_drag_data() == self:
			get_viewport().gui_cancel_drag()
