extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error("Mod API: " + label)
		failed = true

var failed := false

func _run() -> void:
	await process_frame
	await process_frame
	var api = root.get_node_or_null("EscapeModBridge")
	if not OS.get_cmdline_user_args().has("--expect-active"):
		_check(api == null, "unexpected loader")
	elif not api or not api.has_node("ModForge"):
		_check(false, "missing plugin")
	else:
		var plugin = api.get_node("ModForge")
		_check(api.stats().is_empty() and api.player() == null, "idle session")
		_check(api.limits().api == 1 and api.limits().save_slots == 24, "contract")
		_check(api.catalog().skills.has(&"swift") and api.catalog().spells.size() >= 10, "catalog")
		_check(api.save_info(0).is_empty() and api.save_info(25).is_empty() and api.save_info(1).has("error"), "empty slots")
		var draft = api.profile()
		_check(draft.adjust_spell_slots(1), "spell slot")
		_check(not api.set_spell(draft,"unknown",true), "unknown spell")
		_check(api.set_spell(draft,draft.MUSCLE.resource_path,true), "equip spell")
		_check(api.set_spell(draft,draft.MUSCLE.resource_path,false) and api.set_spell(draft,draft.MUSCLE.id,true), "equip spell by id")
		draft.progress.tapes[&"swift"] = 13
		_check(draft.set_skill(&"swift",true), "equip skill")
		_check(not api.loadout().skills.has(&"swift"), "draft isolation")
		var before: int = plugin.changes
		change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
		await scene_changed
		await physics_frame
		_check(api.player() == current_scene.player and api.body() == current_scene.player.body, "actor")
		_check(api.stats().mana == current_scene.player.mana and plugin.changes == before+1, "session notification")
		_check(api.loadout().skills == current_scene.player.build.skills, "active build")
		var slot := &"wrist"
		_check(not api.set_equipment(slot,-500,true), "reject invalid kind")
		var item = api.body().binding_at(slot)
		if item: _check(api.set_equipment(slot,item.kind,false), "initial removal")
		var kind = api.equipment_options(slot)[0].kind
		_check(api.set_equipment(slot,kind,true), "equip")
		_check(not api.set_equipment(slot,-500,false), "wrong kind removal")
		_check(api.set_equipment(slot,kind,false), "remove")
		change_scene_to_file("res://factory/title_screen.tscn")
		await scene_changed
		await process_frame
		_check(api.player() == null and plugin.changes == before+2, "session cleanup")
	print("MOD_API_FAILED" if failed else "MOD_API_OK")
	quit(1 if failed else 0)
