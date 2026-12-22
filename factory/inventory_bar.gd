extends VBoxContainer

const Keys := preload("res://factory/key_bindings.gd")

const Actor := preload("res://player/player.gd")
const Remote := preload("res://items/remote.gd")
const Inventory := preload("res://player/inventory.gd")
const HandleIcon := preload("res://factory/art/brass_handle.webp")
const Style := preload("res://factory/interface_finish.gd")
const SlotPlate := preload("res://factory/slot_plate.gd")
const ItemDrag := preload("res://factory/inventory_drag.gd")
const Face := preload("res://factory/command_face.gd")
const Gear := preload("res://factory/gear_marks.gd")
const StorageGap := 4
@onready var player: Actor = $"../../../Player"
@onready var inventory: Inventory = player.inventory
@onready var device = $"../../../InputDevice"
var shortcut := Button.new()
signal examine_requested(item: Actor.Item, locations: Dictionary[Actor.Item, String], launcher: Button)
var caption := Button.new()
var item_row := HBoxContainer.new()
var discard := Button.new()
var equip := Button.new()
var storage := HBoxContainer.new()
var storage_grid := GridContainer.new()
var storage_key := Control.new()
var count_plate := Style.box(Color("#10172bf5"),Color.TRANSPARENT,0,0,4)
var throw_button := Button.new()
var remote_button := Button.new()
var _shown_remote: Remote
var _remote_seconds := -1
var _remote_touch := false
var transfer := MenuButton.new()
var cancel_transfer := Button.new()
var transfer_bar := ProgressBar.new()
var active_line := Face.SelectionLine.new()
var _can_offer := false
var _offered_slots := 0
var _source_slot := -1
var _source_item: Inventory.Item
var icons: Array[TextureRect] = []
var empty_plates: Array[StyleBox] = []
var quality_plates := [null,Style.quality_tile(1),Style.quality_tile(2),Style.quality_tile(3)]
var buttons: Array[Button] = []
var panel_bounds: Control
var manipulate := Button.new()
@onready var hud = get_parent()
@onready var survey = $"../../../Perception"

func _ready() -> void:
	add_theme_constant_override("separation", 4)
	caption.alignment = HORIZONTAL_ALIGNMENT_LEFT
	caption.tooltip_text = "查看持有道具"
	caption.pressed.connect(func():
		if player.bells.can_hold(inventory.selected):
			player.bells.toggle(inventory.selected)
		else:
			_inspect(inventory.selected, caption)
	)
	caption.gui_input.connect(_slot_input.bind(-1))
	caption.set_drag_forwarding(_begin_drag.bind(caption, -1), Callable(), Callable())
	Face.skin(caption)
	caption.add_theme_stylebox_override("normal", Style.box(Color.TRANSPARENT, Color.TRANSPARENT, 5, 0))
	caption.add_theme_font_size_override("font_size", 20)
	caption.size_flags_horizontal = Control.SIZE_SHRINK_END
	item_row.add_theme_constant_override("separation", 5)
	item_row.alignment = BoxContainer.ALIGNMENT_END
	item_row.mouse_filter = Control.MOUSE_FILTER_STOP
	item_row.draw.connect(_draw_tray)
	caption.visibility_changed.connect(_fit_tray)
	manipulate.name = "Telekinesis"
	manipulate.toggle_mode = true
	manipulate.text = "控物"
	manipulate.accessibility_name = "魔力控物"
	for button: Button in [manipulate, equip, throw_button, remote_button, transfer, cancel_transfer, discard, shortcut]:
		Face.skin(button)
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 19)
	manipulate.custom_minimum_size = Vector2(88,Face.CommandHeight)
	manipulate.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	manipulate.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	manipulate.expand_icon = true
	manipulate.add_theme_constant_override("icon_max_width", 52)
	manipulate.add_theme_font_size_override("font_size", 21)
	manipulate.draw.connect(_draw_control)
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var skin := manipulate.get_theme_stylebox(state) as StyleBoxFlat
		skin.content_margin_top = 12
		skin.content_margin_bottom = 8
		if state == "normal":
			skin.bg_color = Color("#312b54")
			skin.border_color = Color("#716aa2")
		if state.contains("pressed"): skin.bg_color = Color("#4b447c")
	for button: Button in [caption, equip, throw_button, remote_button, transfer, cancel_transfer, discard]:
		button.custom_minimum_size.y = 56
	equip.add_theme_color_override("font_color", Style.Mint)
	throw_button.add_theme_color_override("font_color", Style.Mint)
	discard.add_theme_color_override("font_color", Color("#e3b2a9"))
	shortcut.add_theme_color_override("font_color", Face.Muted)
	player.body.equipment_changed.connect(_sync_control)
	_sync_control()
	hud.pickup_list.set_drag_forwarding(_drag_row, Callable(), Callable())
	$"../MagicHUD".panel.set_drag_forwarding(_drag_detail, Callable(), Callable())
	item_row.add_child(caption)
	_tray_action(equip, "佩戴")
	equip.pressed.connect(player.equip_garter)
	item_row.add_child(equip)
	_tray_action(throw_button, "投掷")
	throw_button.toggle_mode = true
	throw_button.toggled.connect(func(active): _action_hint(throw_button, "取消投掷" if active else "投掷"))
	item_row.add_child(throw_button)
	remote_button.name = "UseRemote"
	remote_button.visible = false
	remote_button.add_theme_font_size_override("font_size", 16)
	remote_button.custom_minimum_size.x = 68
	remote_button.add_theme_constant_override("icon_max_width", 32)
	item_row.add_child(remote_button)
	transfer.flat = false
	_tray_action(transfer, "换位")
	_tray_action(cancel_transfer, "取消换位")
	_tray_action(discard, "丢弃")
	transfer.about_to_popup.connect(_offer_transfer)
	transfer.get_popup().id_pressed.connect(_choose_destination)
	transfer.get_popup().window_input.connect(_transfer_menu_input)
	item_row.add_child(transfer)
	cancel_transfer.hide()
	cancel_transfer.pressed.connect(player.cancel_transfer)
	item_row.add_child(cancel_transfer)
	discard.pressed.connect(player.discard_selected)
	item_row.add_child(discard)
	add_child(item_row)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_theme_constant_override("separation", 4)
	row.add_child(manipulate)
	shortcut.custom_minimum_size.x = 52
	shortcut.accessibility_name = "切换道具栏"
	shortcut.draw.connect(_draw_cycle)
	shortcut.gui_input.connect(_slot_input.bind(-1))
	shortcut.pressed.connect(_cycle)
	row.add_child(shortcut)
	var selection := ButtonGroup.new()
	for slot in Inventory.Slot.values():
		var button := Button.new()
		button.button_group = selection
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(64, Face.CommandHeight)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("normal",SlotPlate.new())
		button.add_theme_stylebox_override("hover",SlotPlate.new(false,true))
		button.add_theme_stylebox_override("pressed",SlotPlate.new(true))
		button.add_theme_stylebox_override("hover_pressed",SlotPlate.new(true,true))
		button.add_theme_stylebox_override("disabled",SlotPlate.new(false,false,true))
		button.pressed.connect(_select_slot.bind(slot))
		button.gui_input.connect(_slot_input.bind(slot))
		button.set_drag_forwarding(_begin_drag.bind(button, slot), Callable(), Callable())
		button.draw.connect(_draw_socket.bind(button,slot))
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		button.add_child(icon)
		icon.set_anchors_preset(Control.PRESET_CENTER_TOP)
		icon.offset_left = -26
		icon.offset_right = 26
		icon.offset_bottom = 61
		icons.append(icon)
		row.add_child(button)
		buttons.append(button)
	Face.mount_progress(buttons[0], transfer_bar)
	storage.add_theme_constant_override("separation", StorageGap)
	storage_key.custom_minimum_size.x = 24
	storage_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	storage_key.draw.connect(_draw_storage_key)
	storage.add_child(storage_key)
	storage_grid.add_theme_constant_override("h_separation", StorageGap)
	storage_grid.add_theme_constant_override("v_separation", StorageGap)
	storage.add_child(storage_grid)
	row.add_child(storage)
	# Keep the same drag indices in single-column and paired storage.
	for slot in range(Inventory.Slot.size(), Inventory.THIGH_START + inventory.thighs.size()):
		var pocket := Button.new()
		pocket.custom_minimum_size = Vector2(56,(Face.CommandHeight - StorageGap)*.5)
		Face.skin(pocket, 2)
		pocket.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pocket.expand_icon = true
		pocket.add_theme_constant_override("icon_max_width", 42)
		empty_plates.append(pocket.get_theme_stylebox("normal"))
		pocket.draw.connect(_draw_storage_slot.bind(pocket, slot))
		if Inventory.is_thigh(slot):
			pocket.pressed.connect(_thigh_pressed.bind(slot))
		else:
			pocket.pressed.connect(_pocket_pressed.bind(slot))
		storage_grid.add_child(pocket)
		pocket.set_drag_forwarding(_begin_drag.bind(pocket, slot), Callable(), Callable())
		pocket.gui_input.connect(_slot_input.bind(slot))
		buttons.append(pocket)
	inventory.changed.connect(_refresh)
	player.body.equipment_changed.connect(_refresh)
	player.posture_changed.connect(_sync_transfer.bind(true).unbind(1))
	device.changed.connect(_show_shortcut)
	_show_shortcut()
	_refresh()
	_fit_tray()

func _fit_tray() -> void:
	item_row.size_flags_horizontal = Control.SIZE_FILL if caption.visible else Control.SIZE_SHRINK_END

func _draw_tray() -> void:
	if item_row.size.y < 1: return
	var bounds := Rect2(Vector2.ZERO,item_row.size).grow_individual(6,8,6,4)
	item_row.draw_rect(bounds, Style.Midnight)
	item_row.draw_line(bounds.position,Vector2(bounds.end.x,bounds.position.y),Style.Rim)
	if not caption.visible: return
	var slot := buttons[inventory.selected]
	var x := slot.get_global_rect().get_center().x - item_row.global_position.x
	item_row.draw_line(Vector2(x-15,bounds.end.y),Vector2(x+15,bounds.end.y),Style.Gold,2)

func _action_hint(button: Button, label: String) -> void:
	button.tooltip_text = label
	button.accessibility_name = label

func _tray_action(button: Button, label: String) -> void:
	_action_hint(button,label)
	button.custom_minimum_size.x = 62
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size",15)
	button.draw.connect(_draw_action.bind(button))

func _draw_action(b: Button) -> void:
	var at := (b.size * .5).round()
	if not b.text.is_empty(): at.x += 10
	var ink := Face.Disabled if b.disabled else (Style.Gold if b.is_hovered() else Face.Paper)
	var accent := Face.Disabled if b.disabled else Style.Mint
	b.draw_set_transform(at)
	if b == cancel_transfer or (b == throw_button and b.button_pressed):
		for sign_y in [-1,1]:
			var d := Vector2(10,sign_y * 10)
			b.draw_line(-d,d,Style.Gold,3,true)
	elif b == transfer:
		for side in [-1,1]:
			b.draw_set_transform(at,PI if side < 0 else 0)
			b.draw_polyline(PackedVector2Array([Vector2(-13,-5),Vector2(12,-5),Vector2(5,-12)]),accent if side < 0 else ink,2.5,true)
	elif b == discard:
		b.draw_polyline(PackedVector2Array([Vector2(-14,-6),Vector2(-8,-13),Vector2(0,-6),Vector2(-6,1),Vector2(-14,-6)]),ink,2.5,true)
		b.draw_line(Vector2(9,-10),Vector2(9,6),ink,2.5,true)
		b.draw_polyline(PackedVector2Array([Vector2(3,0),Vector2(9,6),Vector2(15,0)]),ink,2.5,true)
		b.draw_line(Vector2(-13,12),Vector2(15,12),Color("#efac99"),2.5)
	elif b == throw_button:
		b.draw_circle(Vector2(-11,8),4.5,ink,true,-1,true)
		b.draw_arc(Vector2(1,4),12,PI,TAU-.15,24,accent,2.5,true)
		b.draw_polyline(PackedVector2Array([Vector2(6,-2),Vector2(13,4),Vector2(17,-4)]),accent,2.5,true)
		b.draw_line(Vector2(7,11),Vector2(18,11),ink,2)
	elif b == equip:
		b.draw_texture_rect(preload("res://items/garter.svg"),Rect2(-20,-18,36,36),false,ink)
		b.draw_line(Vector2(6,8),Vector2(20,8),accent,2.5)
		b.draw_line(Vector2(13,1),Vector2(13,15),accent,2.5)
	b.draw_set_transform(Vector2.ZERO)

func _draw_cycle() -> void:
	var pos := (shortcut.size * .5).round()
	for sign_x: int in [-1,1]:
		var tip := pos + Vector2(10,6 if shortcut.text.is_empty() else 22)*sign_x
		shortcut.draw_polyline(PackedVector2Array([tip - Vector2(20*sign_x,0),tip,tip - Vector2(5,5)*sign_x]),Face.Muted,1.6,true)

func _draw_control() -> void:
	var center := Vector2(manipulate.size.x * .5,38)
	if not manipulate.button_pressed:
		if not manipulate.disabled:
			for side in [0.0,PI]:
				manipulate.draw_arc(center,30,side-.72,side+.72,20,Color(Style.Highlight,.48),1.3,true)
		return
	var phase := Time.get_ticks_msec() * .0019
	for side in 2:
		var angle := phase + PI*side
		manipulate.draw_arc(center,30,angle-1.9,angle,24,Color(Style.Highlight,.8),1.5,true)
		Style.spark(manipulate,center+Vector2.from_angle(angle)*30,5,Style.Gold)

func _sync_control() -> void:
	var blind := player.body.blindfold_level > 0
	manipulate.disabled = blind
	if blind: manipulate.button_pressed = false
	manipulate.icon = Face.symbol_texture(&"eyes_blocked" if blind else &"telekinesis")
	manipulate.tooltip_text = "眼部受限，无法控物" if blind else "魔力控物\n拖动物品到栏位，或把工具拖到目标部位。"

func _magic_drag(source: Variant, item: Actor.Item, origin: Control) -> Variant:
	if not manipulate.button_pressed or not item or player.locked or player.restraint_controls or get_tree().paused:
		return null
	var drag := ItemDrag.new(player, source, panel_bounds, buttons, item)
	drag.touch = device.using_touch
	hud.add_child(drag)
	if origin:
		origin.set_drag_preview(drag.make_preview())
	else:
		hud.force_drag(item, drag.make_preview())
	return item

func _drag_row(at: Vector2) -> Variant:
	var index: int = hud.pickup_list.get_item_at_position(at, true)
	if index < 0 or index >= hud.listed_pickups.size(): return null
	var pickup = hud.listed_pickups[index]
	return _magic_drag(pickup, pickup.item, hud.pickup_list) if is_instance_valid(pickup) else null

func _drag_detail(_at: Vector2) -> Variant:
	if survey.selected < 0: return null
	var entry: Dictionary = survey.findings[survey.selected]
	if not entry.key is Actor.Item: return null
	return _magic_drag(entry.box if entry.box else survey.pickup_for(entry), entry.key, $"../MagicHUD".panel)

func drag_container_item(_at: Vector2, button: Button, box: Node2D, item: Actor.Item) -> Variant:
	return _magic_drag(box, item, button)

func drag_world_item(screen: Vector2) -> bool:
	if not manipulate.button_pressed or get_viewport().gui_is_dragging(): return false
	var stage = survey.factory
	var world: Vector2 = stage.get_canvas_transform().affine_inverse() * screen
	var index: int = survey.tag_at(screen)
	var pickup = survey.pickup_for(survey.findings[index]) if index >= 0 else null
	if index < 0:
		pickup = stage.nearest_pickup(world, false, true)
	if not pickup or not survey.sight.can_see(pickup.interaction_point(), false, true): return false
	return _magic_drag(pickup, pickup.item, null) != null

func _pocket_pressed(slot: int) -> void:
	if inventory.drag_item(slot):
		_inspect(slot, buttons[slot])
	elif device.using_touch and inventory.item_at(inventory.selected):
		if not player.move_pocket(inventory.selected, slot) and player.mana < Actor.POCKET_COST:
			player.action_reported.emit("魔力不足", &"blocked")

func _thigh_pressed(slot: int) -> void:
	if inventory.drag_item(slot):
		player.take_from_thigh(slot)
	else:
		player.move_thigh(inventory.selected,slot)

func _inspect(slot: int, launcher: Button) -> void:
	var item := inventory.drag_item(slot)
	if not item: return
	var locations: Dictionary[Actor.Item, String] = {}
	for i in buttons.size():
		var other := inventory.drag_item(i)
		if other and buttons[i].visible:
			locations[other] = inventory.slot_label(i) if i < Inventory.Slot.size() else ("大腿根" if Inventory.is_thigh(i) else "空间背包")
	examine_requested.emit(item, locations, launcher)

func _begin_drag(_at_position: Vector2, origin: Control, slot: int) -> Variant:
	var source := inventory.selected if slot < 0 else slot
	if player.locked or not inventory.drag_item(source):
		return null
	if manipulate.button_pressed and not Inventory.is_thigh(source):
		return _magic_drag(source, inventory.drag_item(source), origin)
	var drag := ItemDrag.new(player, source, panel_bounds, buttons)
	drag.touch = device.using_touch
	hud.add_child(drag)
	origin.set_drag_preview(drag.make_preview())
	return drag.item

func _draw_storage_key() -> void:
	var magic := buttons[Inventory.Slot.size()].visible
	var thigh := buttons[Inventory.THIGH_START].visible
	var both := magic and thigh
	var h := (storage_key.size.y-StorageGap)*.5 if both else storage_key.size.y
	for leg in [false,true]:
		if not (thigh if leg else magic): continue
		var top := h + StorageGap if leg and both else 0.0
		var mid := Vector2(storage_key.size.x*.5,roundf(top+h*.5))
		var color := Style.Gold if leg else Face.Night.Violet
		storage_key.draw_rect(Rect2(0,top,storage_key.size.x,h),Color(color,.10))
		storage_key.draw_rect(Rect2(0,top,2,h),Color(color,.62))
		if leg:
			storage_key.draw_texture_rect(Gear.texture(Gear.Mark.LEGS),Rect2(mid-Vector2(10,11),Vector2(22,22)),false,color)
		else:
			storage_key.draw_arc(mid+Vector2(1,-4),4,PI,TAU,12,color,1.7,true)
			storage_key.draw_polyline(PackedVector2Array([mid+Vector2(-6,-4),mid+Vector2(8,-4),mid+Vector2(9,7),mid+Vector2(-7,7),mid+Vector2(-6,-4)]),color,1.6,true)
			Style.spark(storage_key,mid+Vector2(1,1),4,color)

func _draw_storage_slot(control: Button, slot: int) -> void:
	var item := inventory.drag_item(slot)
	if not item:
		var center := (control.size * .5).round()
		var ink := Color(Face.Muted,.72 if control.is_hovered() else .38)
		control.draw_line(center-Vector2(6,0),center+Vector2(6,0),ink,2)
		control.draw_line(center-Vector2(0,6),center+Vector2(0,6),ink,2)
	elif item.stackable():
		if item.quantity <= 1: return
		var count := str(item.quantity)
		var width := ceilf(Face.BodyFont.get_string_size(count,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
		var badge := Rect2(control.size.x-width-11,control.size.y-23,width+8,20)
		control.draw_style_box(count_plate,badge)
		control.draw_string(Face.BodyFont,badge.position+Vector2(0,16),count,HORIZONTAL_ALIGNMENT_CENTER,badge.size.x,16,Style.Paper)
	elif item.maximum_uses > 1 and not item.reusable:
		var area := Rect2(5, control.size.y - 5, control.size.x - 10, 3)
		Style.wear_marks(control,area,item,1.0)

func _draw_location(button: Button, slot: int, center: Vector2, small: bool, tint: Color) -> void:
	var scale_factor := 0.62 if small else 1.0
	var ink := Color(tint, .5) if button.disabled else tint
	button.draw_set_transform(center,0,Vector2.ONE * scale_factor)
	match slot:
		Inventory.Slot.MOUTH:
			button.draw_texture_rect(Face.symbol_texture(&"mouth"),Rect2(-22,-22,44,44),false,ink)
		Inventory.Slot.FEET:
			# Footprints keep the storage slot distinct from the adjacent kick action.
			Face.footprints(button, ink)
		_:
			var palm := Face.symbol_texture(&"hands")
			if inventory.hand_capacity == 2:
				var direction := -1.0 if slot == Inventory.Slot.RIGHT_HAND else 1.0
				button.draw_set_transform(center,0,Vector2(direction,1)*scale_factor)
				button.draw_texture_rect(palm,Rect2(-20,-20,40,40),false,ink)
			else:
				for side in [-1,1]:
					button.draw_set_transform(center+Vector2.RIGHT*side*11*scale_factor,0,Vector2(-side,1)*scale_factor)
					button.draw_texture_rect(palm,Rect2(-14,-14,28,28),false,ink)
	button.draw_set_transform(Vector2.ZERO)
	if button.disabled:
		var diagonal := Vector2(16,-16)*scale_factor
		button.draw_line(center-diagonal,center+diagonal,Face.Blocked,7,true)
		button.draw_line(center-diagonal,center+diagonal,Face.Muted,3,true)

func _draw_socket(cell: Button, slot: int) -> void:
	var item := inventory.item_at(slot)
	var filled := item != null or inventory.handle_slot == slot or player.bells.hand == slot
	var point := (cell.size*0.5).round()
	var ink := Style.Gold if cell.button_pressed else Face.Muted
	if filled: point.y = 35
	var split := Inventory.is_hand(slot) and inventory.hand_capacity == 2
	if split:
		var side := "左" if slot == Inventory.Slot.LEFT_HAND else "右"
		cell.draw_string(Face.BodyFont,Vector2(7,21) if not filled else Vector2(point.x+4,89),side,HORIZONTAL_ALIGNMENT_LEFT,-1,18,ink)
	var badge := Vector2(point.x,82) if filled else point
	if filled and split: badge.x -= 10
	_draw_location(cell,slot,badge,filled,ink)
	if not filled and cell.is_hovered():
		cell.draw_string(Face.BodyFont,Vector2(0,cell.size.y-11),inventory.slot_label(slot),HORIZONTAL_ALIGNMENT_CENTER,cell.size.x,18,ink)
	var inset := Color(Style.Gold,.7) if cell.button_pressed else Color(Style.Quiet,.42)
	for corner in [Vector2(-1,-1), Vector2(1,-1), Vector2(1,1), Vector2(-1,1)]:
		var edge: Vector2 = point + corner * 23
		cell.draw_polyline(PackedVector2Array([edge - Vector2(corner.x*6,0),edge,edge - Vector2(0,corner.y*6)]),inset,1.5,true)
	if not item: return
	if inventory.handle_slot == slot:
		cell.draw_texture_rect(HandleIcon, Rect2(point.x-11,8,22,8), false)
	if not item.stackable() and not item.reusable:
		var origin := point+Vector2(-21,27)
		var end := point+Vector2(21,27)
		cell.draw_line(origin,end,Face.Track,2)
		cell.draw_line(origin,origin.lerp(end,float(item.remaining_uses)/item.maximum_uses),Style.Mint,2)

func _refresh() -> void:
	item_row.queue_redraw()
	var magic := player.magic_proficiency >= 5
	var thigh := player.body.thigh_storage_site() != &""
	storage.visible = magic or thigh
	storage_grid.columns = 2 if magic and thigh else 1
	storage_key.queue_redraw()
	var held_item := inventory.item_at(inventory.selected)
	equip.visible = held_item != null and held_item.is_garter
	for i in range(Inventory.Slot.size(), buttons.size()):
		var item := inventory.drag_item(i)
		var face := Style.stack_face(item)
		buttons[i].icon = face.icon if face else null
		var plate: StyleBox = quality_plates[face.rarity] if face else empty_plates[i-Inventory.Slot.size()]
		if buttons[i].get_theme_stylebox("normal") != plate:
			buttons[i].add_theme_stylebox_override("normal",plate)
		buttons[i].visible = thigh if Inventory.is_thigh(i) else magic
		buttons[i].mouse_default_cursor_shape = Control.CURSOR_DRAG if item else Control.CURSOR_ARROW
		buttons[i].queue_redraw()
		var summary := item.stack_summary() if item else ""
		buttons[i].tooltip_text = "空间背包 · %s · 存取 %d 魔力" % [item.inventory_label() if item else "空位", Actor.POCKET_COST]
		if Inventory.is_thigh(i):
			buttons[i].modulate = Color.WHITE if player.body.arm_grade <= 1 else Color("#888ca0")
			buttons[i].tooltip_text = "大腿根 · " + (item.inventory_label() + " · 取出" if item else "从手中放入")
			if player.body.arm_grade > 1: buttons[i].tooltip_text = "双手受限"
		buttons[i].accessibility_name = buttons[i].tooltip_text
		if summary:
			buttons[i].tooltip_text += "\n" + summary
	for slot in Inventory.Slot.values():
		var enabled := inventory.slot_enabled(slot)
		buttons[slot].visible = slot != Inventory.Slot.RIGHT_HAND or inventory.hand_capacity == 2
		buttons[slot].disabled = not enabled
		var selected: bool = enabled and slot == inventory.selected
		buttons[slot].set_pressed_no_signal(selected)
		var item := inventory.item_at(slot)
		var held: bool = inventory.handle_slot == slot
		var face := Style.stack_face(item)
		var grade := int(face.rarity) if face else 0
		for state in [&"normal",&"hover",&"pressed",&"hover_pressed",&"disabled"]:
			var plate: SlotPlate = buttons[slot].get_theme_stylebox(state)
			plate.grade = grade
		buttons[slot].queue_redraw()
		var holding_bell: bool = player.bells.hand == slot
		icons[slot].texture = preload("res://items/bell_ring.svg") if holding_bell else (face.icon if face else (HandleIcon if held else null))
		icons[slot].offset_top = 17 if held and item else 9
		var line := item.description() if item else ""
		if held:
			line = "握住把手\n" + line if item else "把手"
		if holding_bell: line = "按住铃铛"
		var location := inventory.slot_label(slot)
		buttons[slot].accessibility_name = location + (" " + item.inventory_label() if item else "")
		buttons[slot].tooltip_text = location + (" · " + line if line else (" · 空位" if enabled else " · 不可用"))
		if slot == inventory.selected:
			active_line.follow(buttons[slot])
			active_line.visible = selected
			caption.add_theme_color_override("font_color",Style.QualityInk[grade])
			caption.text = item.inventory_label() if item else line
			var wear := item != null and item.maximum_uses > 1 and not item.stackable() and not item.reusable
			if wear: caption.text += "　" + item.wear_label()
			caption.tooltip_text = caption.text
			caption.queue_redraw()
			var bell_action := player.bells.can_hold(slot)
			if bell_action:
				caption.text = "松开铃铛" if holding_bell else "按住铃铛"
				caption.tooltip_text = caption.text
				caption.add_theme_color_override("font_color",Style.Gold)
			caption.disabled = item == null and not bell_action
			caption.visible = bell_action or not line.is_empty()
			discard.visible = item != null
	var popup := transfer.get_popup()
	if popup.visible:
		for index in popup.item_count:
			if not _offer_matches(index):
				popup.hide()
				break
	_sync_transfer(true)

var _control_clock := 0

func _physics_process(_delta: float) -> void:
	if manipulate.button_pressed: manipulate.queue_redraw()
	var tenths := ceili(player.control_left() * 10.0)
	if _control_clock != tenths:
		_control_clock = tenths
		manipulate.text = "%.1fs" % (tenths / 10.0) if tenths else "控物"
	_sync_transfer()

func show_remote(remote: Remote, now: float) -> void:
	var seconds := remote.cooldown_left(now) if remote else 0
	if remote == _shown_remote and seconds == _remote_seconds and device.using_touch == _remote_touch: return
	_shown_remote = remote
	_remote_seconds = seconds
	_remote_touch = device.using_touch
	remote_button.visible = remote != null
	if not remote: return
	remote_button.disabled = seconds > 0
	remote_button.icon = remote.icon
	remote_button.add_theme_color_override("font_color",Style.QualityInk[remote.rarity])
	_action_hint(remote_button,"使用%s · %s" % [remote.display_name,remote.rarity_label()])
	remote_button.text = "%ds" % seconds if seconds else ("" if _remote_touch else Keys.label(&"use_remote"))
	remote_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if remote_button.text.is_empty() else HORIZONTAL_ALIGNMENT_LEFT

func _sync_transfer(refresh_targets := false) -> void:
	var destination := player.transfer_destination
	var active := destination >= 0
	if transfer_bar.visible != active:
		cancel_transfer.visible = active
		transfer_bar.visible = active
	if active:
		if transfer_bar.get_parent() != buttons[destination]:
			transfer_bar.reparent(buttons[destination], false)
		transfer_bar.value = player.transfer_progress
	# Inventory, equipment and pose changes refresh the choices. Only temporary locks and progress need polling.
	if equip.visible:
		equip.disabled = not player.can_equip_garter()
		equip.tooltip_text = "大腿根已占用" if player.body.is_worn(&"thigh_root") else ("需要用手佩戴" if equip.disabled else "佩戴腿环")
	var eligible := player.can_start_transfer(inventory.selected)
	if not refresh_targets and eligible == _can_offer:
		return
	_can_offer = eligible
	var slots := player.transfer_targets(inventory.selected) if eligible else 0
	transfer.visible = slots != 0
	var popup := transfer.get_popup()
	if popup.visible and slots != _offered_slots:
		popup.hide()

func _offer_transfer() -> void:
	_source_slot = inventory.selected
	_source_item = inventory.item_at(_source_slot)
	_offered_slots = player.transfer_targets(_source_slot)
	var popup := transfer.get_popup()
	popup.clear()
	for slot: int in Inventory.Slot.values():
		if (_offered_slots & (1 << slot)) == 0:
			continue
		var item := inventory.item_at(slot)
		var label := item.inventory_label() if item else ""
		popup.add_item(inventory.slot_label(slot) + ("　" + label if item else ""), slot)
		var index := popup.item_count - 1
		popup.set_item_metadata(index, [item, item.quantity if item else 0])
		if item:
			popup.set_item_icon(index, Style.stack_face(item).icon)
			popup.set_item_icon_max_width(index, 36)
			popup.set_item_tooltip(index, label)
	if popup.item_count > 0:
		popup.set_focused_item(0)

func _transfer_menu_input(event: InputEvent) -> void:
	var popup := transfer.get_popup()
	if event.is_action_pressed("transfer_item") and popup.get_focused_item() >= 0:
		var slot := popup.get_item_id(popup.get_focused_item())
		popup.set_input_as_handled()
		popup.hide()
		_choose_destination(slot)
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B:
		popup.set_input_as_handled()
		popup.hide()

func _offer_matches(index: int) -> bool:
	var popup := transfer.get_popup()
	if index < 0 or _source_slot != inventory.selected or _source_item != inventory.item_at(_source_slot):
		return false
	var item := inventory.item_at(popup.get_item_id(index))
	return popup.get_item_metadata(index) == [item, item.quantity if item else 0]

func _choose_destination(slot: int) -> void:
	if _offer_matches(transfer.get_popup().get_item_index(slot)):
		player.transfer_item(_source_slot, slot)

func _show_shortcut() -> void:
	_remote_seconds = -1
	shortcut.tooltip_text = "切换道具栏"
	if not device.using_gamepad and not device.using_touch:
		var modifier := "Ctrl" if Keys.bindings[&"cycle_item_slot"] == KEY_SHIFT else "Shift"
		shortcut.tooltip_text = "{key} 下一个 · {mod} + {key} 上一个\n滚轮切换 · 右键查看道具".format({"key":Keys.label(&"cycle_item_slot"), "mod":modifier})
		if player.magic_proficiency >= 5:
			shortcut.tooltip_text += "\nCtrl + 单击存取背包 · %d 魔力" % Actor.POCKET_COST
	shortcut.text = "" if device.using_touch else ("LB" if device.using_gamepad else Keys.label(&"cycle_item_slot"))
	transfer.text = "" if device.using_touch else ("A" if device.using_gamepad else Keys.label(&"transfer_item"))
	cancel_transfer.text = transfer.text
	discard.text = "" if device.using_touch else ("R3" if device.using_gamepad else Keys.label(&"discard_item"))

func _cycle(direction := 1) -> void:
	if not player.locked and not get_viewport().gui_is_dragging():
		inventory.select_next(direction)

func _slot_input(event: InputEvent, slot: int) -> void:
	if not event is InputEventMouseButton or not event.pressed or get_viewport().gui_is_dragging(): return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_cycle(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		accept_event()
		return
	if slot < 0 or not inventory.drag_item(slot): return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		accept_event()
		_inspect(slot, buttons[slot])
	elif event.button_index == MOUSE_BUTTON_LEFT and event.ctrl_pressed and player.magic_proficiency >= 5 and not Inventory.is_thigh(slot):
		accept_event()
		_quick_pocket(slot)

func _quick_pocket(source: int) -> void:
	if not player.can_access_pocket():
		player.action_reported.emit("魔力不足" if player.mana < Actor.POCKET_COST else "当前无法存取", &"blocked")
		return
	var storing := source < Inventory.Slot.size()
	var targets := range(Inventory.Slot.size(), Inventory.THIGH_START) if storing else [inventory.selected] + Actor.PICKUP_ORDER
	var destination := -1
	for slot: int in targets:
		if not player.can_move_pocket(source, slot): continue
		# Prefer merging a stack over occupying a second slot.
		if inventory.drag_item(slot):
			destination = slot
			break
		if destination < 0: destination = slot
	if destination < 0:
		player.action_reported.emit("没有可用的背包栏位" if storing else "没有可用的道具栏", &"blocked")
	elif player.move_pocket(source, destination) and not storing:
		inventory.select(destination)

func _select_slot(slot: int) -> void:
	if player.locked:
		_refresh()
	elif slot == inventory.selected:
		_inspect(slot, buttons[slot])
	else:
		inventory.select(slot)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("transfer_item"):
		if player.transfer_destination >= 0:
			player.cancel_transfer()
		else:
			_sync_transfer()
			if not transfer.visible:
				return
			transfer.show_popup()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("discard_item") and discard.visible:
		player.discard_selected()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cycle_item_slot"):
		var previous: bool = event is InputEventKey and (event.ctrl_pressed if Keys.code_of(event) == KEY_SHIFT else event.shift_pressed)
		_cycle(-1 if previous else 1)
		get_viewport().set_input_as_handled()
