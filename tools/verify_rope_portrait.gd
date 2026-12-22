extends "res://tools/verify_touch.gd"

const Binding := State.Binding
const Portrait := preload("res://factory/portrait_panel.gd")

func _capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[0].path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, "capture " + label)

func _check_thigh_edges(atlas: Image) -> void:
	# Registered silhouette above, on and below the outer turns of the first wrap.
	var base := Portrait.StandingLayer.Options.fabric(Portrait.BaseArt.resource_path).get_image()
	for grade in 3:
		var origin := grade * 662
		for seam in [Rect2i(175, 1178, 312, 7), Rect2i(175, 1328, 312, 6)]:
			check(base.get_region(seam).get_data() == atlas.get_region(Rect2i(
				seam.position + Vector2i(origin, -1168), seam.size)).get_data(), "rope thigh shadow stops at slot cut")
		var previous := atlas.get_pixel(origin + 373, 1183 - 1168)
		for y in range(1184, 1197):
			var current := atlas.get_pixel(origin + 373, y - 1168)
			check(absf(current.r - previous.r) < 0.025, "rope upper shadow changes gradually")
			previous = current
		for row in [Vector3i(1218, 93, 564), Vector3i(1231, 100, 558), Vector3i(1236, 104, 558),
				Vector3i(1243, 104, 557), Vector3i(1266, 109, 553)]:
			var y: int = row.x - 1168
			for edge in [row.y, row.z]:
				var step := 1 if edge == row.y else -1
				check(atlas.get_pixel(origin + edge - 2 * step, y).a < 0.1 and
					atlas.get_pixel(origin + edge + 2 * step, y).a > 0.9, "rope thigh contour " + str(row))

func _check_spread_art(atlas: Image) -> void:
	# From the registered red reference, in spread-band coordinates. The old
	# tilted copy of the closed wrap crossed the gap above the lower knot.
	var strands := {Vector2i(252, 173): Color("#7c3340"), Vector2i(360, 125): Color("#bd4757"),
			Vector2i(488, 58): Color("#9a3b4c")}
	var cuffs := Portrait.AnkleCuffs.get_image()
	var feet := Portrait.SpreadFeet.get_image()
	check(not feet.get_region(Rect2i(356, 216, 91, 175)).get_used_rect().has_area(), "free ankles have no chain")
	check(feet.get_used_rect().end.y < feet.get_height(), "spread toe outline clears the bottom edge")
	for grade in [2, 3, 4]:
		var origin := Vector2i((grade - 2) * 662, 1456)
		for pos in strands:
			var c := atlas.get_pixelv(origin + pos)
			var dye := c.r > c.g and c.g - c.b > 0.05
			if grade == 3: dye = c.is_equal_approx(strands[pos])
			if grade == 4: dye = c.b > c.g and c.g > c.r
			check(c.a > 0.95 and dye, "spread rope %d strand %s" % [grade, pos])
		for y in [100, 158]:
			check(atlas.get_pixelv(origin + Vector2i(359, y)).a < 0.05, "spread rope knot clearance")
		var fringe := atlas.get_pixelv(origin + Vector2i(355, 150))
		check(fringe.a > 0.5 and fringe.g8 < atlas.get_pixelv(origin + Vector2i(360, 125)).g8,
				"spread knot edge stays darker than the lit strand")
		# Linear filtering at the lower cut must sample more calf, never the red shoe insert.
		for edge in [Rect2i(226, 16, 242, 2), Rect2i(214, 206, 120, 10), Rect2i(410, 206, 120, 10)]:
			var base := cuffs.get_region(Rect2i(edge.position + Vector2i(0, 104), edge.size))
			check(atlas.get_region(Rect2i(edge.position + origin, edge.size)).get_data() == base.get_data(),
					"spread rope joins calf plate")

func _inspect_spread(panel: Portrait, grade: int, label: String) -> void:
	await RenderingServer.frame_post_draw
	var pose := root.get_final_transform() * panel.figure.surface.get_global_transform_with_canvas()
	var screen := root.get_texture().get_image()
	if panel.leg_material.get_shader_parameter(&"cuff_pose") == 4:
		for ankle in [Vector2(520, 1978), Vector2(290, 2068)]:
			var stocking := screen.get_pixelv(Vector2i(pose * ankle))
			check(stocking.r > stocking.b and stocking.r8 - stocking.b8 < 32, "uncuffed stocking " + label)
	var frame := screen.get_region(Rect2i(pose * Rect2(190, 1590, 350, 166)))
	# Count light brown, red and blue separately, excluding the stockings and panel background.
	var dyes := Vector3i.ZERO
	for x in frame.get_width():
		for y in frame.get_height():
			var c := frame.get_pixel(x, y)
			if c.r > c.g and c.g8 - c.b8 > 14: dyes.x += 1
			if c.r8 - maxi(c.g8, c.b8) > 48 and c.b >= c.g: dyes.y += 1
			if c.b8 - c.r8 > 50 and c.g > c.r: dyes.z += 1
	check(dyes[grade - 2] > frame.get_width() * frame.get_height() * 0.1 and (grade == 3 or dyes.y <= 2),
			"spread rope dye %s %s" % [label, dyes])
	if not OS.get_cmdline_user_args().is_empty():
		check(frame.save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png")) == OK, "capture " + label)

func _check_spread_motion(panel: Portrait, body: Portrait.Body, pose: int, heels := false) -> void:
	var mat := panel.leg_material
	panel.set_process(false)
	for grade in [2, 3, 4]:
		body.equip_binding(&"below_knee", Binding.Kind.ROPE, false, false, grade == 3, grade == 4)
		check(mat.get_shader_parameter(&"cuff_pose") == pose and mat.get_shader_parameter(&"wearing_heels") == heels,
				"spread rope with independent footwear")
		if DisplayServer.get_name() == "headless": continue
		for phase in [0.0, 3.08, 6.03]:
			panel.idle_time = phase
			panel._process(0.0)
			await _inspect_spread(panel, grade, "spread_%d_%d_%d_%d" % [pose, int(heels), grade, phase])
	panel.set_process(true)

func _check_free_ankles(panel: Portrait, body: Portrait.Body) -> void:
	var mat := panel.leg_material
	body.equip_binding(&"above_knee")
	await _check_spread_motion(panel, body, 4)
	check(mat.get_shader_parameter(&"cuff_level") == 0 and not body.is_worn(&"ankle"), "rope without cuffs")
	for point in [&"mid_calf", &"ankle", &"sole", &"toes", &"footwear", &"suit"]:
		body.equip_binding(point)
		check(body.is_worn(point) and mat.get_shader_parameter(&"cuff_pose") == 0, "closed pose with " + point)
		if point == Binding.SUIT_FRONT: body.open_zipper(point)
		else: body.take_off(point)
		check(mat.get_shader_parameter(&"cuff_pose") == 4, "spread rope restored after " + point)
	body.equip_binding(&"toes", Binding.Kind.TOE_CUFFS)
	check(mat.get_shader_parameter(&"foot_plate") == Portrait.ToeCuffs, "toe cuffs replace spread feet")
	body.unlock(&"toes")
	body.take_off(&"toes")
	check(mat.get_shader_parameter(&"foot_plate") == Portrait.SpreadFeet, "spread feet restored after toe cuffs")
	body.take_off(&"below_knee")
	check(mat.get_shader_parameter(&"cuff_pose") == 0, "thigh rope alone keeps standing pose")
	body.take_off(&"above_knee")

func _check_mixed_cuffs(panel: Portrait, body: Portrait.Body) -> void:
	var mat := panel.leg_material
	var band := 1 << body.LIMBS[1].find(&"below_knee")
	await _check_spread_motion(panel, body, 1)
	body.equip_binding(&"footwear")
	await _check_spread_motion(panel, body, 1, true)
	body.equip_binding(&"mid_calf")
	check(mat.get_shader_parameter(&"cuff_pose") == 2, "mid calf closes spread legs")
	body.take_off(&"mid_calf")
	body.take_off(&"below_knee")
	check(mat.get_shader_parameter(&"cuff_pose") == 1 and not (mat.get_shader_parameter(&"worn_slots") & band),
			"bare spread calf restored")
	body.set_sample_worn(&"below_knee", true, Binding.Kind.BELT)
	check(mat.get_shader_parameter(&"worn_slots") & band and not (mat.get_shader_parameter(&"rope_slots") & band),
			"leather replaces spread rope")

func run() -> void:
	change_scene_to_file(preload("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	var sheet = hud.get_node("BodyInspector")
	var panel = hud.console.portrait
	var body = current_scene.player.body
	for site in body._worn.keys():
		body.unlock(site)
		body.take_off(site)
	body.primary_family = Binding.Family.ROPE
	var mat: ShaderMaterial = panel.leg_material
	check(mat.get_shader_parameter(&"rope_legs") == panel.RopeLegs, "registered rope atlas")
	var atlas: Image = panel.RopeLegs.get_image()
	_check_thigh_edges(atlas)
	_check_spread_art(atlas)
	for i in body.LIMBS[1].size():
		var point: StringName = body.LIMBS[1][i]
		check(body.default_kind(point) == (Binding.Kind.FINE_ROPE if i >= 6 else Binding.Kind.ROPE), "rope type " + point)
		for grade in [2, 3, 4]:
			body.equip_binding(point, body.default_kind(point), false, false, grade == 3, grade == 4)
			check(mat.get_shader_parameter(&"rope_slots") == (1 << i), "single rope " + point)
			check(mat.get_shader_parameter(&"advanced_slots") == ((1 << i) if grade == 3 else 0), "red " + point)
			check(mat.get_shader_parameter(&"navy_slots") == ((1 << i) if grade == 4 else 0), "blue " + point)
			check(mat.get_shader_parameter(&"cuff_pose") == (4 if point == &"below_knee" else 0), "rope pose " + point)
			if grade == 2:
				await _capture("single_" + point)
		body.take_off(point)
		check(mat.get_shader_parameter(&"rope_slots") == 0, "removed rope " + point)
	await _check_free_ankles(panel, body)
	for grade in [2, 3, 4]:
		for point in body.LIMBS[1]:
			body.equip_binding(point, body.default_kind(point), false, false, grade == 3, grade == 4)
		check(mat.get_shader_parameter(&"rope_slots") == 255, "complete grade " + str(grade))
		await _capture("rope_" + str(grade))
	for i in body.LIMBS[1].size():
		var point: StringName = body.LIMBS[1][i]
		body.equip_binding(point, body.default_kind(point), false, false, i % 3 == 1, i % 3 == 2)
	check(mat.get_shader_parameter(&"rope_slots") == 255, "eight independent ropes")
	await _capture("ropes")
	var qte = hud.get_node("StruggleTrial")
	qte.portrait.present(body, &"ankle")
	qte.shade.show()
	check(qte.portrait.figure.is_visible_in_tree() and qte.portrait.figure.texture == qte.portrait.LegAtlas, "ankle rope uses leg motion")
	body.take_off(&"mid_thigh")
	check(mat.get_shader_parameter(&"rope_slots") == 253 and qte.portrait.figure.is_visible_in_tree() and
			not (qte.portrait.still and qte.portrait.still.visible), "remaining ropes update in sidebar only")
	qte.shade.hide()
	body.equip_binding(&"footwear")
	body.equip_binding(&"sole", Binding.Kind.FINE_ROPE, false, false, false, true)
	check(mat.get_shader_parameter(&"wearing_heels") and mat.get_shader_parameter(&"rope_slots") == 125, "shoe with sole rope and no toe rope")
	await _capture("heels")
	body.equip_binding(&"mid_upper_arm")
	check(panel.arms.texture == null, "no leather substitute for upper arm rope")
	body.equip_binding(&"nipples")
	check(not body.is_worn(body.chest_belt_slot()) and panel.chest.texture == null, "ordinary arm rope cannot support a chest rope")
	body.take_off(&"mid_upper_arm")
	for front in Binding.Upper.Front.values():
		check(body.equip_upper_rope(front, Binding.Upper.Back.STRAIGHT), "chest: fit both front anchors")
		var bare: Texture2D = panel.arms.texture
		body.equip_binding(&"nipples")
		var chest: Binding = body.binding_at(body.chest_belt_slot())
		check(chest and chest.is_chest_rope and panel.upper_rope.chest and panel.chest.texture == null and
				panel.arms.texture != bare, "chest: real front plate without leather substitute")
		body.take_off(Binding.Upper.CHEST_ANCHORS[front])
		check(not body.is_worn(body.chest_belt_slot()) and not panel.upper_rope.chest and
				panel.arms.texture == bare, "chest: front plate restored immediately after losing an anchor")
		body.remove_upper_rope()
	body.set_sample_worn(&"mid_thigh", true, Binding.Kind.BELT)
	qte.portrait.present(body, &"mid_thigh")
	check(qte.portrait.figure.visible and qte.portrait.figure.texture == qte.portrait.LegAtlas and
			not (qte.portrait.still and qte.portrait.still.visible), "leather leg action restored")
	sheet._open()
	sheet.trial.button_pressed = true
	sheet._select(&"wrist")
	var option: Dictionary = sheet.sample_type.get_item_metadata(sheet.sample_type.selected)
	check(option.kind == Binding.Kind.ROPE and option.advanced == body.belt_preset.black, "rope run default fitting")
	sheet.equip.pressed.emit()
	check(body.binding_at(&"wrist").kind == Binding.Kind.ROPE and not sheet.add_lock.visible, "rope fitting button")
	sheet.equip.pressed.emit()
	check(not body.is_worn(&"wrist"), "remove fitted rope")
	for point in [&"thigh_root", &"sole"]:
		sheet._select(point)
		var item = body.binding_at(point)
		check(sheet.studio.source == load(sheet.ModelPaths[item.kind]) and not sheet.add_lock.visible, "rope exhibit " + point)
		await _capture("model_" + point)
	sheet._dismiss_sheet()
	body.take_off(&"mid_calf")
	body.take_off(&"sole")
	body.take_off(&"footwear")
	body.set_sample_worn(&"ankle", true, Binding.Kind.LEATHER_ANKLE_CUFFS)
	check(mat.get_shader_parameter(&"cuff_pose") == 1, "spread cuffs in mixed fitting")
	await _capture("spread")
	await _check_mixed_cuffs(panel, body)
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("ROPE PORTRAIT ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
