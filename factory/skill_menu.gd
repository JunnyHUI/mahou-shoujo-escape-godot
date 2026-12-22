extends Control

const Build := preload("res://player/talent_build.gd")
const Skills := Build.Skills
const Strip := preload("res://factory/status_strip.gd")
const GuideFont := preload("res://factory/art/fonts/body.otf")
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Art := preload("res://factory/talent_art.gd")
const Categories := ["普通", "罕见", "稀有"]
const RowStep := 68
const ListTop := 180
const DetailX := 712
const RankTop := 270
const RankStep := 112
var build: Build
var menu
var ids: Array[StringName] = []
var choice := 0
var rows: Array[Button] = []
var switches: Array[Button] = []
var tabs: Array[Button] = []
var shortcuts: Array[Button] = []
var icons: Array[Texture2D] = []
var levels: Array[int] = []
var remembered: Array[int] = []
var free: Label
var capacity: Label
var minus: Button
var plus: Button
var next_button: Button
var title: Label
var icon: TextureRect
var status: Label
var tape: TextureRect
var progress: Label
var goal: Label
var rank_labels: Array[Label] = []
var descriptions: Array[Label] = []
var note: Label
var empty: Label
var used := 0

func _ready() -> void:
	menu = get_parent()
	build = menu.build
	draw.connect(_paint)
	menu._label(self, Rect2(464, 16, 160, 42), "已用技能位", 21, Style.Print)
	capacity = menu._label(self, Rect2(614, 16, 142, 42), "", 25, Style.Mint, HORIZONTAL_ALIGNMENT_RIGHT)
	minus = menu._button(self, Rect2(788, 25, 54, 52), "−", _adjust.bind(-1))
	plus = menu._button(self, Rect2(852, 25, 54, 52), "＋", _adjust.bind(1))
	minus.accessibility_name = "退回一个空闲的额外技能位"
	plus.accessibility_name = "用一点天赋增加一个技能位"
	free = menu._label(self, Rect2(950, 25, 306, 52), "", 22, Style.Gold)
	for group in Skills.GROUPS:
		_make_group(group, tabs.size())
	_make_detail()
	menu._label(self, Rect2(38, 744, 116, 60), "下局技能", 21, Style.Mint)
	empty = menu._label(self, Rect2(160, 744, 800, 60), "暂未装备", 20, Style.Quiet)
	menu._button(self, Rect2(924, 747, 108, 54), "取消", menu._close)
	next_button = menu._button(self, Rect2(1046, 747, 218, 54), "下一步　天赋与法术", menu._close_skills, true)
	_refresh_loadout()
	var first := ids.find(build.skills.keys()[0]) if not build.skills.is_empty() else levels.find_custom(func(level): return level > 0)
	_select(maxi(first, 0))

func _make_group(group: Array, category: int) -> void:
	var learned := 0
	var start := ids.size()
	for j in group.size():
		var id: StringName = group[j]
		var i := ids.size()
		ids.append(id)
		var rank := build.progress.skill_level(id)
		levels.append(rank)
		if rank:
			if not learned: start = i
			learned += 1
		var y := ListTop + j * RowStep
		var row: Button = menu._button(self, Rect2(30, y, 652, 64), "", _select.bind(i), false, true)
		row.toggle_mode = true
		row.focus_entered.connect(_select.bind(i))
		var active := Style.box(Color("#2c3453"), Color.TRANSPARENT, 0, 0)
		active.set_border_width_all(0)
		active.border_color = Style.Gold
		active.border_width_left = 4
		for state in ["pressed", "hover_pressed"]: row.add_theme_stylebox_override(state, active)
		rows.append(row)
		icons.append(Strip.status_icon(Strip.first_skill + Skills.NAMES.keys().find(id)))
		var glyph: TextureRect = menu._icon(row, Vector2(17, 10), icons[i], 44)
		if not rank: glyph.modulate.a = 0.55
		menu._label(row, Rect2(78, 0, 208, 64), Skills.NAMES[id], 22, Style.Paper if rank else Style.Quiet)
		if rank:
			menu._label(row, Rect2(286, 0, 85, 64), tr("%d 级") % rank, 19, Style.Mint)
		else:
			menu._icon(row, Vector2(294, 21), Style.LockIcon, 22)
		row.draw.connect(_draw_cost.bind(row,id,rank))
		var button: Button = menu._button(self, Rect2(548, y + 8, 120, 48), "", _toggle.bind(i))
		button.focus_neighbor_left = button.get_path_to(row)
		button.focus_entered.connect(_select.bind(i))
		switches.append(button)
		var jump: Button = menu._button(self, Rect2(0, 748, 46, 52), "", _jump.bind(i))
		jump.icon = icons[i]
		jump.add_theme_constant_override("icon_max_width", 36)
		jump.add_theme_constant_override("h_separation", 7)
		jump.accessibility_name = "查看" + Skills.NAMES[id]
		shortcuts.append(jump)
	remembered.append(start)
	var tab: Button = menu._button(self, Rect2(30 + category * 220, 114, 212, 52), "%s   %d/%d" % [Categories[category], learned, group.size()], _open_group.bind(category), false, true)
	tab.toggle_mode = true
	tab.add_theme_font_size_override("font_size", 21)
	for state in ["pressed", "hover_pressed"]:
		var underline := Style.box(Color("#252e4a"), Style.Gold, 0, 0, 0)
		underline.set_border_width_all(0)
		underline.border_width_bottom = 3
		tab.add_theme_stylebox_override(state, underline)
		tab.add_theme_color_override("font_" + state + "_color", Style.Gold)
	tabs.append(tab)

func _draw_cost(row: Button, id: StringName, rank: int) -> void:
	var ink := Style.Mint if build.skills.has(id) else (Night.Gold if rank else Style.Quiet)
	for j in Skills.COST[id]:
		var at := Vector2(399+20*j,32)
		Art.diamond(row,at,7,ink,false)
		Art.diamond(row,at,3,ink)
	if not rank:
		var need: int = Skills.thresholds(id)[0]
		var have: int = build.progress.tapes.get(id,0)
		var tape_icon: Texture2D = preload("res://factory_loot.gd").Tapes[Skills.group(id)]
		row.draw_texture_rect(tape_icon,Rect2(532,10,28,28),false)
		_meter(Rect2(532, 41, 108, 5), have, need, Style.Gold,row)
		row.draw_string(GuideFont,Vector2(569,31),"%d / %d" % [have,need],HORIZONTAL_ALIGNMENT_CENTER,68,17,Style.Quiet)

func _make_detail() -> void:
	icon = menu._icon(self, Vector2(751, 135), null, 66)
	title = menu._label(self, Rect2(838, 123, 370, 52), "", 30, Style.Paper, HORIZONTAL_ALIGNMENT_LEFT, true)
	status = menu._label(self, Rect2(840, 174, 415, 36), "", 19, Style.Mint)
	tape = menu._icon(self, Vector2(755, 628), null, 36)
	progress = menu._label(self, Rect2(804, 626, 318, 40), "", 20, Style.Gold)
	goal = menu._label(self, Rect2(1125, 626, 130, 40), "", 20, Style.Print, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		var y := RankTop + i * RankStep
		rank_labels.append(menu._label(self, Rect2(784, y, 72, 108), tr("%d 级") % (i + 1), 20))
		var text: Label = menu._label(self, Rect2(857, y, 379, 108), "", 20)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		descriptions.append(text)
	note = menu._label(self, Rect2(755, 207, 505, 54), "", 19, Style.Print)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _open_group(category: int) -> void:
	_select(remembered[category])

func _jump(index: int) -> void:
	_select(index)
	rows[index].grab_focus()

func _adjust(delta: int) -> void:
	if build.adjust_slots(delta):
		_refresh_loadout()

func _toggle(i: int) -> void:
	var id: StringName = ids[i]
	if build.set_skill(id, not build.skills.has(id)):
		_refresh_loadout()
		_select(i)

func _refresh_loadout() -> void:
	used = Skills.cost(build.skills)
	free.text = "可用天赋点　%d" % build.remaining()
	capacity.text = "%d / %d" % [used, build.capacity()]
	menu.skill_button.tooltip_text = "已用技能位　" + capacity.text
	minus.disabled = not build.can_adjust_slots(-1)
	plus.disabled = not build.can_adjust_slots(1)
	minus.tooltip_text = "退回 1 点天赋" if not minus.disabled else ("技能位已占满" if build.extra_slots else "基础技能位不能退回")
	plus.tooltip_text = "1 点天赋增加 1 个技能位（上限 %d）" % Skills.MAX_SLOTS if not plus.disabled else "天赋点不足"
	if build.capacity() == Skills.MAX_SLOTS: plus.tooltip_text = "技能位已满（%d）" % Skills.MAX_SLOTS
	empty.visible = build.skills.is_empty()
	var named := build.skills.size() <= 5
	var step := mini(178, 752 / maxi(1, build.skills.size()))
	var x := 156
	for i in ids.size():
		var id: StringName = ids[i]
		var level := levels[i]
		var on := build.skills.has(id)
		rows[i].queue_redraw()
		var missing: int = used + Skills.COST[id] - build.capacity()
		var button := switches[i]
		button.disabled = not on and (not level or missing > 0)
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE if button.disabled else Control.MOUSE_FILTER_STOP
		# The action sits inside the row, so directional focus cannot infer its neighbor.
		rows[i].focus_neighbor_right = ^"." if button.disabled else rows[i].get_path_to(button)
		button.text = "卸下" if on else ("差 %d 位" % missing if missing > 0 else "装上")
		button.add_theme_color_override("font_color", Style.Mint if on else Style.Paper)
		button.accessibility_name = button.text + " " + Skills.NAMES[id]
		var state := "已装备" if on else (tr("%d 级") % level if level else "未学会")
		rows[i].accessibility_name = "%s，%s，占 %d 位" % [Skills.NAMES[id], state, Skills.COST[id]]
		var jump := shortcuts[i]
		jump.visible = on
		if on:
			jump.text = Skills.NAMES[id] if named else ""
			jump.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if named else HORIZONTAL_ALIGNMENT_CENTER
			jump.tooltip_text = "%s　%d 级" % [Skills.NAMES[id], level]
			jump.position.x = x
			jump.size.x = step - 6
			x += step
	queue_redraw()

func _select(index: int) -> void:
	choice = index
	var id: StringName = ids[index]
	var category := Skills.group(id)
	remembered[category] = index
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == category)
	for i in ids.size():
		var show_row := Skills.group(ids[i]) == category
		rows[i].visible = show_row
		switches[i].visible = show_row and levels[i] > 0
		rows[i].set_pressed_no_signal(i == index)
	var level := levels[index]
	icon.texture = icons[index]
	title.text = Skills.NAMES[id]
	var state := "已装备" if build.skills.has(id) else ("未装备" if level else "未学会")
	status.text = "%s　·　占 %d 位" % [state, Skills.COST[id]]
	if level: status.text = "%d 级　·　" % level + status.text
	status.add_theme_color_override("font_color", Style.Mint if build.skills.has(id) else Style.Quiet)
	var count: int = build.progress.tapes.get(id, 0)
	tape.texture = preload("res://factory_loot.gd").Tapes[category]
	progress.text = "已满级" if level == 3 else "带出同名录像带　" + Skills.progress(count, id)
	progress.add_theme_color_override("font_color", Style.Mint if level == 3 else Style.Gold)
	goal.text = ["→ 学会", "→ 2 级", "→ 3 级", ""][level]
	progress.accessibility_name = progress.text + " " + goal.text
	for i in 3:
		var current := i + 1 == level
		rank_labels[i].add_theme_color_override("font_color", Style.Gold if current else Style.Quiet)
		var effect := Skills.rank_effect(id, i + 1)
		var label := descriptions[i]
		label.accessibility_name = effect
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if id == &"current" else HORIZONTAL_ALIGNMENT_LEFT
		label.text = "%d%%" % roundi(100 * Skills.CONVERSION[i + 1]) if id == &"current" else effect
		label.add_theme_color_override("font_color", Style.Paper if current else Style.Quiet)
	note.text = "保留低级效果" if id in [&"eye",&"sense",&"focus",&"affinity",&"wave",&"toes",&"luck"] else Skills.CONTEXT.get(id, "")
	if id == &"current": note.text = "震动装备消耗的电量按比例转为魔力。"
	if id == &"breath": note.text = "未堵嘴时，体力恢复 +25%。"
	if id == &"blade": note.text = "需携带「魔力刃」"
	queue_redraw()

func _meter(rect: Rect2, amount: int, total: int, ink: Color, canvas: CanvasItem = self) -> void:
	var gap := 3.0
	var step := (rect.size.x + gap) / total
	for i in total:
		canvas.draw_rect(Rect2(rect.position + Vector2.RIGHT * step * i, Vector2(step - gap, rect.size.y)), ink if i < amount else Style.Edge)

func _paint() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#131a30"))
	Art.wash(self, Rect2(0, 0, size.x, 100), Color("#31304b"), Color("#19233e"))
	Art.wash(self, Rect2(DetailX, 100, size.x - DetailX, 628), Color("#242c4a"), Color("#19223d"))
	draw_rect(Rect2(0, 728, size.x, 92), Color("#10182d"))
	for y in [100, 728]:
		draw_line(Vector2(0, y), Vector2(size.x, y), Art.Rule)
	draw_line(Vector2(DetailX, 100), Vector2(DetailX, 728), Art.Rule)
	Art.frame(self)
	Night.orbit(self,Vector2(784,168),39,Night.Violet)
	Night.line(self,Vector2(758,606),Vector2(1255,606),Night.Violet)
	var center := Vector2(61, 50)
	Night.orbit(self,center,28,Night.Gold)
	Style.spark(self, center, 19, Style.Gold)
	Style.spark(self, center + Vector2(18, -16), 7, Style.Paper)
	_meter(Rect2(464, 65, 292, 9), used, build.capacity(), Style.Mint)
	var id: StringName = ids[choice]
	for j in Skills.GROUPS[Skills.group(id)].size():
		var y: int = ListTop + j * RowStep - 2
		if j: draw_line(Vector2(42, y), Vector2(670, y), Color(Art.Rule, 0.65))
	var level := levels[choice]
	var count: int = build.progress.tapes.get(id, 0)
	var goals := Skills.thresholds(id)
	var start: int = goals[level - 1] if level else 0
	var track := Rect2(755, 680, 500, 8)
	if level < 3:
		_meter(track, count - start, goals[level] - start, Style.Gold)
	else:
		_meter(track, 1, 1, Style.Mint)
	var active := level - 1
	if level:
		Art.wash(self, Rect2(742, RankTop + active * RankStep, 520, 108), Color("#3d3b55"), Color("#2b324e"))
	var top := Vector2(762, RankTop + 54)
	draw_line(top, top + Vector2.DOWN * 2 * RankStep, Style.Edge, 2)
	for i in 3:
		var point := top + Vector2.DOWN * RankStep * i
		if id == &"current":
			var bar := Rect2(857, point.y - 6, 296, 12)
			draw_rect(bar, Style.Edge)
			bar.size.x *= Skills.CONVERSION[i + 1]
			draw_rect(bar, Style.Gold if i == active else Style.Quiet)
		draw_circle(point, 9, Color("#222a45"), true, -1, true)
		Art.diamond(self, point, 8, Style.Gold if i == active else Style.Quiet, level > i)
