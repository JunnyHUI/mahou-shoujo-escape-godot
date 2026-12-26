extends SceneTree

# Checks that each spell's own .tres is the only source of its data, text and saved id.
const FOLDER := "res://player/"
const TALENTS := FOLDER + "talent_build.gd"
# Saved runs and presets store these ids, so neither a name nor its order may change.
const IDS := ["perception_spell", "unlock_spell", "magic_bolt_spell", "muscle_spell", "decoy_spell", "invisible_spell", "calm_spell",
	"remote_spell", "burst_spell", "blade_spell", "teleport_spell", "dazzle_spell", "blink_spell"]
const Face := preload("res://factory/command_face.gd")
const Guide := preload("res://factory/guide_catalog.gd")
var checks := 0
var failures := 0
var Talents
var stage
var p

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error("Spells: " + message)

# Later checks need these entry points. Without them, name what is missing and stop.
func ready_to_check() -> bool:
	var constants: Dictionary = Talents.get_script_constant_map()
	check(constants.has("SPELLS"), "talent_build.gd 没有 13 个法术的名册 SPELLS")
	for id in IDS:
		check("id" in load(FOLDER + id + ".tres"), id + " 没有写 id")
	return failures == 0

func roster() -> void:
	var files := Array(ResourceLoader.list_directory(FOLDER)).filter(func(file): return file.ends_with("_spell.tres"))
	check(Talents.SPELLS.map(func(spell): return spell.id) == IDS, "名册的 id 或次序与约定不符：%s" % [Talents.SPELLS.map(func(spell): return spell.id)])
	check(files.size() == Talents.SPELLS.size(), "player/ 下有 %d 份法术文件，名册有 %d 个" % [files.size(), Talents.SPELLS.size()])
	for file in files:
		check(load(FOLDER + file) in Talents.SPELLS, file + " 不在名册里")
	var tints := {}
	for spell in Talents.SPELLS:
		check(not spell.resource_name.is_empty() and not spell.hint.is_empty(), spell.id + " 缺名称或说明")
		check((spell.symbol in Face.Glyphs) != (spell.artwork != null), spell.id + " 的图标应为现有符号或单独素材之一")
		check(spell.sound != null, spell.id + " 缺成功音效")
		check(spell.voice.is_empty() or ResourceLoader.exists("res://factory/audio/albion/reaction/%s/01.wav" % spell.voice), spell.id + " 的台词没有录音")
		# Flashes are drawn by effect, so spells sharing an effect must agree on its colour.
		check(tints.get_or_add(spell.effect, spell.tint) == spell.tint, spell.id + " 与同效果的法术底色不同")

func strings(value, found: PackedStringArray) -> void:
	if value is Dictionary:
		for key in value: strings(value[key], found)
	elif value is Array:
		for item in value: strings(item, found)
	elif value is String: found.append(value)

func placeholders() -> void:
	var digits := RegEx.create_from_string("[0-9０-９]")
	for spell in Talents.SPELLS:
		for template: String in [spell.hint, spell.brief, spell.status_text]:
			check(digits.search(template) == null, "%s 的说明手写了数字：%s" % [spell.id, template])
	var shown := PackedStringArray()
	for touch in [false, true]:
		for page in Guide.Page.values(): strings(Guide.entries(page, touch), shown)
	var magic = stage.perception.magic_hud
	for spell in magic.buttons:
		magic._spell_hint(spell, magic.readouts[spell])
		shown.append(magic.buttons[spell].accessibility_description)
	for rank in 4:
		p.build.skills = {&"blade": rank, &"projection": rank} if rank else {}
		for spell in Talents.OPTIONS: shown.append(p.build.spell_hint(spell))
	p.build.skills = {}
	for line in shown:
		check(not line.contains("{") and not line.contains("}") and not line.contains("%d"), "界面出现未填的占位符：" + line)

func names(spells: Array) -> Array:
	return spells.map(func(spell): return spell.id)

func saved_ids() -> void:
	var order := ["blink_spell", "calm_spell", "blade_spell"]
	var paths := order.map(func(id): return FOLDER + id + ".tres")
	check(names(Talents.spells_from_ids(order)) == order, "新写法读不回")
	check(names(Talents.spells_from_ids(paths)) == order, "旧的路径写法读不回")
	check(names(Talents.spells_from_ids(["none_spell", FOLDER + "none_spell.tres", "", 7, "calm_spell"])) == ["calm_spell"], "不认识的 id 应跳过")
	var timers := {"blink_spell": 9.0, "shared:calm_spell": 2.0, "telekinesis": 1.0, "blink_damage": 3.0}
	for prefix in ["", FOLDER]:
		var tail := ".tres" if prefix else ""
		p.spell_cooldowns = {prefix + "blink_spell" + tail: 9.0, "shared:" + prefix + "calm_spell" + tail: 2.0, "telekinesis": 1.0, "blink_damage": 3.0}
		check(p.spell_cooldowns == timers, "冷却记录读回后不一致：%s" % p.spell_cooldowns)
	p.cast_spell(Talents.CALM)
	var data: Dictionary = stage.RunState.capture(stage)
	check(data.build.spells == names(p.build.loadout) and data.cast.spell == "calm_spell", "局内存档没有改记 id")
	check(not str([data.build, data.cast, data.actor.values.spell_cooldowns]).contains("res://"), "局内存档仍写着文件路径")
	p.cancel_cast()
	p.spell_cooldowns.clear()

# Changes one field, then reads the effect and every text that quotes it.
func edited(spell, field: String, value, effect: Callable, texts: Callable) -> void:
	var kept = spell.get(field)
	spell.set(field, value)
	check(effect.call(), "%s.%s 改了，实际效果没有跟着变" % [spell.id, field])
	for text: String in texts.call():
		check(text.contains(str(value)), "%s.%s 改了，说明没有跟着变：%s" % [spell.id, field, text])
	spell.set(field, kept)

func cast(spell) -> void:
	p.mana = p.mana_limit
	p.spell_cooldowns.clear()
	p.cast_spell(spell)
	if p.casting: p._advance_cast(100.0)

func single_source() -> void:
	var magic = stage.perception.magic_hud
	var encounter = stage.get_node("PatrolEncounter")
	var page := func(spell): return Guide.entries(Guide.Page.SPELLS).filter(func(row): return row.title == spell.resource_name)[0].sections["效果"]
	var both := func(spell): return [p.build.spell_hint(spell), page.call(spell)]
	edited(Talents.INVISIBLE, "duration", 21.0, func(): cast(Talents.INVISIBLE); return p.invisible_left == 21.0, func(): return both.call(Talents.INVISIBLE).map(func(text): return text.replace("21", "21.0")))
	p.invisible_left = 0.0
	edited(Talents.MUSCLE, "uses", 7, func(): cast(Talents.MUSCLE); return p.muscle_uses == 7, both.bind(Talents.MUSCLE))
	p.muscle_active = true
	var plain: int = p.dexterity_at(&"wrist") - Talents.MUSCLE.bonus
	edited(Talents.MUSCLE, "bonus", 6, func(): return p.dexterity_at(&"wrist") == plain + 6, both.bind(Talents.MUSCLE))
	p.muscle_active = false
	edited(Talents.CALM, "duration", 13.0, func(): cast(Talents.CALM); return p.pleasure.calm_left == 13.0, func(): return (both.call(Talents.CALM) + [magic._effect(Talents.CALM)]).map(func(text): return text.replace("13", "13.0")))
	p.pleasure.calm_left = 0.0
	edited(Talents.DECOY, "duration", 77.0, func(): return encounter.decoy_duration() == 77.0, func(): return both.call(Talents.DECOY).map(func(text): return text.replace("77", "77.0")))
	edited(Talents.BLINK, "reach", 2.5, func(): return stage.spell_reach(Talents.BLINK) == 100.0, both.bind(Talents.BLINK))
	edited(Talents.BLADE, "uses", 6, func(): return p.blade_limit() == 6 and p.make_magic_knife().maximum_uses == 6, func(): return both.call(Talents.BLADE) + [magic._effect(Talents.BLADE), str(Guide.entries(Guide.Page.HELP))])
	edited(Talents.BOLT, "damage", 9, func(): return p.bolt_damage(0.0) == 9, func(): return [magic._effect(Talents.BOLT)])
	var unit = encounter.enemies[0]
	unit.global_position = p.global_position + Vector2(6, 0)
	unit.health = 60
	edited(Talents.BURST, "damage", 23, func(): stage._burst(p.global_position); return unit.health == 37, func(): return [])
	edited(Talents.DAZZLE, "resist_seconds", 19.0, func(): unit.dazzle(); return unit.dazzle_left == 19.0, func(): return both.call(Talents.DAZZLE).map(func(text): return text.replace("19", "19.0")))

func run() -> void:
	Talents = load(TALENTS)
	if ready_to_check():
		roster()
		stage = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
		p = stage.get_node("Player")
		p.debug_all_spells = false
		p.build.points = Vector3i(0, 0, 10)
		p.build.skills = {}
		p.build.loadout.assign(Talents.OPTIONS)
		root.add_child(stage)
		current_scene = stage
		await physics_frame
		stage.process_mode = Node.PROCESS_MODE_DISABLED
		for slot in p.body._worn.keys(): p.body._remove_binding(slot)
		p.pleasure.value = 0.0
		placeholders()
		saved_ids()
		single_source()
		stage.queue_free()
		await process_frame
	print("SPELLS ", checks, " checks ", failures, " failures")
	quit(int(failures > 0))
