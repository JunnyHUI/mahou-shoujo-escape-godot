extends ColorRect

const Style := preload("res://factory/interface_finish.gd")
const Studio := preload("res://factory/exhibit_view.gd")
const Remote := preload("res://items/remote.gd")
const Item := preload("res://items/item.gd")
const FixtureMarks := preload("res://factory/fixture_marks.gd")
const PreviewSize := Vector2(350, 296)
const PagedSize := Vector2(350, 400)
const FacilitySize := Vector2(264, 228)
@onready var hud = get_parent()
var title := Style.label("", 28, Style.Paper, true)
var description := Style.label("", 18, Style.Paper)
var section := Style.label("", 16, Style.Quiet)
var value := Style.label("", 20, Style.Mint)
var fixture_marks := FixtureMarks.new()
var stats := HBoxContainer.new()
var measure := HBoxContainer.new()
var caption := Style.label("", 16, Style.Quiet)
var grade := Control.new()
var clock := Control.new()
var height_badge := preload("res://factory/height_badge.gd").new()
var marks := Control.new()
var exhibit := Studio.new()
var photo := TextureRect.new()
var photo_icon := TextureRect.new()
var photo_frame := CenterContainer.new()
var close_button := Button.new()
var item: Item
var pager := HBoxContainer.new()
var counter := Style.label("", 17, Style.Quiet)
var tiles: Array[Button] = []
var _items: Array[Item] = []
var _locations: Dictionary[Item, String] = {}
var _height := 0
var _index := 0
var _first := 0
var origin: Control
var panel := PanelContainer.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_level = true
	color = Color("#060b14bc")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel",Style.window())
	center.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	panel.add_child(row)
	row.add_child(exhibit)
	row.add_child(photo_frame)
	photo_frame.add_child(photo)
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.add_child(photo_icon)
	photo_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var copy := VBoxContainer.new()
	copy.custom_minimum_size.x = 404
	copy.add_theme_constant_override("separation", 10)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(copy)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	copy.add_child(heading)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.add_child(title)
	heading.add_child(counter)
	counter.hide()
	close_button.flat = true
	close_button.text = "×"
	close_button.add_theme_font_size_override("font_size", 26)
	close_button.custom_minimum_size = Vector2(46, 46)
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.accessibility_name = "关闭"
	close_button.tooltip_text = "关闭" if OS.has_feature("mobile") else "关闭　Esc"
	heading.add_child(close_button)
	close_button.pressed.connect(close)
	var location := HBoxContainer.new()
	location.add_theme_constant_override("separation", 8)
	copy.add_child(location)
	var pin := Control.new()
	pin.custom_minimum_size = Vector2(20, 24)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	location.add_child(pin)
	pin.draw.connect(func():
		pin.draw_arc(Vector2(10, 9), 6.5, PI * .76, PI * 2.24, 24, Style.Gold, 2, true)
		pin.draw_polyline(PackedVector2Array([Vector2(5, 13), Vector2(10, 21), Vector2(15, 13)]), Style.Gold, 2, true)
		pin.draw_circle(Vector2(10, 9), 2.4, Style.Gold, true, -1, true)
	)
	section.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	location.add_child(section)
	copy.add_child(HSeparator.new())
	stats.add_theme_constant_override("separation", 14)
	copy.add_child(stats)
	measure.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	measure.focus_mode = Control.FOCUS_ALL
	measure.add_theme_constant_override("separation", 10)
	stats.add_child(measure)
	for event in [measure.mouse_entered, measure.mouse_exited, measure.focus_entered, measure.focus_exited]:
		event.connect(_show_caption)
	grade.custom_minimum_size = Vector2(40, 34)
	grade.draw.connect(_grade)
	clock.custom_minimum_size = Vector2(24, 34)
	clock.draw.connect(func():
		clock.draw_circle(Vector2(12, 18), 9, Style.Mint, false, 2, true)
		clock.draw_rect(Rect2(9, 4, 6, 2), Style.Mint)
		clock.draw_polyline(PackedVector2Array([Vector2(12, 12), Vector2(12, 18), Vector2(16, 20)]), Style.Mint, 2, true)
	)
	marks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marks.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marks.custom_minimum_size.y = 10
	marks.draw.connect(_wear)
	for part in [grade, caption, clock, value, marks]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
		measure.add_child(part)
	stats.add_child(height_badge)
	fixture_marks.mount(stats, copy)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	copy.add_child(description)
	_build_pager(copy)
	hide()

func _show_caption() -> void:
	caption.visible = measure.has_focus() or get_viewport().gui_get_hovered_control() == measure
	grade.queue_redraw()

func _grade() -> void:
	if not item: return
	if measure.has_focus():
		grade.draw_style_box(Style.box(Style.Inset, Style.Highlight, 0, 0), Rect2(Vector2.ZERO, grade.size))
	if item.mixed_stack():
		for i in 3:
			grade.draw_rect(Rect2(9 + 4 * i, 12 - 3 * i, 14, 16), Style.Midnight)
			grade.draw_rect(Rect2(9 + 4 * i, 12 - 3 * i, 14, 16), Style.Quiet, false, 2)
		return
	FixtureMarks.draw_grade(grade, item.rarity)

func _build_pager(copy: VBoxContainer) -> void:
	pager.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	pager.add_theme_constant_override("separation", 6)
	copy.add_child(pager)
	pager.hide()
	_arrow(-1)
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	strip.add_theme_constant_override("separation", 6)
	pager.add_child(strip)
	var chosen := Style.box(Style.GoldWash, Style.Gold, 3, 3, 2)
	chosen.set_border_width_all(0)
	chosen.border_width_bottom = 3
	for i in 5:
		var tile := Button.new()
		tile.custom_minimum_size = Vector2(48, 56)
		tile.theme_type_variation = &"SpellSlot"
		tile.add_theme_constant_override("icon_max_width", 36)
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.expand_icon = true
		tile.toggle_mode = true
		for state in ["pressed", "hover_pressed"]:
			tile.add_theme_stylebox_override(state, chosen)
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tile.pressed.connect(func(): _browse(_first + i))
		tile.draw.connect(_tile_wear.bind(tile, i))
		strip.add_child(tile)
		tiles.append(tile)
	_arrow(1)

func _tile_wear(tile: Button, i: int) -> void:
	var tool := _items[_first + i]
	if tool.maximum_uses > 1 and not tool.stackable() and not tool.reusable:
		Style.wear_marks(tile, Rect2(5, tile.size.y - 9, tile.size.x - 10, 3), tool, 1)

func _arrow(step: int) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(46, 56)
	button.flat = true
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.accessibility_name = "上一件" if step < 0 else "下一件"
	button.tooltip_text = button.accessibility_name
	if not OS.has_feature("mobile"):
		button.tooltip_text += "  PgUp" if step < 0 else "  PgDn"
	button.draw.connect(func():
		var center := (button.size * .5).round()
		var tip := center + Vector2(4 * step, 0)
		button.draw_polyline(PackedVector2Array([center - Vector2(4 * step, 8), tip, center + Vector2(-4 * step, 8)]), Style.Paper, 2.5, true)
	)
	button.pressed.connect(func(): _browse(_index + step))
	pager.add_child(button)

static func mount_lens(heading: Control, action: Callable, inline := false) -> Button:
	var lens := Button.new()
	heading.add_child(lens)
	lens.tooltip_text = "查看详情"
	lens.accessibility_name = lens.tooltip_text
	lens.flat = true
	if inline:
		lens.focus_mode = Control.FOCUS_NONE
		lens.custom_minimum_size = Vector2(44, 40)
	else:
		lens.custom_minimum_size = Vector2(36, 29)
	lens.draw.connect(func():
		if inline:
			lens.draw_line(Vector2(0, 9), Vector2(0, lens.size.y - 9), Style.Edge)
		var center := (lens.size * .5).round() - Vector2(2,2)
		lens.draw_arc(center, 6.5, 0, TAU, 24, Style.Paper, 2, true)
		lens.draw_line(center + Vector2(5,5), center + Vector2(11,11), Style.Paper, 3, true)
	)
	lens.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	lens.pressed.connect(action)
	return lens

func _item_note(summary: String) -> String:
	if summary: return summary
	if item.document_id: return "撤离时每份获得 %d 点经验。" % item.tier
	if item.inspection_note: return item.inspection_note
	if item.recording_id: return "带出后可学习或升级同名技能。"
	match item.use_method:
		Item.Binding.Method.CUT: return "切割可降低拘束具的挣扎耐久上限。"
		Item.Binding.Method.OIL: return "降低滑脱耐久上限，随后 3 次有效滑脱的伤害翻倍。"
		Item.Binding.Method.PICK: return "每撬一次机械锁消耗 1 点耐久。"
		Item.Binding.Method.KEY:
			if String(item.key_for).begins_with("access_"): return "贴近对应门禁的读卡器。"
			return "只能打开对应的保险柜。" if String(item.key_for).begins_with("safe_") else "只能打开对应的房门。"
	return ""

func show_items(thing: Item, locations: Dictionary[Item, String], launcher: Control, height := 0) -> void:
	if not locations.has(thing) or not _begin(launcher):
		return
	# Snapshot the visible order once. Browsing never changes the interaction target.
	_locations = locations
	_items.assign(locations.keys())
	_height = height
	pager.visible = _items.size() > 1
	# Reserve the tall preview across pages only when comparing stacks with a contents list.
	var preview := PagedSize if pager.visible and _items.any(func(entry: Item): return entry.mixed_stack()) else PreviewSize
	photo_frame.custom_minimum_size = preview
	exhibit.custom_minimum_size = preview
	fixture_marks.present([])
	stats.show()
	measure.show()
	grade.show()
	value.show()
	counter.visible = pager.visible
	_browse(_items.find(thing))

func _browse(index: int) -> void:
	_index = posmod(index, _items.size())
	if pager.visible:
		counter.text = "%d / %d" % [_index + 1, _items.size()]
		_first = clampi(_index - (tiles.size() >> 1), 0, maxi(0, _items.size() - tiles.size()))
		for i in tiles.size():
			var tile := tiles[i]
			var at := _first + i
			tile.visible = at < _items.size()
			if not tile.visible: continue
			var other := _items[at]
			var face := Style.stack_face(other)
			tile.icon = face.icon
			var skin := Style.box(Style.Ocean, Style.QualityEdge[face.rarity], 3, 3, 2)
			skin.set_border_width_all(0)
			skin.border_width_bottom = 1
			tile.add_theme_stylebox_override("normal", skin)
			tile.tooltip_text = other.inventory_label()
			if not other.reusable and not other.stackable(): tile.tooltip_text += "　" + other.wear_label()
			tile.queue_redraw()
			tile.accessibility_name = tile.tooltip_text
			tile.set_pressed_no_signal(at == _index)
	if item == _items[_index]: return
	item = _items[_index]
	exhibit.dragging = false
	var summary := item.stack_summary()
	section.text = _locations[item]
	var cover := Style.stack_face(item)
	title.add_theme_color_override("font_color", Style.QualityInk[cover.rarity])
	title.text = item.stack_name()
	title.tooltip_text = title.text
	description.text = _item_note(summary)
	description.visible = not description.text.is_empty()
	clock.visible = item is Remote
	value.text = "×%d" % item.quantity if item.stackable() else item.wear_label()
	if item is Remote: value.text = "%d 秒" % Remote.COOLDOWN
	var kind := item.category_label()
	if not summary: kind += " · " + item.rarity_label()
	caption.text = kind + "　" + ("冷却" if item is Remote else ("数量" if item.stackable() else "耐久"))
	measure.accessibility_name = caption.text + " " + value.text
	_show_caption()
	height_badge.set_range(_height if _height else item.height)
	photo_icon.hide()
	marks.visible = not item.reusable and not item.stackable()
	marks.queue_redraw()
	exhibit.visible = item.inspect_model != null
	photo_frame.visible = item.inspect_model == null
	exhibit.show_model(item.inspect_model,item.display_upright,item.pixel_inspection)
	if exhibit.visible:
		exhibit.grab_focus()
	else:
		close_button.grab_focus()
		photo.texture = cover.icon
		photo.custom_minimum_size = Vector2(256, 256)

func show_facility(info: Array, show_contents: bool, launcher: Control, site: Node2D) -> void:
	if info.is_empty() or not _begin(launcher):
		return
	item = null
	title.add_theme_color_override("font_color",Style.Paper)
	photo_frame.custom_minimum_size = FacilitySize
	exhibit.custom_minimum_size = FacilitySize
	section.text = hud.room
	# The same facts as the field HUD, with the unique interaction note kept below.
	var data: Dictionary = info.back() if info.back() is Dictionary else {}
	var compact := fixture_marks.present(info if data.has("state") else [])
	title.text = data.title if compact else info[0]
	title.tooltip_text = info[0]
	description.text = data.hint if compact else info[1]
	if compact and description.text == FixtureMarks.States[data.state]:
		description.text = ""
	description.visible = not description.text.is_empty()
	value.text = str(info[3]) if not compact and info.size() > 3 else ""
	caption.text = "门型"
	measure.accessibility_name = caption.text + " " + value.text
	measure.visible = not value.text.is_empty()
	grade.hide()
	clock.hide()
	height_badge.present([] if compact else info)
	marks.hide()
	stats.visible = compact or measure.visible or height_badge.visible
	_show_caption()
	# Compact HUD marks follow the optional model fields.
	var fields := info.size() - int(info.back() is Dictionary)
	if fields==5:
		photo_frame.hide()
		exhibit.show()
		exhibit.show_model(load(info[4]), false, true)
		exhibit.grab_focus()
		return
	if fields>=6:
		photo_frame.hide()
		exhibit.show()
		exhibit.show_model(load(info[4]),true)
		exhibit.model.position.y=-float(info[5])*.5
		exhibit._render()
		exhibit.grab_focus()
		return
	exhibit.hide()
	var picture: Texture2D = hud.detail_texture(info[2])
	photo_frame.visible = picture != null
	photo.texture = picture
	photo_icon.hide()
	if picture:
		# Fit the contents overlay to the actual photograph, excluding letterbox margins.
		photo.custom_minimum_size = picture.get_size() * minf(FacilitySize.x / picture.get_width(), FacilitySize.y / picture.get_height())
		hud.show_contents(photo_icon,info[2],show_contents,site)
	close_button.grab_focus()

func _begin(launcher: Control) -> bool:
	if get_tree().paused or hud.player.locked or hud.player.restraint_controls:
		return false
	origin = launcher
	get_tree().paused = true
	show()
	Style.reveal(panel)
	return true

func close() -> void:
	if not visible:
		return
	hide()
	item = null
	_items.clear()
	_locations = {}
	pager.hide()
	counter.hide()
	exhibit.dragging = false
	get_tree().paused = false
	if is_instance_valid(origin) and origin.is_visible_in_tree() and origin.focus_mode != Control.FOCUS_NONE:
		origin.grab_focus()
	origin = null

func _wear() -> void:
	if not item or item.reusable:
		return
	Style.wear_marks(marks, Rect2(0, 2, marks.size.x, 7), item)

func _input(event: InputEvent) -> void:
	if not visible: return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("inspect_body"):
		close()
		get_viewport().set_input_as_handled()
		return
	if not pager.visible or not event.is_pressed() or event.is_echo(): return
	var step := 0
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: step = -1
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: step = 1
	elif event is InputEventJoypadButton:
		if event.button_index == JOY_BUTTON_LEFT_SHOULDER: step = -1
		if event.button_index == JOY_BUTTON_RIGHT_SHOULDER: step = 1
	elif event.is_action_pressed("ui_page_up"): step = -1
	elif event.is_action_pressed("ui_page_down"): step = 1
	if step:
		_browse(_index + step)
		get_viewport().set_input_as_handled()
