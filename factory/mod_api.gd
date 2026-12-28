extends Node

# A local override takes precedence over the bundled workshop.
const Mode := preload("res://factory/build_mode.gd")
const Build := preload("res://player/talent_build.gd")
const Slots := preload("res://factory/save_slots.gd")
const API_VERSION := 1
const PREFIX := "--modforge="

signal session_changed(actor: Node)

func _ready() -> void:
	if not Mode.allows_tools():
		queue_free()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(PREFIX):
			_start.call_deferred(arg.trim_prefix(PREFIX))
			return
	if preload("res://factory/display_options.gd").moonlight_enabled:
		_attach.call_deferred(load("res://mods/modforge/moonlight/entry.gd"))
		return
	queue_free()

func _start(path: String) -> void:
	if not path.is_absolute_path() or path.contains("://") or path.replace("\\","/").begins_with("//") or path.get_extension() != "gd":
		push_warning("ModForge requires an absolute local .gd path")
		queue_free()
		return
	var source := FileAccess.get_file_as_string(path)
	if source.is_empty():
		push_warning("ModForge entry unavailable: " + path)
		queue_free()
		return
	var entry := GDScript.new()
	entry.source_code = source
	if entry.reload() != OK or not entry.can_instantiate() or entry.get_instance_base_type() != &"Node":
		push_warning("ModForge entry must extend Node")
		queue_free()
		return
	_attach(entry)

func _attach(entry: GDScript) -> void:
	var core: Node = entry.new()
	core.name = "ModForge"
	add_child(core)
	get_tree().scene_changed.connect(_scene_changed)
	_scene_changed()

func _scene_changed() -> void:
	session_changed.emit(player())

func stage() -> Node:
	var scene := get_tree().current_scene
	return scene if scene and scene.is_node_ready() and scene.has_node("Player/BodyParts") else null

func player() -> Node:
	var scene := stage()
	return scene.get_node("Player") if scene else null

func body() -> Node:
	var actor := player()
	return actor.body if actor else null

func stats() -> Dictionary:
	var p := player()
	if not p: return {}
	return {"strength":p.strength, "dexterity":p.dexterity, "magic":p.magic_proficiency,
		"mana":p.mana, "mana_limit":p.mana_limit, "mana_stored":p.mana_stored,
		"stamina":p.stamina, "stamina_limit":p.stamina_limit, "pleasure":p.pleasure.value}

func equipment_options(slot: StringName) -> Array:
	var parts := body()
	return parts.sample_options(slot,true) if parts else []

func set_equipment(slot: StringName, kind: int, worn: bool, advanced := false, variant_gag := false) -> bool:
	var parts := body()
	if not parts: return false
	if worn:
		var valid := false
		for option in parts.sample_options(slot,true):
			if option.kind == kind and option.advanced == advanced and option.dildo_gag == variant_gag:
				valid = true
				break
		if not valid: return false
	else:
		var current = parts.binding_at(slot)
		if not current or current.kind != kind: return false
		variant_gag = current.dildo_gag
	parts.set_sample_worn(slot,worn,kind,variant_gag,advanced)
	var item = parts.binding_at(slot)
	if not worn: return item == null
	return item != null and item.kind == kind and item.advanced == advanced and item.dildo_gag == variant_gag

func limits() -> Dictionary:
	return {"api":API_VERSION, "max_level":Build.Progress.MAX_LEVEL, "max_credit":Build.Progress.LIMIT,
		"attribute_cap":Build.Progress.ATTRIBUTE_CAP, "skill_slots":Build.Skills.MAX_SLOTS,
		"extra_spell_slots":Build.Progress.EXTRA_SPELL_CAP, "spell_slot_price":Build.Progress.SPELL_SLOT_PRICE,
		"save_slots":Slots.COUNT}

func catalog() -> Dictionary:
	var spells := {}
	for spell in Build.OPTIONS:
		spells[spell.resource_path] = {"name":spell.resource_name,"cost":spell.slot_cost}
	return {"skills":Build.Skills.NAMES.duplicate(), "costs":Build.Skills.COST.duplicate(), "spells":spells}

func profile() -> Build:
	return Build.new()

func loadout() -> Dictionary:
	var actor := player()
	var draft: Build = actor.build if actor else profile()
	return {"skills":draft.skills.duplicate(), "skill_capacity":draft.capacity(),
		"spells":draft.loadout.map(func(spell): return spell.resource_path), "spell_capacity":draft.spell_capacity()}

# Mods address spells by file path, as catalog() and loadout() return them. An id works too.
func set_spell(draft: Build, path: String, on: bool) -> bool:
	var spell := Build.find(path)
	if spell not in Build.OPTIONS: return false
	draft.equip(spell, on)
	return draft.loadout.has(spell) == on

func save_info(slot: int) -> Dictionary:
	if slot < 1 or slot > Slots.COUNT: return {}
	var record := Slots.read(slot)
	if not record.has("data"): return {"error":record.get("error","")}
	var data: Dictionary = record.data
	return {"room":data.room, "time":data.time, "seconds":data.get("run_seconds",0),
		"debug":data.debug, "backup":record.get("backup",false)}
