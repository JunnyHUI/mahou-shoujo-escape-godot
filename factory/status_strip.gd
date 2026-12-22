extends Control

const Catalog := preload("res://player/status_effect.gd")
const Id := Catalog.Id
const Atlas := preload("res://factory/art/commands/status_atlas.png")
const Buffs := preload("res://factory/art/commands/buff_symbols.svg")
const CommandFace := preload("res://factory/command_face.gd")
const Build := preload("res://player/talent_build.gd")
const SpellBuffs := [Build.MUSCLE, Build.INVISIBLE, Build.CALM]
static var first_trait := Catalog.NAMES.size()
static var first_spell := first_trait + Build.TRAITS.size()
static var first_skill := first_spell + SpellBuffs.size()
const Skills := Build.Skills
const SkillIcons := preload("res://factory/art/commands/skills.svg")
const Style := preload("res://factory/interface_finish.gd")
const SidebarIconSize := 42
const SheetIconSize := 46
const IconGap := 6
var buttons: Array[Button] = []
var icons := HFlowContainer.new()
var caption := Label.new()
var selected := -1
var hovered := -1
var named := -1
var shown_count := -1
var caption_width := 0
var active_mask := -1
var equipment_mask := 0
var trait_mask := 0
var sidebar := false
var sheet
var actor

# Equipment and penalties keep their illustrated atlas. The new atlas starts
# with environmental effects in Id order, followed by the six build traits.
static func status_icon(index: int) -> AtlasTexture:
	if index >= first_skill:
		var icon := AtlasTexture.new()
		icon.atlas = SkillIcons
		icon.region = Rect2((index-first_skill)*64,0,64,64)
		icon.filter_clip = true
		return icon
	if index >= first_spell:
		return CommandFace.spell_texture(SpellBuffs[index - first_spell])
	var atlas := AtlasTexture.new()
	if index == Id.BREATHLESS:
		atlas.atlas = preload("res://factory/art/commands/breathless.svg")
		atlas.region = Rect2(Vector2.ZERO, atlas.atlas.get_size())
		return atlas
	if index == Id.OVERDRIVE:
		atlas.atlas = preload("res://factory/art/commands/overdrive.svg")
		atlas.region = Rect2(Vector2.ZERO, atlas.atlas.get_size())
		return atlas
	if index == Id.TINGLE:
		atlas.atlas = preload("res://items/vibration_ring.svg")
		atlas.region = Rect2(Vector2.ZERO, atlas.atlas.get_size())
		return atlas
	if index == Id.MARK:
		atlas.atlas = preload("res://factory/art/commands/trap_mark.svg")
		atlas.region = Rect2(Vector2.ZERO, atlas.atlas.get_size())
		return atlas
	if index == Id.THIN_HOOK:
		atlas.atlas = preload("res://factory/art/commands/thin_hook_buff.svg")
		atlas.region = Rect2(Vector2.ZERO, atlas.atlas.get_size())
		return atlas
	var buff := index >= Id.CORNER
	atlas.atlas = Buffs if buff else Atlas
	var columns := 5 if buff else 7
	var cell := index - Id.CORNER if buff else index
	if index >= first_trait: cell -= first_trait - Id.THIN_HOOK
	var tile := atlas.atlas.get_width() / float(columns)
	atlas.region = Rect2((cell % columns) * tile, floorf(cell / float(columns)) * tile, tile, tile)
	atlas.filter_clip = true
	return atlas

func setup(inspector: Control) -> void:
	sheet = inspector
	actor = sheet.actor
	process_priority = -1
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icons)
	icons.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	icons.minimum_size_changed.connect(update_minimum_size)
	resized.connect(_fit_icons)
	var overlay := Node2D.new()
	add_child(overlay)
	overlay.z_index = 2
	caption.add_theme_color_override("font_color",Style.Paper)
	caption.add_theme_font_size_override("font_size",15)
	caption.add_theme_stylebox_override("normal",Style.box(Style.Inset,Style.Edge,8,5,4))
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(caption)
	caption.hide()
	icons.add_theme_constant_override("h_separation",IconGap)
	icons.add_theme_constant_override("v_separation",IconGap)
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var names: Array = Catalog.NAMES + Build.TRAITS
	for spell in SpellBuffs:
		names.append(spell.resource_name)
	names.append_array(Skills.NAMES.values())
	var illustration := StyleBoxEmpty.new()
	var environment := Style.box(Color("#24334e"),Color("#48658a"),4,4,7)
	var boon := Style.box(Color("#2d2b4c"),Color("#565580"),4,4,7)
	var hover := Style.box(Color("#39435d"),Color("#91a8d9"),4,4,7)
	var on := Style.box(Color("#444264"),Style.Highlight,4,4,7)
	for i in names.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2.ONE * SheetIconSize
		b.toggle_mode = true
		b.icon = status_icon(i)
		b.expand_icon = true
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var base: StyleBox = illustration
		if i >= Id.CORNER:
			base = environment if i < first_trait else boon
		b.add_theme_stylebox_override("normal",base)
		b.add_theme_stylebox_override("hover",hover)
		b.add_theme_stylebox_override("pressed",on)
		b.add_theme_stylebox_override("hover_pressed",on)
		b.accessibility_name = names[i]
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(_choose.bind(i))
		b.mouse_entered.connect(_hover.bind(i, true))
		b.mouse_exited.connect(_hover.bind(i, false))
		b.focus_entered.connect(_show_name)
		b.focus_exited.connect(_show_name, CONNECT_DEFERRED)
		icons.add_child(b)
		buttons.append(b)
	actor.body.equipment_changed.connect(_equipment_changed)
	_equipment_changed()

func set_sidebar(enabled: bool) -> void:
	sidebar = enabled
	size_flags_vertical = Control.SIZE_FILL
	if not enabled: custom_minimum_size.y = 0.0
	visible = sidebar or active_mask > 0
	update_minimum_size()
	_fit_icons()

func _get_minimum_size() -> Vector2:
	if sidebar or not is_instance_valid(icons):
		return Vector2.ZERO
	return icons.get_combined_minimum_size()

func _fit_icons() -> void:
	var edge := SheetIconSize
	var gap := IconGap
	if sidebar:
		var count := 0
		for button in buttons:
			if button.visible:
				count += 1
		if count == 0 or size.x < 1 or size.y < 1:
			return
		# Fit whole columns to the sidebar before choosing the largest usable square.
		var width := floori(size.x)
		var full_row := ceili(float(width + IconGap) / (SidebarIconSize + IconGap))
		var used_columns := mini(count, full_row)
		edge = 0
		for columns in range(used_columns, count + 1):
			var rows := ceili(float(count) / columns)
			var w := (float(width) - (columns - 1) * IconGap) / columns
			var h := (size.y - (rows - 1) * IconGap) / rows
			var candidate := mini(SidebarIconSize, floori(minf(w, h)))
			if candidate > edge:
				edge = candidate
				used_columns = columns
		edge = maxi(1, edge)
		if used_columns >= full_row and used_columns > 1:
			gap = maxi(IconGap, floori(float(width - used_columns * edge) / (used_columns - 1)))
	icons.add_theme_constant_override("h_separation", gap)
	for button in buttons:
		button.custom_minimum_size = Vector2.ONE * edge

func _equipment_changed() -> void:
	shown_count = -1
	equipment_mask = 0
	for id in actor.body.active_effects:
		equipment_mask |= 1 << id
	_refresh()

func _process(_delta: float) -> void:
	_refresh()
	if caption.visible:
		_place_name()

func _refresh() -> void:
	var stats: Vector3i = actor.build.points
	trait_mask = 0
	for i in 3:
		for tier in 2:
			if stats[i] >= 5*(tier+1): trait_mask |= 1 << (first_trait+i*2+tier)
	var mask := equipment_mask | trait_mask
	var index := first_skill
	for id in Skills.NAMES:
		if id == &"focus" and not actor.focus_active:
			index += 1
			continue
		if actor.build.skill(id) and (id != &"home" or actor.home_rank) and (id != &"breath" or actor.breathing_bonus()>0):
			mask |= 1 << index
		index += 1
	if actor.exhausted: mask |= 1 << Id.EXHAUSTED
	if actor.pleasure.penalty()>0: mask |= 1 << Id.AROUSAL
	if actor.pleasure.lock_left>0: mask |= 1 << Id.CLIMAX
	if actor.pleasure.after_left>0: mask |= 1 << Id.AFTERGLOW
	var item = actor.body.binding_at(sheet.selected)
	if item and item.oiled_slips>0: mask |= 1 << Id.OIL
	if actor.is_inside_tree() and actor.has_back_support(): mask |= 1 << Id.BRACED
	if actor.has_protruding_screw(): mask |= 1 << Id.SCREW
	if actor.has_sharp_corner(): mask |= 1 << Id.CORNER
	if actor.pleasure.mark_left>0: mask |= 1 << Id.MARK
	if actor.overdrive_left > 0.0: mask |= 1 << Id.OVERDRIVE
	if actor.zipper_hook or _assisted_slot() != &"": mask |= 1 << Id.THIN_HOOK
	for i in SpellBuffs.size():
		var spell = SpellBuffs[i]
		if _spell_count(spell) > 0 or (spell == Build.MUSCLE and actor.muscle_active):
			mask |= 1 << (first_spell + i)
	if mask == active_mask:
		if named >= first_spell or named in [Id.INTERFERENCE, Id.AROUSAL, Id.CLIMAX, Id.OIL, Id.THIN_HOOK, Id.MARK, Id.AFTERGLOW, Id.TINGLE, Id.OVERDRIVE]:
			_update_caption()
		return
	active_mask = mask
	for i in buttons.size():
		buttons[i].visible = (mask & (1 << i)) != 0
	if selected >= 0 and not buttons[selected].visible:
		buttons[selected].set_pressed_no_signal(false)
		selected = -1
	if hovered >= 0 and not buttons[hovered].visible:
		hovered = -1
	visible = sidebar or mask != 0
	_fit_icons()
	_show_name()

func _choose(i: int) -> void:
	if selected >= 0 and selected != i:
		buttons[selected].set_pressed_no_signal(false)
	selected = i if buttons[i].button_pressed else -1
	_show_name()

func _hover(i: int, entered: bool) -> void:
	if entered:
		hovered = i
	elif hovered == i:
		hovered = -1
	_show_name()

func _show_name() -> void:
	named = hovered
	if named < 0:
		named = buttons.find(get_viewport().gui_get_focus_owner() as Button)
	if named < 0 or not buttons[named].visible:
		named = selected
	caption.visible = named >= 0
	if caption.visible:
		shown_count = -1
		_update_caption()
		_place_name()

func _spell_count(spell: Resource) -> int:
	if spell == Build.MUSCLE: return actor.muscle_uses
	if spell == Build.INVISIBLE: return ceili(actor.invisible_left)
	if spell == Build.CALM: return ceili(actor.pleasure.calm_left)
	return 0

func _assisted_slot() -> StringName:
	for slot in actor.body.Binding.HOOK_ASSISTS:
		var strap = actor.body.binding_at(slot)
		if strap and strap.hook_assisted:
			return slot
	return &""

func _update_caption() -> void:
	var count := 0
	var skill: StringName = Skills.NAMES.keys()[named-first_skill] if named>=first_skill else &""
	if skill:
		count = actor.build.skill(skill)
		if skill == &"focus": count = int(actor.dodge_ready)
		if skill == &"breath": count = roundi(actor.breathing_bonus()*1000)
		if skill == &"blade": count = actor.blade_uses_left()
	elif named >= first_spell:
		count = _spell_count(SpellBuffs[named - first_spell])
	elif named == Id.INTERFERENCE:
		count = roundi(100 * actor.body.binding_at(&"mouth").gag_cast_chance())
	elif named == Id.AROUSAL:
		count = actor.pleasure.penalty()
	elif named == Id.CLIMAX:
		count = ceili(actor.pleasure.lock_left)
	elif named == Id.TINGLE:
		count = 10 * actor.body.sensitivity(&"nipples")
	elif named == Id.AFTERGLOW:
		count = ceili(actor.pleasure.after_left)
	elif named == Id.MARK:
		count = ceili(actor.pleasure.mark_left)
	elif named == Id.OVERDRIVE:
		count = ceili(actor.overdrive_left)
	elif named == Id.OIL:
		var item = actor.body.binding_at(sheet.selected)
		if not item:
			return
		count = item.oiled_slips
	if named != Id.THIN_HOOK and count == shown_count:
		return
	shown_count = count
	var detail: String = Catalog.IMPACT.get(named, "")
	if skill:
		var rank: int = actor.build.skill(skill)
		detail = "%d 级 · " % rank
		if skill == &"breath": detail += "体力恢复 +%s%%" % String.num(count/10.0,1).trim_suffix(".0")
		elif skill == &"blade" and count: detail += "魔力切割剩余 %d 次" % count
		elif skill == &"focus":
			detail += "战斗中力量 +2"
			if rank >= 2: detail += "　灵巧 +2"
			if rank >= 3: detail += "　闪避 1 次" if count else "　闪避已用"
		elif skill == &"affinity":
			detail += "魔力漩涡吸收速度 ×2"
			if rank >= 2: detail += "，漩涡数量 +5"
			if rank >= 3: detail += "，回魔量 +20%"
		elif skill == &"toes":
			detail += "手能碰到脚趾时，脚可用工具解开手部拘束"
			if rank >= 2: detail += "，挣扎的基础力量和灵巧翻倍"
			if rank >= 3: detail += "。脚趾自由时可代替手施法"
			detail += "。脚趾敏感度 +%d" % Skills.TOE_BONUS[rank]
		elif skill == &"luck" or skill == &"wave":
			for i in rank: detail += Skills.rank_effect(skill, i + 1)
		elif skill == &"stride":
			detail += "加速跑、跳的额外体力消耗 −%d%%" % roundi(100 * (1 - Skills.SPRINT_COST[rank]))
			if rank >= 3: detail += "，加速时防摔（高潮除外）"
		elif skill == &"eye":
			detail += "背后的挂钩可见"
			if rank >= 2: detail += "，显示视野内的墙缝"
			if rank >= 3: detail += "和敌人的随身物品"
		elif skill == &"sense":
			detail += "感知术指向视野外最近的未知魔力漩涡"
			if rank >= 3: detail += "和保险柜"
			if rank >= 2: detail += "，并追踪视野外最近的敌人 10 秒"
		else: detail += Skills.description(skill,rank)
	elif named >= first_spell:
		var spell = SpellBuffs[named - first_spell]
		if spell == Build.MUSCLE:
			detail = "挣扎时力量、灵巧各 +2" + ("，剩余 %d 次" % count if count > 0 else "，本次生效")
		elif spell == Build.INVISIBLE:
			detail = "你可穿过敌人，敌人看不见你 · %d 秒" % count
		else:
			detail = "快感停止增长，降至施法时的 20%% · %d 秒" % count
	elif named >= first_trait:
		detail = Build.DETAILS[named - first_trait]
	elif named == Id.INTERFERENCE:
		var gag = actor.body.binding_at(&"mouth")
		var parts := "口部和手部" if gag.kind == actor.body.Binding.Kind.CLOTH_GAG else "口部"
		detail = "%s · %s施法基础成功率 %d%%" % [gag.display_name, parts, count] if count else "%s阻止口部施法" % gag.display_name
	elif named == Id.AROUSAL:
		detail = "力量、灵巧各 −%d，施法成功率下降" % count
	elif named == Id.CLIMAX:
		detail = "暂时无法行动 · %d 秒" % count
	elif named == Id.CORNER:
		detail = "接触部位挣扎力量 +%d" % actor.CORNER_STRENGTH
	elif named == Id.SCREW:
		detail = "低处接触部位挣扎力量 +%d" % actor.SCREW_STRENGTH
	elif named == Id.THIN_HOOK and actor.zipper_hook:
		detail = "拉链已勾住" if actor.zipper_hook.mount_height != actor.Item.Height.LOW else "拉链已勾住 · 低位"
	elif named == Id.THIN_HOOK:
		detail = "%s更容易滑脱，滑脱伤害 ×2" % sheet.names_by_point.get(_assisted_slot(), "")
	elif named == Id.TINGLE:
		detail = "快感自然消退速度 -%d%%" % count if count else "乳头敏感度每增加 1 点，快感自然消退速度降低 10%。"
	elif named == Id.AFTERGLOW:
		detail = "快感增量、体力上限、移速和体术伤害 -50%%，体术攻击间隔 +50%%　%02d:%02d" % [count/60,count%60]
	elif named == Id.MARK:
		detail = "快感增量 ×1.5　%02d:%02d" % [count/60,count%60]
	elif named == Id.OVERDRIVE:
		detail = "所有震动装备高档运行，不耗电　%02d:%02d" % [count/60,count%60]
	elif named == Id.OIL:
		detail = "所选拘束具的滑脱伤害 ×2，剩余 %d 次" % count
	var button := buttons[named]
	var message: String = detail if named == Id.BRACED else button.accessibility_name + (" · " + detail if detail else "")
	if caption.text != message:
		button.accessibility_description = detail
		caption.text = message
		caption_width = 0

func _place_name() -> void:
	var icon := buttons[named].get_global_rect()
	var bounds := get_global_rect()
	var width := maxi(1, floori(bounds.size.x))
	if width != caption_width:
		caption_width = width
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.custom_minimum_size.x = 0
		caption.reset_size()
		if caption.size.x > width:
			caption.custom_minimum_size.x = width
			caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			caption.reset_size()
	var x := clampf(icon.get_center().x - caption.size.x * 0.5, bounds.position.x, maxf(bounds.position.x, bounds.end.x - caption.size.x))
	# Anchor outside the entire grid so the readout never hides adjacent effects.
	var y := bounds.position.y - caption.size.y - 4
	var below := icons.get_global_rect().end.y + IconGap
	if below + caption.size.y <= bounds.end.y:
		y = below
	caption.global_position = Vector2(x, y).round()
