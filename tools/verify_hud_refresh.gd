extends SceneTree

var errors := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("HUD refresh: " + label)

func run() -> void:
	seed(812)
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var actor = current_scene.player
	var sheet = current_scene.get_node("Overlay/Location/BodyInspector")
	var strip = sheet.effects
	var build = actor.build
	build.points = Vector3i(4,5,10)
	build.skills = {&"swift":1}
	strip._refresh()
	check(strip.active_skills == strip.skill_bits.swift, "first loadout")
	for i in 6:
		check(strip.buttons[strip.first_trait+i].visible == (i in [2,4,5]), "trait " + str(i))
	build.skills = {&"focus":1}
	actor.focus_active = false
	strip._refresh()
	check(strip.active_skills == 0, "equal-size replacement clears previous skill")
	actor.focus_active = true
	strip._refresh()
	check(strip.active_skills == strip.skill_bits.focus, "combat start")
	actor.focus_active = false
	strip._refresh()
	check(strip.active_skills == 0, "combat end")
	build.progress.tapes[&"swift"] = 13
	check(build.set_skill(&"focus",false) and build.set_skill(&"swift",true), "swap before next frame")
	strip._refresh()
	check(strip.active_skills == strip.skill_bits.swift, "in-place swap")
	build.points = Vector3i(10,4,5)
	strip._refresh()
	for i in 6:
		check(strip.buttons[strip.first_trait+i].visible == (i in [0,1,4]), "changed trait " + str(i))
	for active in [true,false]:
		actor.muscle_active = active
		for slot in [&"ankle",&"wrist",&"eyes",&"neck"]:
			sheet._select(slot)
			check(sheet.displayed_strength == actor.strength_at(slot), "strength " + slot)
			check(sheet.displayed_dexterity == actor.dexterity_at(slot), "dexterity " + slot)
			check(sheet.strength_readout.last_values.x == actor.personal_strength_at(slot), "personal strength " + slot)
	var stamina = current_scene.get_node("Overlay/Location").console.endurance
	actor.stamina = 0.0
	for row in [[0.0,10.0/actor.stamina_limit],[10.0,0.20],[0.20*actor.stamina_limit,0.35],[0.35*actor.stamina_limit,0.50],[0.5*actor.stamina_limit,0.50]]:
		actor.stamina = row[0]
		check(stamina.warning and is_equal_approx(stamina.threshold,row[1]), "stamina: next threshold uses original marker " + str(row[0]))
		check(stamina.tooltip_text == actor.body.Status.NEXT_RECOVERY[actor.recovery_stage()], "stamina: matching tooltip")
	actor.stamina += 0.01
	check(not stamina.warning and stamina.tooltip_text == stamina.caption, "stamina: original gauge after recovery")
	print("HUD REFRESH ",checks," checks ",errors," errors")
	quit(int(errors > 0))
