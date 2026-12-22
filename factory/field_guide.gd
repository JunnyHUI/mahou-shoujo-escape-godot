extends Control

signal closed
const Guide := preload("res://factory/guide_catalog.gd")
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Gear := preload("res://factory/gear_marks.gd")
const Device := preload("res://factory/input_device.gd")
const Binding := Guide.Binding
const Kind := Binding.Kind
const ModelPaths := preload("res://factory/body_inspector.gd").ModelPaths
const Exhibit := preload("res://factory/exhibit_view.gd")
const BodyFont := preload("res://factory/art/fonts/body.otf")
const Page := Guide.Page
const Muted := Color("#99a7c9")
const Rule := Color("#343b59")

var start_in_help := false
var page := Page.BINDINGS
var tabs: Array[Button] = []
var search := LineEdit.new()
var index := ItemList.new()
var count := Style.label("",17,Muted)
var reader := VBoxContainer.new()
var scroll := ScrollContainer.new()
var cache := {}
var results := []
var active := {}
var studio: Exhibit
var heading: Label
var stats: VBoxContainer
var grades: Array[Button] = []
var back: Button

func _ready() -> void:
	name = "FieldGuide"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.make_theme(BodyFont, 20)
	var masthead := Style.label("基地手册",34,Style.Paper,true)
	_place(masthead,119,34,217,58)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 12)
	_place(nav,378,34,765,62)
	for i in Guide.PAGES.size():
		var tab := _button(Guide.PAGES[i],112)
		tab.toggle_mode = true
		tab.add_theme_font_size_override("font_size",23)
		_flat_tab(tab)
		tab.pressed.connect(_switch_page.bind(i))
		nav.add_child(tab)
		tabs.append(tab)
	back = _button("返回主页",144)
	Night.action(back)
	back.pressed.connect(_close)
	_place(back,1236,39,144,48)
	_setup_index()
	Style.reveal(self)
	_place(scroll,492,150,888,694)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	reader.size_flags_horizontal = SIZE_EXPAND_FILL
	reader.add_theme_constant_override("separation",20)
	scroll.add_child(reader)
	_switch_page(Page.HELP if start_in_help else Page.BINDINGS)
	index.grab_focus()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Night.Ink)
	# Keep the two reading columns centered on wide displays.
	var inset := ((size - Vector2(1440,900)) * .5).round()
	draw_set_transform(inset)
	Night.wash(self,Rect2(0,0,1440,118),Color("#323155"),Color("#171c36"))
	Night.wash(self,Rect2(22,118,423,738),Color("#1e2442"),Color("#161b34"),true)
	draw_line(Vector2(445,118),Vector2(445,856),Night.Rim)
	Night.line(self,Vector2(445,118),Vector2(1398,118))
	Night.line(self,Vector2(445,118),Vector2(29,118),Night.Violet)
	Night.orbit(self,Vector2(74,63),29,Night.Violet)
	Style.draw_key(self,Vector2(66,70),8,-.66,Night.Gold)
	Night.line(self,Vector2(45,793),Vector2(401,793),Night.Violet)
	Night.line(self,Vector2(1379,856),Vector2(978,856))
	draw_set_transform(Vector2.ZERO)

func _place(control: Control, x: float, y: float, w: float, h: float) -> void:
	add_child(control)
	control.set_anchors_preset(Control.PRESET_CENTER)
	control.position = Vector2(x,y) + ((size-Vector2(1440,900))*.5).round()
	control.size = Vector2(w,h)

func _button(text: String, width: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width,44)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Device.bind_menu_accept(button)
	return button

func _flat_tab(button: Button) -> void:
	for state: String in ["normal","hover","pressed","hover_pressed"]:
		var selected := state.contains("pressed")
		var fill := Color("#3d4268") if state.begins_with("hover") else (Color("#36365a") if selected else Color.TRANSPARENT)
		var skin := Style.box(fill, Night.Gold, 9,4,5)
		skin.set_border_width_all(0)
		if selected: skin.border_width_bottom = 3
		button.add_theme_stylebox_override(state,skin)
	button.add_theme_color_override("font_color",Style.Quiet)
	button.add_theme_color_override("font_pressed_color",Night.Gold)
	button.add_theme_color_override("font_hover_pressed_color",Style.Paper)

func _setup_index() -> void:
	search.clear_button_enabled = true
	for state in ["normal","focus"]:
		var frame := Style.box(Night.Ink,Night.Violet if state == "focus" else Night.Rim,14,6,7)
		frame.content_margin_left = 49
		search.add_theme_stylebox_override(state,frame)
	search.draw.connect(func():
		var c := Vector2(23,roundf(search.size.y*.5)-2)
		search.draw_circle(c,8,Night.Violet,false,2,true)
		search.draw_line(c+Vector2(5,5),c+Vector2(13,13),Night.Violet,2,true)
	)
	search.add_theme_color_override("font_placeholder_color",Muted)
	search.add_theme_color_override("font_color",Style.Paper)
	search.add_theme_color_override("caret_color",Style.Highlight)
	search.text_changed.connect(_filter)
	search.text_submitted.connect(func(_value: String): index.grab_focus())
	_place(search,43,151,358,52)
	_place(index,34,224,386,539)
	index.fixed_icon_size = Vector2i(32,32)
	index.add_theme_font_size_override("font_size",21)
	index.add_theme_constant_override("v_separation",16)
	index.add_theme_constant_override("icon_margin",14)
	index.add_theme_color_override("guide_color",Rule)
	index.add_theme_color_override("font_color",Style.Quiet)
	index.add_theme_color_override("font_selected_color",Style.Paper)
	index.add_theme_stylebox_override("panel",Style.box(Color.TRANSPARENT,Color.TRANSPARENT,12,10,0))
	index.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	index.add_theme_stylebox_override("cursor",StyleBoxEmpty.new())
	index.add_theme_stylebox_override("cursor_unfocused",StyleBoxEmpty.new())
	for key: String in ["selected","selected_focus","hovered","hovered_selected","hovered_selected_focus"]:
		var selected := key.contains("selected")
		var fill := Color("#393b64") if key.ends_with("focus") else Color("#2f3352")
		var skin := Style.box(fill if selected else Color("#252a48"),Night.Gold,9,2,4)
		skin.set_border_width_all(0)
		if selected: skin.border_width_left = 4
		skin.expand_margin_left = 10
		index.add_theme_stylebox_override(key,skin)
	index.allow_reselect = false
	index.allow_search = false
	index.item_selected.connect(_select)
	index.focus_neighbor_top = index.get_path_to(search)
	search.focus_neighbor_bottom = search.get_path_to(index)
	_place(count,46,807,350,40)

func _switch_page(next: Page) -> void:
	page = next
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == page)
	if not cache.has(page):
		cache[page] = Guide.entries(page)
	search.text = ""
	search.placeholder_text = "搜索问题或关键词" if page == Page.HELP else "搜索" + Guide.PAGES[page] + "或关键词"
	search.accessibility_name = search.placeholder_text
	search.focus_neighbor_top = search.get_path_to(tabs[page])
	_filter("")

func _filter(query: String) -> void:
	var term := query.strip_edges().to_lower()
	results.clear()
	index.clear()
	# Preserve catalogue order within each match group.
	var related := []
	var mentions := []
	for entry: Dictionary in cache[page]:
		if term.is_empty() or entry.title.to_lower().contains(term):
			results.append(entry)
		elif entry.group.contains(term) or entry.get("keywords","").to_lower().contains(term):
			related.append(entry)
		elif " ".join([entry.get("facts",{}),entry.sections]).to_lower().contains(term):
			mentions.append(entry)
	results.append_array(related)
	results.append_array(mentions)
	for i in results.size():
		var entry: Dictionary = results[i]
		var icon: Texture2D = entry.get("icon")
		if not icon and entry.has("variants"):
			icon = Gear.texture(Gear.ByKind.get(entry.variants[0].kind,Gear.Mark.BELT))
		var caption: String = entry.title if icon else "%02d    %s" % [i+1,entry.title]
		var row := index.add_item(caption,icon)
		if entry.has("item"): Style.quality_list(index,row,entry.item.rarity)
		index.set_item_tooltip_enabled(row,false)
	var unit := " 个问题" if page == Page.HELP else " 个条目"
	count.text = ("共 " if term.is_empty() else "找到 ") + str(results.size()) + unit
	index.get_v_scroll_bar().value = 0
	if results.is_empty():
		_clear_reader()
		_read_label("没有找到匹配项",34,Style.Paper,true)
	else:
		index.select(0)
		_select(0)

func _clear_reader() -> void:
	for child in reader.get_children():
		reader.remove_child(child)
		child.queue_free()
	grades.clear()
	studio = null
	active = {}
	scroll.scroll_vertical = 0

func _read_label(text: String, points: int, tint: Color, title := false) -> Label:
	var label := Style.label(text,points,tint,title)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing",5)
	reader.add_child(label)
	return label

func _rule(parent: Control) -> void:
	var rule := ColorRect.new()
	rule.color = Rule
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(rule)

func _select(row: int) -> void:
	if row < 0 or row >= results.size(): return
	_clear_reader()
	active = results[row]
	_read_label(active.group,20,Night.Violet)
	var tint: Color = Style.QualityInk[active.item.rarity] if active.has("item") else Style.Paper
	heading = _read_label(active.title,40,tint,true)
	if page != Page.HELP:
		_exhibit()
	else:
		_rule(reader)
	for label: String in active.sections:
		var block := VBoxContainer.new()
		block.add_theme_constant_override("separation",7)
		var section := Style.label(label,22,Night.Gold)
		section.add_theme_stylebox_override("normal",Style.box(Color.TRANSPARENT,Color.TRANSPARENT,17,0,0))
		section.draw.connect(func(): Style.spark(section,Vector2(5,section.size.y*.5),6,Night.Gold))
		block.add_child(section)
		var body := Style.label(active.sections[label],22,Style.Print)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_theme_constant_override("line_spacing",6)
		block.add_child(body)
		reader.add_child(block)
		if page == Page.HELP and label != active.sections.keys().back(): _rule(reader)

func _exhibit() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",32)
	reader.add_child(row)
	var has_model := active.has("variants") or (active.has("item") and active.item.inspect_model != null)
	if has_model:
		studio = Exhibit.new()
		studio.custom_minimum_size = Vector2(392,276)
		row.add_child(studio)
	else:
		var art := CenterContainer.new()
		art.custom_minimum_size = Vector2(258,235)
		row.add_child(art)
		art.draw.connect(_draw_medallion.bind(art))
		var glyph := TextureRect.new()
		glyph.texture = active.icon
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.custom_minimum_size = Vector2(130,130)
		art.add_child(glyph)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation",10)
	row.add_child(info)
	stats = VBoxContainer.new()
	stats.add_theme_constant_override("separation",9)
	var choice := 0
	if active.has("variants") and active.variants.size() > 1:
		var options := HBoxContainer.new()
		info.add_child(options)
		var base: Binding = active.variants[0]
		var graded := Binding.BELT_NAMES.has(base.kind) or base.family == Binding.Family.ROPE
		var labels := Binding.BELT_GRADES if graded else ["普通","高级","深蓝"]
		for i in active.variants.size():
			var button := _button(labels[i],94)
			button.toggle_mode = true
			button.size_flags_horizontal = SIZE_EXPAND_FILL
			_flat_tab(button)
			options.add_child(button)
			grades.append(button)
			button.pressed.connect(_grade.bind(i))
			var term := search.text.strip_edges()
			if i > 0 and not term.is_empty() and not active.title.contains(term) and active.variants[i].display_name.contains(term):
				choice = i
	info.add_child(stats)
	if active.has("variants"):
		_grade(choice)
	else:
		_facts(active.facts)
		if has_model:
			studio.show_model(active.item.inspect_model,active.item.display_upright,active.item.pixel_inspection)
	_rule(reader)

func _draw_medallion(art: Control) -> void:
	var center := art.size * 0.5
	var grade: int = active.item.rarity if active.has("item") else 0
	art.draw_circle(center,101,Style.QualityBase[grade])
	Night.orbit(art,center,100,Style.QualityInk[grade])
	for i in 4:
		var dir := Vector2.from_angle(i * PI / 2)
		art.draw_line(center + dir*92,center + dir*108,Style.QualityInk[grade],2,true)

func _grade(choice: int) -> void:
	for i in grades.size():
		grades[i].set_pressed_no_signal(i == choice)
	var binding: Binding = active.variants[choice]
	heading.text = binding.display_name
	_facts(Guide.binding_facts(binding))
	if binding.is_sleeve or binding.kind in [Kind.SHOULDER_STRAP,Kind.REINFORCEMENT_BELT]:
		var reinforced := binding.kind in [Kind.REINFORCED_ARMBINDER,Kind.REINFORCEMENT_BELT]
		studio.show_armbinder(true,reinforced,reinforced)
	else:
		studio.show_equipment(load(ModelPaths[binding.kind]),binding.kind,binding.level,binding.deep_gag)

func _facts(values: Dictionary) -> void:
	for child in stats.get_children():
		stats.remove_child(child)
		child.queue_free()
	for key: String in values:
		var row := HBoxContainer.new()
		row.add_child(Style.label(key,19,Muted))
		var value := Style.label(values[key],20,Style.Paper)
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(value)
		stats.add_child(row)
		if key != values.keys().back(): _rule(stats)

func _input(event: InputEvent) -> void:
	if not visible: return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	if event.is_action_pressed("ui_cancel") or (pad and pad.pressed and pad.button_index == JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		if search.text.is_empty():
			_close()
		else:
			search.clear()
			index.grab_focus()
	elif key and key.pressed and not key.echo and key.is_command_or_control_pressed() and key.keycode == KEY_F:
		get_viewport().set_input_as_handled()
		search.grab_focus()
		search.select_all()
	elif index.has_focus() and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		get_viewport().set_input_as_handled()
		_switch_page(wrapi(page + (1 if event.is_action_pressed("ui_right") else -1),0,tabs.size()))

func _close() -> void:
	hide()
	closed.emit()
	queue_free()
