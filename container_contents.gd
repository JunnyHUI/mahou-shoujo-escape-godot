extends PanelContainer

const ListSwipe=preload("res://factory/list_swipe.gd")
const RowHeight=44
const Gap=4
const Item=preload("res://items/item.gd")
const Fixture=preload("res://search_fixture.gd")
const Style=preload("res://factory/interface_finish.gd")
const DetailWindow=preload("res://factory/detail_window.gd")
const Meter=preload("res://factory/vital_meter.gd")
signal inspect_requested(box:Fixture,item:Fixture.Actor.Item)
signal take_requested(box:Fixture,item:Fixture.Actor.Item)
var source:Fixture
var drag_item:Callable
var buttons: Dictionary[Fixture.Actor.Item, Button] = {}
var rows:=VBoxContainer.new()
var scroll:=ScrollContainer.new()
var swipe:=ListSwipe.new()
var reject_tap:=false
var title:=Style.label("",17,Style.Highlight)
var full_hint:=Style.label("道具栏已满",14,Style.Gold)
var shortcut:=Style.label("Z",15,Style.Highlight)
var merge_labels:Dictionary[Fixture.Actor.Item,MergeHint]={}
var selected:Fixture.Actor.Item
var progress:=-1.0
var clear_style := StyleBoxEmpty.new()

class MergeHint extends Label:
	var pocket := false
	var inset := StyleBoxEmpty.new()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_PASS
		add_theme_font_size_override("font_size",15)
		add_theme_stylebox_override("normal",inset)
		hide()

	func present(amount: String, from_pocket: bool) -> void:
		if text == amount and pocket == from_pocket: return
		text = amount
		pocket = from_pocket
		tooltip_text = ("魔力 " if pocket else "数量 ") + text
		inset.content_margin_left = 22 if pocket else 0
		add_theme_color_override("font_color",Style.Highlight if pocket else Style.Mint)

	func _draw() -> void:
		if pocket: Meter.mana_symbol(self,Vector2(10,roundf(size.y*.5)),18,Style.Highlight)

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel",Style.box(Color("#161c30f7"),Style.Edge,10,8))
	rows.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation",Gap)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var stack:=VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",Gap)
	custom_minimum_size.x=340
	var header:=HBoxContainer.new()
	header.mouse_filter=Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(full_hint)
	full_hint.hide()
	header.add_child(shortcut)
	shortcut.accessibility_name="Z 切换物品"
	shortcut.tooltip_text=shortcut.accessibility_name
	shortcut.mouse_filter=Control.MOUSE_FILTER_PASS
	shortcut.add_theme_stylebox_override("normal",Style.box(Style.Inset,Style.Edge,7,1,3))
	shortcut.hide()
	stack.add_child(header)
	stack.add_child(HSeparator.new())
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ListSwipe.style(scroll.get_v_scroll_bar())
	scroll.add_child(rows)
	stack.add_child(scroll)
	add_child(stack)
	hide()

func display(box:Fixture, header:Rect2)->void:
	if source != box:
		if source:
			source.item_taken.disconnect(_remove_item)
			source.restocked.disconnect(_rebuild)
		source = box
		if source:
			source.item_taken.connect(_remove_item)
			source.restocked.connect(_rebuild)
			_rebuild()
		else:
			_clear_rows()
		visible = source != null
	if source:
		position=header.end+Vector2(-size.x,6)

func _clear_rows() -> void:
	mark(null,-1.0,false)
	full_hint.hide()
	buttons.clear()
	merge_labels.clear()
	swipe.start=Vector2.INF
	scroll.scroll_vertical=0
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()

func _rebuild() -> void:
	_clear_rows()
	for item in source.loot:
		_add_item(item)
	_resize_list()

func _remove_item(item: Fixture.Actor.Item) -> void:
	if item==selected:mark(null,-1.0,false)
	var button := buttons[item]
	swipe.start=Vector2.INF
	buttons.erase(item)
	merge_labels.erase(item)
	rows.remove_child(button)
	button.queue_free()
	_resize_list()

func _resize_list() -> void:
	title.text="%s　%d" % [source.title(),source.loot.size()]
	if source.loot.is_empty():
		rows.add_child(Style.label("空",15,Style.Paper))
	var count:=clampi(buttons.size(),1,ListSwipe.MaxRows)
	scroll.custom_minimum_size.y=count*(RowHeight+Gap)-Gap
	reset_size()

func show_slot(item:Fixture.Actor.Item,available:bool,bag:Fixture.Actor.Inventory,slot:int)->void:
	var button:=buttons[item]
	# Keep unavailable rows interactive for the reason on tap and for remote use.
	var tint:=Color.WHITE if available else Color(1,1,1,0.58)
	if button.self_modulate!=tint:
		button.self_modulate=tint
		for part in button.get_child(0).get_children():
			if not part is Button:part.modulate=tint
	if not item.stackable():return
	var label:=merge_labels[item]
	if label.visible!=(slot>=0):
		label.visible=slot>=0
		if slot<0:button.accessibility_description=""
	if slot<0:return
	var pocket:=slot>=Fixture.Actor.Inventory.Slot.size()
	var stack:=bag.drag_item(slot)
	var text:=Style.merge_hint(stack,item,Fixture.Actor.POCKET_COST if pocket else 0)
	label.present(text,pocket)
	button.accessibility_description=label.tooltip_text

func mark(item:Fixture.Actor.Item,fraction:float,show_cycle:bool)->void:
	shortcut.visible=show_cycle
	if item==selected and progress==fraction:return
	if selected and item!=selected:buttons[selected].queue_redraw()
	if item and (item!=selected or (progress<0 and fraction>=0)):
		scroll.ensure_control_visible(buttons[item])
	selected=item
	progress=fraction
	if selected:buttons[selected].queue_redraw()

func _draw_selection(button:Button,item:Fixture.Actor.Item)->void:
	Style.quality_band(button,item.rarity)
	var bounds:=Rect2(Vector2.ZERO,button.size)
	if button.is_hovered() or button.button_pressed:
		button.draw_rect(bounds,Color(Color.WHITE,0.14 if button.button_pressed else 0.07))
	if selected!=item:return
	button.draw_rect(bounds.grow(-1),Style.Mint,false,2)
	if progress>=0:
		button.draw_rect(Rect2(2,button.size.y-5,button.size.x-4,4),Style.Ink)
		button.draw_rect(Rect2(2,button.size.y-5,(button.size.x-4)*progress,4),Style.Mint)

func _row_input(event:InputEvent,button:Button)->void:
	var tap:=swipe.tap(button,scroll.get_v_scroll_bar(),event)
	# BaseButton still emits pressed after gui_input accepts an emulated mouse release.
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		reject_tap=event.device==InputEvent.DEVICE_ID_EMULATION and not event.pressed and not tap.is_finite()

func _add_item(item: Fixture.Actor.Item) -> void:
	var button:=Button.new()
	button.flat=true
	button.focus_mode=Control.FOCUS_NONE
	button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var caption:=item.inventory_label() if item.quantity>1 else item.display_name
	button.tooltip_text="%s · %s" % [item.category_label(),item.rarity_label()]
	button.accessibility_name="拿取"+caption+"，"+button.tooltip_text
	button.add_theme_stylebox_override("hover",clear_style)
	button.add_theme_stylebox_override("pressed",clear_style)
	button.draw.connect(_draw_selection.bind(button,item))
	button.gui_input.connect(_row_input.bind(button))
	button.pressed.connect(func():
		if not reject_tap:take_requested.emit(source,item))
	if drag_item.is_valid():
		button.set_drag_forwarding(drag_item.bind(button,source,item),Callable(),Callable())
	rows.add_child(button)
	buttons[item] = button
	var row := item_row(caption,item.icon,item.rarity)
	var grade:=row.get_child(-1) as Label
	grade.hide()
	button.mouse_entered.connect(grade.show)
	button.mouse_exited.connect(grade.hide)
	row.get_child(1).text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if item.stackable():
		var merge:=MergeHint.new()
		row.add_child(merge)
		row.move_child(merge,row.get_child_count()-2)
		merge_labels[item]=merge
	elif item.maximum_uses>1 and not item.reusable:
		var uses:=Style.label(item.wear_label(),15,Style.Quiet)
		row.add_child(uses)
		row.move_child(uses,row.get_child_count()-2)
	var lens:=DetailWindow.mount_lens(row,func():
		if not reject_tap:inspect_requested.emit(source,item),true)
	lens.name="Inspect"
	lens.accessibility_name="查看"+caption
	lens.gui_input.connect(_row_input.bind(lens))
	button.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left=10
	# Leave no pickup strip beyond the inspection button.
	button.custom_minimum_size=Vector2(row.get_combined_minimum_size().x+10,RowHeight)

static func item_row(caption: String, art: Texture2D, rarity: int, compact := false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation",8)
	var icon:=TextureRect.new()
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	icon.texture=art
	icon.custom_minimum_size=Vector2(28,28) if compact else Vector2(34,34)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(icon)
	var tint:Color=Style.QualityInk[rarity]
	var name_label:=Style.label(caption,15 if compact else 17,tint)
	name_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if compact: name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)
	if compact: row.draw.connect(Style.quality_band.bind(row,rarity,true))
	var grade:=Style.label(Item.RARITY_NAMES[rarity],14,tint)
	grade.custom_minimum_size.x=34
	row.add_child(grade)
	return row
