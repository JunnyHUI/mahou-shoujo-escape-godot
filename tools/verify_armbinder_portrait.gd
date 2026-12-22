extends "res://tools/verify_touch.gd"

const Upper := &"armbinder_upper_band"
const Wrist := &"armbinder_wrist_band"
const Sleeve := &"armbinder"

func check_bands(panel, upper: bool, wrist: bool, label: String) -> void:
	check(panel.armbinder_motion.visible and not panel.figure.visible, label + " back view")
	check(not panel.armbinder_front.surface.is_visible_in_tree(), label + " hides the front harness")
	var mat = panel.armbinder_motion.shader_material
	var layer: Texture2D = mat.get_shader_parameter(&"leather")
	check(layer.resource_path == panel.StandingLayer.Options.fabric_path("res://factory/art/qte/armbinder_leather.png"), label + " matching sleeve patch")
	check(mat.get_shader_parameter(&"hide_upper_band") == (not upper), label + " upper")
	check(mat.get_shader_parameter(&"hide_wrist_band") == (not wrist), label + " wrist")

func _check_arm(portrait, label: String) -> void:
	check(portrait.figure.visible and portrait.figure.texture == portrait.ArmAtlas and
			portrait.figure.mesh == preload("res://factory/art/qte/arm_motion.res") and
			not (portrait.still and portrait.still.visible), label + ": arm action alone")

func _capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, "capture " + label)

func _check_model(studio) -> void:
	for mask in 8:
		studio.show_armbinder(bool(mask & 1), bool(mask & 2), bool(mask & 4))
		var found := {}
		for part in studio.model.find_children("*", "MeshInstance3D", true, false):
			var group := String(part.name).get_slice("_", 0)
			var flag: int = {"Shoulders": 1, "UpperBand": 2, "WristBand": 4, "Sleeve": 8}.get(group, 0)
			check(flag != 0 and part.visible == bool((mask | 8) & flag), "model fitting %s mask %d" % [part.name, mask])
			found[group] = true
		check(found.size() == 4, "sleeve and three independent fitting groups")

func _check_flip(hud, sheet, body) -> void:
	var panel = hud.console.portrait
	var harness = panel.armbinder_front
	var flip: Button = hud.console.portrait_flip
	check(not flip.visible, "no back view without sleeve")
	check(harness.current == null and not harness.surface.visible, "no front harness without sleeve")
	sheet._select(&"wrist")
	var full_rect: Rect2 = panel.get_global_rect()
	body.equip_binding(Sleeve, body.Binding.Kind.ARMBINDER)
	await process_frame
	check(flip.is_visible_in_tree() and flip.text == "看背面" and flip.accessibility_name == "显示背后立绘" and panel.figure.visible, "ordinary front offers back")
	check(harness.current == panel.ArmbinderFront and harness.surface.is_visible_in_tree(), "ordinary front harness")
	check(panel.arms.current != null and harness.get_index() > panel.arms.get_index() and harness.get_index() > panel.chest.get_index(),
			"front harness above leather layers")
	check(harness.surface.material == panel.cloth_material, "front harness follows cloth movement")
	var button_rect := flip.get_global_rect()
	check(root.get_visible_rect().encloses(button_rect) and not button_rect.intersects(panel.get_global_rect()), "flip fits below art")
	check(not button_rect.intersects(hud.console.item_dock.get_global_rect()), "flip clears inventory")
	await _capture("front")
	tap(flip)
	check(sheet.selected == &"wrist" and flip.text == "看正面" and flip.accessibility_name == "显示正面立绘", "touch flips without changing selection")
	check_bands(panel, false, false, "manual back")
	sheet._select(&"mid_upper_arm")
	check(body.add_lock(&"shoulder_left"), "refresh equipment with shoulder lock")
	await process_frame
	check_bands(panel, false, false, "manual back survives selection and refresh")
	await _capture("back")
	body.equip_binding(&"suit")
	check(body.is_worn(&"suit") and body.is_worn(Sleeve), "suit retains sleeve")
	check(flip.visible and panel.figure.visible and not panel.armbinder_motion.visible, "suit clears pinned sleeve view")
	check(panel.figure.texture == panel.SuitArt, "suit front replaces sleeve")
	check(harness.current == null and not harness.surface.visible, "outer suit covers front harness")
	tap(flip)
	check(panel.suit_back.visible and not panel.figure.visible and not panel.armbinder_motion.visible, "outer suit takes precedence")
	check(body.open_zipper(&"suit"), "remove suit")
	check(not panel.suit_back.visible, "back hidden after suit removal")
	check(sheet.selected == &"mid_upper_arm", "restore selected inner item after suit removal")
	await process_frame
	check(flip.is_visible_in_tree() and flip.text == "看背面" and flip.accessibility_name == "显示背后立绘" and panel.figure.visible and panel.figure.texture != panel.SuitArt, "suit removal clears pinned back")
	check(harness.surface.is_visible_in_tree(), "suit removal reveals front harness")
	tap(flip)
	check_bands(panel, false, false, "touch offers back again after suit removal")
	body.take_off(Sleeve)
	check(not flip.visible and panel.figure.visible and not panel.armbinder_motion.visible, "remove pinned sleeve")
	check(harness.current == null and harness.surface.mesh == null, "sleeve removal clears front harness")
	check(panel.get_global_rect().is_equal_approx(full_rect), "hidden flip releases portrait space")

	body.equip_binding(Sleeve, body.Binding.Kind.REINFORCED_ARMBINDER)
	check(panel.figure.visible and flip.is_visible_in_tree() and flip.text == "看背面" and flip.accessibility_name == "显示背后立绘", "reinforced resets pinned back")
	check(harness.current == panel.ArmbinderFront and harness.surface.is_visible_in_tree(), "reinforced front harness")
	sheet._select(Upper)
	check_bands(panel, true, true, "automatic preview resumes")
	check(flip.text == "看正面" and flip.accessibility_name == "显示正面立绘", "automatic back offers front")
	var click := InputEventMouseButton.new()
	click.position = flip.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	for pressed in [true, false]:
		click.pressed = pressed
		root.push_input(click, true)
	check(panel.figure.visible and flip.text == "看背面" and flip.accessibility_name == "显示背后立绘", "mouse restores front")
	sheet._select(&"shoulder_left")
	check(body.add_lock(Upper), "refresh equipment with reinforcement lock")
	var trial = hud.get_node("StruggleTrial")
	for point in [Upper, Sleeve, &"shoulder_left"]:
		trial.portrait.present(body, point)
		_check_arm(trial.portrait, "trial ignores pinned front " + point)
	check(panel.figure.visible and not panel.armbinder_motion.visible and flip.text == "看背面" and flip.accessibility_name == "显示背后立绘", "front survives selection, refresh and trial")
	body.take_off(&"shoulder_right")
	check(body.is_worn(Sleeve) and body.is_worn(Upper) and body.is_worn(Wrist) and not body.is_worn(&"shoulder_left"),
			"removing straps keeps reinforced sleeve and bands")
	check(harness.current == null and not harness.surface.visible and panel.arms.current != null,
			"removing straps reveals leather without front harness")
	body.take_off(Sleeve)
	body.equip_binding(Sleeve, body.Binding.Kind.ARMBINDER)
	sheet._select(Sleeve)
	check_bands(panel, false, false, "removal clears pinned front")

func run() -> void:
	var slots = load("res://factory/save_slots.gd")
	change_scene_to_file(slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	var sheet = hud.get_node("BodyInspector")
	var panel = hud.console.portrait
	var body = current_scene.player.body
	body.primary_family = body.Binding.Family.LEATHER
	check(sheet.names_by_point[&"mid_upper_arm"] == "大臂上侧" and not body.standard_slot(&"upper_arm_top") and body.standard_slot(&"mid_upper_arm"), "single upper arm slot")
	check(body.LIMBS[0].size() == 7 and body.LIMBS[0][0] == &"mid_upper_arm", "upper arm starts the chain")
	body.equip_binding(&"mid_upper_arm")
	var upper_frame = panel.arms.texture
	check(upper_frame != null and body.arm_impairment == 1, "upper arm front layer")
	body.equip_binding(&"wrist")
	body.equip_binding(Sleeve, body.Binding.Kind.ARMBINDER)
	sheet._select(Sleeve)
	check_bands(panel, false, false, "ordinary over inner belts")
	check(panel.arms.texture == upper_frame and body.covered_by_armbinder(&"mid_upper_arm"), "upper layer inherited with inner rules")
	var motion = panel.armbinder_motion
	var saved: Dictionary
	for first in [Upper, Wrist]:
		body.equip_binding(Sleeve, body.Binding.Kind.REINFORCED_ARMBINDER)
		sheet._select(first)
		check_bands(panel, true, true, "reinforced")
		check(body.add_lock(first) and body.unlock(first), "unlock first band")
		check_bands(panel, true, true, "unlocked but still worn")
		var trial = hud.get_node("StruggleTrial")
		trial.portrait.present(body, first)
		trial.shade.show()
		_check_arm(trial.portrait, "trial target")
		var adjacent: Array[StringName] = []
		body._apply_escape_wear(first, Method.STRUGGLE, 9999.0, 0.0, INF, adjacent, Callable(), Callable(), false)
		check(not body.is_worn(first) and sheet.selected == Sleeve, "escaped band returns selection to sleeve")
		check_bands(panel, first == Wrist, first == Upper, "one remaining")
		_check_arm(trial.portrait, "band removed during trial")
		trial.shade.hide()
		trial.portrait.present(body, &"wrist")
		_check_arm(trial.portrait, "inner belt")
		if first == Upper:
			saved = State.capture(current_scene)
		body.apply_tool(Wrist if first == Upper else Upper, Method.CUT, 1.0)
		check_bands(panel, false, false, "cut last band")
		check(panel.armbinder_motion == motion, "same animation instance")
		body.take_off(Sleeve)
		check(panel.figure.visible and not motion.visible, "front restored")
	await _check_flip(hud, sheet, body)
	_check_model(sheet.studio)
	var old := &"upper_arm_top"
	var arm := &"mid_upper_arm"
	saved.actor.wear[old] = saved.actor.wear[arm]
	saved.actor.wear.erase(arm)
	saved.shift.loadout = {old: saved.actor.wear[old], arm: saved.actor.wear[old]}
	saved.shift.timers._last_count = 2
	saved.shift.timers._last_locks.assign({old: true, arm: false})
	var both := saved.duplicate(true)
	both.actor.wear[arm] = {"durability": 17}
	both.action = {"slot": old}
	State._migrate_arm(both)
	check(both.actor.wear[arm].durability == 17 and not both.has("action"), "prefer existing middle item and cancel obsolete action")
	check(slots._can_restore(saved) and slots.load_run(self, saved), "reload partial reinforcement")
	await scene_changed
	hud = current_scene.get_node("Overlay/Location")
	hud.get_node("BodyInspector")._select(Sleeve)
	check_bands(hud.console.portrait, false, true, "restored")
	body = current_scene.player.body
	var patrol = current_scene.get_node("PatrolEncounter")
	check(body.is_worn(arm) and not body.is_worn(old), "old upper item migrates on load")
	check(patrol._last_count == 1 and patrol._last_loadout.keys() == [arm] and patrol._last_locks.get(arm) == false and not patrol._last_locks.has(old), "patrol baseline merged")
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("ARMBINDER ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
