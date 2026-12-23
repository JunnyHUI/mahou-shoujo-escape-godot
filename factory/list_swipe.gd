extends RefCounted

const MaxRows := 5
const Slop := 10.0
var start := Vector2.INF
var offset := 0.0
var scrolling := false

static func style(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 9
	var grip := StyleBoxFlat.new()
	grip.bg_color = Color("#91d6c6")
	grip.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("grabber", grip)

func begin(point: Vector2, bar: VScrollBar) -> void:
	start = point
	offset = bar.value
	scrolling = false

func move(point: Vector2, bar: VScrollBar) -> void:
	if not scrolling and start.distance_to(point) <= Slop: return
	scrolling = true
	var target := offset + start.y - point.y
	bar.value = roundf(target)
	# Allow reversing immediately after reaching either edge.
	if target < bar.min_value or target > bar.max_value - bar.page:
		offset = bar.value
		start = point

# Use canvas coordinates because a scrolled button moves under the finger.
# Only a completed tap returns its starting point in the control's local space.
func tap(control: Control, bar: VScrollBar, event: InputEvent) -> Vector2:
	if event.device != InputEvent.DEVICE_ID_EMULATION or not event is InputEventMouse:
		return Vector2.INF
	var point: Vector2 = control.get_global_transform() * event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		control.accept_event()
		if event.pressed:
			begin(point, bar)
		else:
			var origin := start
			start = Vector2.INF
			if not event.canceled and not scrolling and origin.distance_to(point) <= Slop:
				return control.get_global_transform().affine_inverse() * origin
	elif event is InputEventMouseMotion and start.is_finite():
		control.accept_event()
		move(point, bar)
	return Vector2.INF

# ItemList normally selects on press. Commit only when both ends hit the same row.
func item_tap(event: InputEvent, list: ItemList, reselect := false) -> void:
	var origin := tap(list, list.get_v_scroll_bar(), event)
	if not origin.is_finite() or not Rect2(Vector2.ZERO, list.size).has_point(event.position): return
	var index := list.get_item_at_position(event.position, true)
	if index < 0 or list.get_item_at_position(origin, true) != index: return
	if not reselect and list.is_selected(index): return
	list.select(index)
	list.item_selected.emit(index)
