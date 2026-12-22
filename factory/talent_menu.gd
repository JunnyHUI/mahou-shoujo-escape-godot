extends ColorRect

const Build := preload("res://player/talent_build.gd")
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const CommandFace := preload("res://factory/command_face.gd")
const StatusStrip := preload("res://factory/status_strip.gd")
const Device := preload("res://factory/input_device.gd")
const Binding := preload("res://player/restraint.gd")
const Sheet := Vector2(1296, 820)
const Art := preload("res://factory/talent_art.gd")
const Tones := Art.Tones
const Rule := Art.Rule
signal closed
signal saved
var launch_after_save := false
var build := Build.new()
var allocation := Control.new()
var skill_panel: Control
var page_tabs := Control.new()
var skill_button: Button
var allocation_button: Button
var meters := Control.new()
var pool: Label
var slots: Label
var notice: Label
var save_button: Button
var sensitive_pool: Label
var exchange_count: Label
var exchange_minus: Button
var exchange_plus: Button
var sensitive_minus: Dictionary[StringName, Button] = {}
var sensitive_plus: Dictionary[StringName, Button] = {}
var sensitive_values: Dictionary[StringName, Label] = {}
var spell_buttons: Array[Button] = []
var numbers: Array[Label] = []
var minus: Array[Button] = []
var plus: Array[Button] = []
var perks: Array[Label] = []
var perk_icons: Array[TextureRect] = []
var previews: Array[Label] = []
var details_buttons: Array[Button] = []
var summaries: Array[Label] = []
var detail_stat := -1
var hint_panel := Control.new()
var hint_title: Label
var hint_icon: TextureRect
var hint_text: Label
var hovered: Button
var focused: Button
var perk_buttons: Array[Button] = []
var spell_names: Array[Label] = []
var unlock_name: Label
var unlock_icon: TextureRect

func _place(parent: Control, node: Control, rect: Rect2) -> void:
	parent.add_child(node)
	node.position = rect.position
	node.size = rect.size

func _label(parent: Control, rect: Rect2, value: String, pts := 18, ink := Style.Paper, align := HORIZONTAL_ALIGNMENT_LEFT, heading := false) -> Label:
	var label := Style.label(value, pts, ink, heading)
	if not heading: label.add_theme_font_override("font", CommandFace.BodyFont)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent, label, rect)
	return label

func _icon(parent: Control, pos: Vector2, art: Texture2D, side: int) -> TextureRect:
	var glyph := TextureRect.new()
	glyph.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glyph.texture = art
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(parent, glyph, Rect2(pos, Vector2.ONE * side))
	return glyph

func _button(parent: Control, rect: Rect2, value: String, callback: Callable, primary := false, flat := false) -> Button:
	var button := Button.new()
	button.text = value
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", CommandFace.BodyFont)
	button.add_theme_font_size_override("font_size", 23 if value in ["−","＋"] else 18)
	var ink := Style.Ink if primary else Style.Print
	var normal := Style.Gold if primary else (Color.TRANSPARENT if flat else Color("#2c3758"))
	var hover := Color("#ffe5b5") if primary else Color("#404c79")
	var down := Color("#e2b779") if primary else (Color.TRANSPARENT if flat else Color("#403e71"))
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var fill := normal
		if state == "hover": fill = hover
		elif state == "pressed" or state == "hover_pressed": fill = down
		elif state == "disabled": fill = Color.TRANSPARENT if flat else Color("#202940")
		var box := Style.box(fill, Color.TRANSPARENT, 0, 0, 4)
		box.set_border_width_all(0)
		button.add_theme_stylebox_override(state, box)
		button.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color("#808cab") if state == "disabled" else ink)
	var focus := Style.box(Color.TRANSPARENT, Style.Gold, 0, 0, 4)
	focus.draw_center = false
	focus.set_expand_margin_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_focus_color", ink)
	if primary: Night.action(button,true,2)
	_place(parent, button, rect)
	if callback.is_valid(): button.pressed.connect(callback)
	Device.bind_menu_accept(button)
	return button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color("#080e20df")
	# The project expands its 1440 × 900 logical canvas on wider or taller screens.
	_place(self, allocation, Rect2(Vector2.ZERO, Sheet))
	allocation.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	var backdrop := Control.new()
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	_place(allocation, backdrop, Rect2(Vector2.ZERO, Sheet))
	backdrop.draw.connect(Art.sheet.bind(backdrop))
	meters.mouse_filter = MOUSE_FILTER_IGNORE
	_place(allocation, meters, Rect2(Vector2.ZERO, Sheet))
	meters.draw.connect(_draw_meters.bind(meters))
	_place(self, page_tabs, Rect2(Vector2.ZERO, Sheet))
	page_tabs.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	page_tabs.mouse_filter = MOUSE_FILTER_IGNORE
	skill_button = _button(page_tabs, Rect2(104,11,150,52), "被动技能", _open_skills)
	allocation_button = _button(page_tabs, Rect2(262,11,174,52), "天赋与法术", _close_skills)
	var pages := ButtonGroup.new()
	for tab: Button in [skill_button, allocation_button]:
		tab.toggle_mode = true
		tab.button_group = pages
		tab.add_theme_font_size_override("font_size", 22)
		for state in ["pressed", "hover_pressed"]:
			var active := Style.box(Color("#403d61"), Style.Gold, 0, 0, 4)
			active.set_border_width_all(0)
			active.border_width_bottom = 3
			tab.add_theme_stylebox_override(state, active)
			tab.add_theme_color_override("font_" + state + "_color", Style.Gold)
	var progress := build.progress
	var hint := "%d 级　%s" % [progress.level, ("已满级" if progress.level == Build.Progress.MAX_LEVEL else "经验 " + Build.Progress.xp_label(progress.credit))]
	_label(page_tabs, Rect2(106, 65, 330, 30), hint, 17, Style.Quiet)
	_label(allocation, Rect2(485, 25, 120, 42), "可用天赋点", 20, Style.Quiet, HORIZONTAL_ALIGNMENT_RIGHT)
	pool = _label(allocation, Rect2(620, 19, 115, 54), "", 30, Style.Gold, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3: _make_stat(i)
	_make_sites()
	_make_spells()
	notice = _label(allocation, Rect2(36, 752, 860, 54), "", 18, Style.Gold)
	_button(allocation, Rect2(938, 755, 124, 48), "取消", _close)
	save_button = _button(allocation, Rect2(1080, 755, 182, 48), "保存并开始" if launch_after_save else "保存天赋", _save, true)
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(allocation, hint_panel, Rect2(32, 741, 890, 78))
	hint_icon = _icon(hint_panel, Vector2(0,15), null, 48)
	hint_title = _label(hint_panel, Rect2(66,5,820,32), "", 19, Style.Gold)
	hint_text = _label(hint_panel, Rect2(66,37,828,34), "", 18, Style.Print)
	_sync()
	_open_skills()

func _open_skills() -> void:
	if skill_panel: return
	allocation.hide()
	allocation_button.set_pressed_no_signal(false)
	skill_button.set_pressed_no_signal(true)
	skill_panel = preload("res://factory/skill_menu.gd").new()
	_place(self,skill_panel,Rect2(Vector2.ZERO,Sheet))
	skill_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	move_child(page_tabs, -1)
	Style.reveal(skill_panel)
	skill_panel.rows[skill_panel.choice].grab_focus()

func _close_skills() -> void:
	if not skill_panel: return
	skill_panel.hide()
	skill_panel.queue_free()
	skill_panel = null
	skill_button.set_pressed_no_signal(false)
	allocation_button.set_pressed_no_signal(true)
	allocation.show()
	Style.reveal(allocation)
	_sync()
	(details_buttons[0] if plus[0].disabled else plus[0]).grab_focus()

func _make_stat(i: int) -> void:
	var y := 114 + i * 148
	_label(allocation, Rect2(92,y+5,70,48), Build.NAMES[i], 28, Tones[i], HORIZONTAL_ALIGNMENT_LEFT, true)
	var more := _button(allocation, Rect2(152,y+10,36,38), "?", _open_detail.bind(i), false, true)
	more.draw.connect(func(): more.draw_arc(Vector2(18,19), 12, 0, TAU, 32, Style.Highlight, 1.4, true))
	more.accessibility_name = Build.NAMES[i] + "说明"
	more.toggle_mode = true
	details_buttons.append(more)
	previews.append(_label(allocation, Rect2(205,y+5,340,48), "", 20, Style.Print))
	var summary := _label(allocation, Rect2(205,y+29,350,29), Build.NOTES[i], 16, Tones[i])
	summary.hide()
	summaries.append(summary)
	var dec := _button(allocation, Rect2(558,y+8,48,42), "−", _adjust.bind(i, -1))
	var inc := _button(allocation, Rect2(688,y+8,48,42), "＋", _adjust.bind(i, 1))
	dec.accessibility_name = "减少" + Build.NAMES[i]
	inc.accessibility_name = "增加" + Build.NAMES[i]
	minus.append(dec)
	plus.append(inc)
	numbers.append(_label(allocation, Rect2(606,y+2,82,54), "", 30, Style.Paper, HORIZONTAL_ALIGNMENT_CENTER))
	for tier in 2:
		var idx := i*2+tier
		var x := 36 + tier * 355
		var perk := _button(allocation, Rect2(x,y+80,345,48), "", Callable(), false, true)
		perk.pressed.connect(_inspect.bind(perk))
		perk_buttons.append(perk)
		perk.accessibility_name = Build.TRAITS[idx]
		perk_icons.append(_icon(perk, Vector2(6,6), StatusStrip.status_icon(StatusStrip.first_trait + idx), 36))
		perks.append(_label(perk, Rect2(55,0,286,48), "", 20))
		_watch_hint(perk)

func _make_sites() -> void:
	var sensitivity := _label(allocation, Rect2(36,568,120,40), "敏感度", 25, Style.Paper, HORIZONTAL_ALIGNMENT_LEFT, true)
	sensitivity.mouse_filter = Control.MOUSE_FILTER_PASS
	sensitivity.tooltip_text = "每用 2 点普通天赋，需分配 1 点敏感度。兑换的天赋点不计入。"
	sensitive_pool = _label(allocation, Rect2(556,568,180,40), "", 19, Style.Highlight, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(allocation, Rect2(165,568,196,40), "敏感度换天赋点", 18, Style.Quiet)
	exchange_minus = _button(allocation, Rect2(339,568,40,40), "−", _exchange.bind(-1))
	exchange_count = _label(allocation, Rect2(379,568,82,40), "", 21, Style.Gold, HORIZONTAL_ALIGNMENT_CENTER)
	exchange_plus = _button(allocation, Rect2(461,568,40,40), "＋", _exchange.bind(1))
	exchange_minus.accessibility_name = "退回兑换的天赋点"
	exchange_plus.accessibility_name = "增加 1 点敏感度，换取 1 点天赋"
	exchange_plus.tooltip_text = "敏感度 +1，天赋点 +1。"
	var x := 36
	for site: StringName in Build.SENSITIVE_SITES:
		var title: String = Build.SENSITIVE_SITES[site]
		_label(allocation, Rect2(x,617,124,37), title, 20, Style.Print, HORIZONTAL_ALIGNMENT_CENTER)
		sensitive_minus[site] = _button(allocation, Rect2(x,660,39,39), "−", _adjust_sensitive.bind(site, -1))
		sensitive_values[site] = _label(allocation, Rect2(x+39,660,46,39), "", 23, Style.Paper, HORIZONTAL_ALIGNMENT_CENTER)
		sensitive_plus[site] = _button(allocation, Rect2(x+85,660,39,39), "＋", _adjust_sensitive.bind(site, 1))
		for button: Button in [sensitive_minus[site], sensitive_plus[site]]:
			button.accessibility_name = ("增加" if button == sensitive_plus[site] else "减少") + title + "敏感度"
			if site in [&"thigh_root", &"sole"]:
				button.tooltip_text = "加点后，%s的拘束具也会触发股间皮带的效果。" % title
		x += 144

func _make_spells() -> void:
	_label(allocation, Rect2(884,14,170,46), "携带法术", 28, Style.Paper, HORIZONTAL_ALIGNMENT_LEFT, true)
	slots = _label(allocation, Rect2(1035,22,225,40), "", 20, Style.Highlight, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in Build.OPTIONS.size():
		var spell = Build.OPTIONS[i]
		var button := _button(allocation, Rect2(790,110+Art.SPELL_STEP*i,488,Art.SPELL_HEIGHT), "", _toggle_spell.bind(i), false, true)
		button.accessibility_name = "%s，占用 %d 个法术位" % [spell.resource_name, spell.slot_cost]
		_icon(button, Vector2(13,(Art.SPELL_HEIGHT-44)*0.5), CommandFace.spell_texture(spell), 44)
		spell_names.append(_label(button, Rect2(77,0,240,Art.SPELL_HEIGHT), spell.resource_name, 23))
		button.draw.connect(Art.spell_row.bind(button,spell.slot_cost))
		_watch_hint(button)
		spell_buttons.append(button)
	_label(allocation, Rect2(806,609,454,34), "基础法术", 20, Style.Highlight)
	var base := [preload("res://player/magic_bolt_spell.tres"), preload("res://player/unlock_spell.tres"), preload("res://player/perception_spell.tres")]
	for i in base.size():
		var spell: CommandFace.Spell = base[i]
		var pos := Vector2(806 + 226 * (i % 2), 648 if i < 2 else 686)
		var icon := _icon(allocation, pos, CommandFace.spell_texture(spell), 30)
		var title := _label(allocation, Rect2(pos.x+38,pos.y-1,166,32), spell.resource_name, 19)
		if spell.effect == CommandFace.Spell.Effect.UNLOCK:
			unlock_icon = icon
			unlock_name = title
	_icon(allocation, Vector2(1034,688), CommandFace.symbol_texture(&"telekinesis"), 26)
	_label(allocation, Rect2(1070,683,170,32), "魔力控物", 19)

func _draw_meters(c: Control) -> void:
	for i in 3:
		Art.track(c, i, build.points[i])
	var x_site := 36
	for site: StringName in Build.SENSITIVE_SITES:
		for j in Build.SENSITIVITY_CAP:
			c.draw_rect(Rect2(x_site+j*12.5,710,11,5), Color("#eeaaca") if j < build.sensitivity.get(site,0) else Rule)
		x_site += 144
	var budget := build.budget()
	var pitch := 242.0 / budget
	for i in budget:
		c.draw_rect(Rect2(494 + pitch*i,78,pitch-2,6), Style.Gold if i < build.remaining() else Rule)

func _watch_hint(button: Button) -> void:
	button.mouse_entered.connect(func(): hovered = button; _show_hint())
	button.mouse_exited.connect(func():
		if hovered == button: hovered = null
		_show_hint()
	)
	button.focus_entered.connect(func():
		focused = button
		if hovered != button: hovered = null
		_show_hint()
	)
	button.focus_exited.connect(func(): focused = null; _show_hint())

func _inspect(button: Button) -> void:
	button.grab_focus()
	focused = button
	_show_hint()

func _show_hint() -> void:
	var target := hovered if hovered else focused
	notice.visible = target == null
	var left := build.sensitivity_remaining()
	var total := build.sensitivity_budget()
	sensitive_pool.text = "已分配 %d / %d" % [total - left, total]
	if target and left > 0: sensitive_pool.text = "待分配 %d 点" % left
	if target and left < 0: sensitive_pool.text = "需收回 %d 点" % -left
	if not target:
		hint_panel.hide()
		return
	var lines := target.accessibility_description.split("\n",true,1)
	hint_title.text = lines[0]
	hint_text.text = lines[1]
	var perk := perk_buttons.find(target)
	hint_icon.texture = perk_icons[perk].texture if perk >= 0 else CommandFace.spell_texture(Build.OPTIONS[spell_buttons.find(target)])
	hint_panel.show()

func _open_detail(i: int) -> void:
	detail_stat = -1 if i == detail_stat else i
	for stat in 3:
		var expanded := stat == detail_stat
		details_buttons[stat].set_pressed_no_signal(expanded)
		details_buttons[stat].text = "×" if expanded else "?"
		summaries[stat].visible = expanded
		previews[stat].position = Vector2(205, 114 + stat * 148 + (-9 if expanded else 5))

func _toggle_spell(i: int) -> void:
	var button := spell_buttons[i]
	if not button.toggle_mode:
		_inspect(button)
		return
	build.equip(Build.OPTIONS[i], button.button_pressed)
	_sync()

func _pair(value: int, next: int, unit := "") -> String:
	var current := str(value) + unit
	return current if value == next else "%s → %d%s" % [current, next, unit]

func _adjust(i: int, delta: int) -> void:
	if build.points[i]+delta < 0 or build.points[i]+delta > Build.Progress.ATTRIBUTE_CAP or delta > build.remaining():
		return
	build.points[i] += delta
	var removed := PackedStringArray()
	while build.used_slots() > build.points.z:
		removed.append(build.loadout.pop_back().resource_name)
	_sync()
	if not removed.is_empty():
		notice.text = "已卸下「%s」　%s" % ["、".join(removed), notice.text]

func _exchange(delta: int) -> void:
	build.exchange(delta)
	_sync()

func _adjust_sensitive(site: StringName, delta: int) -> void:
	build.adjust_sensitivity(site, delta)
	_sync()

func _sync() -> void:
	skill_button.tooltip_text = "已用技能位　%d / %d" % [Build.Skills.cost(build.skills),build.capacity()]
	var left := build.sensitivity_remaining()
	exchange_count.text = "%d / %d" % [build.exchanged, Build.EXCHANGE_CAP]
	exchange_plus.disabled = not build.can_exchange(1)
	exchange_minus.disabled = not build.can_exchange(-1)
	exchange_minus.tooltip_text = "先退回 1 点已分配的天赋" if exchange_minus.disabled and build.exchanged > 0 else "天赋点 −1，敏感度 −1。"
	notice.text = ""
	if left > 0: notice.text = "还需分配 %d 点敏感度" % left
	if left < 0: notice.text = "请收回 %d 点敏感度" % -left
	save_button.disabled = left != 0
	sensitive_pool.add_theme_color_override("font_color", Style.Gold if left != 0 else Style.Highlight)
	for site: StringName in Build.SENSITIVE_SITES:
		var value: int = build.sensitivity.get(site, 0)
		sensitive_values[site].text = str(value)
		sensitive_minus[site].disabled = value == 0
		sensitive_plus[site].disabled = left <= 0 or value == Build.SENSITIVITY_CAP
	pool.text = "%d / %d" % [build.remaining(), build.budget()]
	for i in 3:
		var value := build.points[i]
		var next := value + 1 if value < Build.Progress.ATTRIBUTE_CAP and build.remaining() > 0 else value
		numbers[i].text = str(value)
		match i:
			0:
				previews[i].text = "体力上限　" + _pair(Build.stamina_capacity(value), Build.stamina_capacity(next))
			1:
				previews[i].text = "滑脱门槛　" + _pair(roundi(100 * Binding.slip_threshold(value)), roundi(100 * Binding.slip_threshold(next)), "%")
			2:
				previews[i].text = "魔力与储存上限　" + _pair(Build.mana_capacity(value), Build.mana_capacity(next))
		minus[i].disabled = value == 0
		plus[i].disabled = value == Build.Progress.ATTRIBUTE_CAP or build.remaining() == 0
	for i in perks.size():
		var threshold := 5*(1+i%2)
		var reached := build.points[i >> 1] >= threshold
		var upcoming := build.points[i >> 1] == threshold-1 and build.remaining() > 0
		var prefix := tr("%d 点") % threshold
		perks[i].text = "%s　%s%s" % [prefix, Build.TRAITS[i], "  ✓" if reached else ""]
		perk_buttons[i].accessibility_description = "%s　·　%s %d 点\n%s" % [Build.TRAITS[i], Build.NAMES[i >> 1], threshold, Build.DETAILS[i]]
		perks[i].add_theme_color_override("font_color", Style.Gold if reached else (Tones[i >> 1] if upcoming else Style.Quiet))
		perk_icons[i].modulate = Color.WHITE if reached or upcoming else Color("#a2abca")
	var used := build.used_slots()
	for i in spell_buttons.size():
		var spell = Build.OPTIONS[i]
		var on := build.loadout.has(spell)
		var button := spell_buttons[i]
		# With too few slots, keep the row available for touch and keyboard inspection.
		var missing: int = used + spell.slot_cost - build.points.z
		button.toggle_mode = on or missing <= 0
		button.set_pressed_no_signal(on)
		button.queue_redraw()
		spell_names[i].add_theme_color_override("font_color", Style.Gold if on else (Style.Paper if button.toggle_mode else Style.Quiet))
		button.accessibility_description = "%s　%d 个法术位　%d 魔力　%s" % [spell.resource_name, spell.slot_cost, spell.mana_cost, spell.required_parts_text()]
		if spell == Build.TELEPORT or spell == Build.INVISIBLE:
			button.accessibility_description += ("　现身后冷却 %d 秒" if spell == Build.INVISIBLE else "　冷却 %d 秒") % spell.cooldown
		if not button.toggle_mode:
			button.accessibility_description += "　差 %d 个法术位" % missing
		button.accessibility_description += "\n" + build.spell_hint(spell)
	var upgraded := Build.REMOTE in build.loadout
	unlock_icon.texture = CommandFace.spell_texture(Build.REMOTE if upgraded else preload("res://player/unlock_spell.tres"))
	unlock_name.text = "高级开锁术" if upgraded else "开锁术"
	slots.text = "已用法术位　%d / %d" % [used, build.points.z]
	_show_hint()
	meters.queue_redraw()

func _save() -> void:
	if build.save():
		saved.emit()
		_close()
	else:
		notice.text = "天赋保存失败，请重试。"

func _close() -> void:
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not skill_panel and detail_stat >= 0:
			var index := detail_stat
			_open_detail(index)
			details_buttons[index].grab_focus()
		else:
			_close()
