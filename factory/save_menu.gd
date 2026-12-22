extends ColorRect

signal closed

const State := preload("res://factory/run_state.gd")
const Slots := State.Slots
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")

const PAGE_SIZE := 4
const PAGE_COUNT := Slots.COUNT / PAGE_SIZE

var stage
var saving := false
var page := 0
var tabs: Array[Button] = []
var rows: Array[Button] = []
# Keep only the displayed fields and revision. Applying a choice re-reads the full slot.
var records: Array[Dictionary] = []
var occupancy := Style.label("",20,Style.Quiet)
var message: Label
var back := Button.new()
var confirm := Button.new()
var pending := 0
var blocked := ""

static func draw_tray(canvas: Control, c: Vector2, save: bool) -> void:
	var ink := Style.Mint if save else Style.Highlight
	canvas.draw_polyline(PackedVector2Array([c + Vector2(-10,3), c + Vector2(-10,9),
		c + Vector2(10,9), c + Vector2(10,3)]), ink, 2, true)
	var tip := c + Vector2(0, 3 if save else -10)
	var wing := 6 if save else -6
	canvas.draw_line(c + Vector2(0,-10), c + Vector2(0,3), ink, 2)
	canvas.draw_polyline(PackedVector2Array([tip - Vector2(6,wing), tip, tip + Vector2(6,-wing)]), ink, 2, true)

func _ready() -> void:
	name = "SaveMenu"
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("#060b14ac") if not stage else Color.TRANSPARENT
	if not stage:
		theme = Style.make_theme(preload("res://factory/art/fonts/body.otf"), 18)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	Night.frame(panel)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	panel.add_child(column)
	var header := Style.print_header(column)
	var icon := Control.new()
	icon.custom_minimum_size.x = 26
	icon.draw.connect(func(): draw_tray(icon, icon.size * .5, saving))
	header.add_child(icon)
	header.add_child(Style.label("存档" if saving else "读档", 30, Style.Paper, true))
	header.add_child(occupancy)
	header.add_spacer(false)
	for i in PAGE_COUNT:
		var tab := Button.new()
		var start := i * PAGE_SIZE
		tab.text = "%02d–%02d" % [start + 1, start + PAGE_SIZE]
		tab.custom_minimum_size = Vector2(112,56)
		tab.toggle_mode = true
		Night.action(tab)
		tab.add_theme_color_override("font_pressed_color", Night.Gold)
		tab.pressed.connect(_show_page.bind(i))
		tab.draw.connect(_draw_tab.bind(i))
		header.add_child(tab)
		Device.bind_menu_accept(tab)
		tabs.append(tab)
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation",16)
	column.add_child(grid)
	if saving:
		blocked = State.blocked(stage)
	for i in Slots.COUNT:
		var button := Button.new()
		button.custom_minimum_size = Vector2(288,234)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		Night.action(button)
		button.pressed.connect(_choose.bind(i+1))
		button.draw.connect(_draw_slot.bind(i))
		grid.add_child(button)
		Device.bind_menu_accept(button)
		rows.append(button)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation",12)
	column.add_child(footer)
	message = Style.label(blocked,18,Style.Quiet)
	message.size_flags_horizontal = SIZE_EXPAND_FILL
	footer.add_child(message)
	confirm.text = "覆盖" if saving else "读取"
	confirm.theme_type_variation = &"PrimaryAction"
	confirm.hide()
	back.text = "返回"
	for button in [confirm,back]:
		button.custom_minimum_size = Vector2(112,52)
		Night.action(button, button == confirm)
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		footer.add_child(button)
		Device.bind_menu_accept(button)
	back.pressed.connect(_back)
	confirm.pressed.connect(_apply)
	var newest := -1
	var empty := -1
	records.resize(rows.size())
	for i in rows.size():
		_set_slot(i,Slots.read(i+1))
		var record := records[i]
		if empty < 0 and record.is_empty():
			empty = i
		if record.has("data") and (newest < 0 or record.data.time > records[newest].data.time):
			newest = i
	var used := _enable_rows()
	if not saving and used == 0:
		message.text = "暂无存档"
	var focus := empty if saving and empty >= 0 else newest
	_show_page(maxi(0,focus) / PAGE_SIZE, focus)

func _show_page(index: int, focus := -1) -> void:
	page = index
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == page)
	for i in rows.size():
		rows[i].visible = i / PAGE_SIZE == page
		if focus < 0 and rows[i].visible and not rows[i].disabled:
			focus = i
	if focus >= 0 and not rows[focus].disabled:
		rows[focus].grab_focus()
	else:
		tabs[page].grab_focus()

func _draw_tab(index: int) -> void:
	var tab := tabs[index]
	var ink := Night.Gold if tab.button_pressed else Night.Violet
	var step := (tab.size.x - 28) / PAGE_SIZE
	for j in PAGE_SIZE:
		var record := records[index * PAGE_SIZE + j]
		var tint := ink if record.has("data") else (Style.Gold if record.has("error") else Color(ink,.18))
		tab.draw_rect(Rect2(15 + j*step, tab.size.y-10, step-3, 3),tint)

func _slot_flags(record: Dictionary) -> String:
	var flags := PackedStringArray()
	if record.data.debug: flags.append("调试")
	if record.get("backup",false): flags.append("备份")
	return " · ".join(flags)

func _set_slot(i: int, record: Dictionary) -> void:
	if record.has("data"):
		var data: Dictionary = record.data
		record = record.duplicate()
		record.data = {"time":data.time, "room":data.room, "debug":data.debug}
	records[i] = record
	var caption: String = record.get("error","空存档")
	if record.has("data"):
		caption = ("%s %s %s" % [record.data.room, record.data.time, _slot_flags(record)]).strip_edges()
	var button := rows[i]
	button.accessibility_name = "%02d　%s" % [i+1,caption]
	button.tooltip_text = caption if not record.is_empty() else ""
	button.queue_redraw()
	tabs[i / PAGE_SIZE].queue_redraw()

func _draw_slot(i: int) -> void:
	var button := rows[i]
	var record := records[i]
	var w := button.size.x
	var font := button.get_theme_font("font")
	var selected := pending == i + 1
	var ink := Style.Gold if selected else (Style.Quiet if button.disabled else Style.Print)
	var tint := Night.Gold if selected else (Night.Violet if record.has("data") else Style.Quiet)
	var mark := Vector2(w*.5,76)
	if record.has("data"):
		Night.orbit(button,mark,38,tint)
		button.draw_arc(mark,38,-2.85,-.86,32,tint,2,true)
		Style.spark(button,mark+Vector2(25,-29),6,tint)
	else:
		button.draw_arc(mark,38,0,TAU,64,Color(tint,.28),1.5,true)
	button.draw_string(font, Vector2(0,86), "%02d" % (i+1), HORIZONTAL_ALIGNMENT_CENTER, w, 30, tint)
	if record.is_empty():
		var c := Vector2(w*.5,174)
		for side in [-1,1]:
			Night.line(button,c+Vector2(side*26,0),c+Vector2(side*96,0),Color(tint,.42))
		button.draw_line(c - Vector2(10,0), c + Vector2(10,0), tint, 2)
		if saving: button.draw_line(c - Vector2(0,10), c + Vector2(0,10), tint, 2)
		return
	if record.has("error"):
		button.draw_string(font, Vector2(12,180), record.error, HORIZONTAL_ALIGNMENT_CENTER, w-24, 18, Style.Gold)
		return
	var data: Dictionary = record.data
	var flags := _slot_flags(record)
	if not flags.is_empty():
		button.draw_string(font, Vector2(14,26), flags, HORIZONTAL_ALIGNMENT_RIGHT, w-28, 16, Style.Gold)
	var room: String = data.room if not data.room.is_empty() else "—"
	button.draw_string(font, Vector2(12,164), room, HORIZONTAL_ALIGNMENT_CENTER, w-24, 24, ink)
	var stamp: String = data.time if button.has_focus() or button.is_hovered() or selected else data.time.left(16)
	button.draw_string(font, Vector2(12,201), stamp, HORIZONTAL_ALIGNMENT_CENTER, w-24, 19, Style.Quiet)

func _enable_rows() -> int:
	for tab in tabs: tab.disabled = false
	var used := 0
	for i in rows.size():
		if not records[i].is_empty(): used += 1
		rows[i].disabled = not blocked.is_empty() or (not saving and not records[i].has("data"))
		rows[i].mouse_default_cursor_shape = CURSOR_ARROW if rows[i].disabled else CURSOR_POINTING_HAND
	occupancy.text = "%d / %d" % [used, Slots.COUNT]
	return used

func _choose(slot: int) -> void:
	pending = slot
	if saving and records[slot-1].is_empty():
		# A second instance may have filled an empty slot since the menu opened.
		_set_slot(slot-1,Slots.read(slot))
	if (saving and records[slot-1].is_empty()) or (not saving and not stage):
		_apply()
		return
	for tab in tabs: tab.disabled = true
	for row in rows:
		row.disabled = true
		row.mouse_default_cursor_shape = CURSOR_ARROW
	message.text = "覆盖存档 %02d？" % slot if saving else "读取存档 %02d？未保存的进度会丢失。" % slot
	back.text = "取消"
	confirm.show()
	back.grab_focus()

func _apply() -> void:
	var slot := pending
	var shown := records[slot-1]
	var saved := saving and Slots.write(slot,State.capture(stage),shown)
	var current := Slots.read(slot)
	_set_slot(slot-1,current)
	if saved:
		_reset("已保存至存档 %02d" % slot)
	elif not Slots.same_revision(shown,current):
		_reset("存档已更新，请重新选择")
	elif saving:
		_reset("保存失败，请检查存档目录和可用空间")
	elif not Slots.load_run(get_tree(),current.data):
		_reset("读取失败")

func _reset(text: String) -> void:
	message.text = text
	confirm.hide()
	back.text = "返回"
	_enable_rows()
	var row := rows[pending-1]
	pending = 0
	if row.disabled: back.grab_focus()
	else: row.grab_focus()

func _back() -> void:
	if pending:
		_reset("")
	else:
		set_process_input(false)
		hide()
		closed.emit()
		queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]):
		get_viewport().set_input_as_handled()
		_back()
		return
	if pending or not event.is_pressed() or event.is_echo(): return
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
		get_viewport().set_input_as_handled()
		_show_page(wrapi(page + step, 0, PAGE_COUNT))
