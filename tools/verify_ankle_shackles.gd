extends "res://tools/verify_touch.gd"

const Binding := State.Binding
const Portrait := preload("res://factory/portrait_panel.gd")
var panel: Portrait
var body: Portrait.Body
var view := SubViewport.new()
var mesh := MeshInstance2D.new()

func _atlas() -> void:
	var art := Portrait.AnkleShackles.get_image()
	check(art.get_size() == Vector2i(662, 1280), "shackle atlas with four padded strips")
	for i in 4:
		var y := i * 320 - 1888
		if i < 2:
			for point in [Vector2i(388, 2045), Vector2i(439, 2029)]:
				check(art.get_pixel(point.x, point.y+y).a < 0.05, "open chain links")
			for point in [Vector2i(391, 2056), Vector2i(448, 2020), Vector2i(286, 2050), Vector2i(518, 1998),
					Vector2i(431, 2018), Vector2i(380, 2033), Vector2i(343, 2039)]:
				check(art.get_pixel(point.x, point.y+y).a > 0.95, "solid silver highlights")
		else:
			check(art.get_pixel(329, 1936+y).a < 0.1, "narrow shin gap clears paper")
			check(art.get_pixel(328, 2030+y).a < 0.05, "closed shin gap")
			check(art.get_pixel(326, 2130+y).a < 0.1 if i == 3 else art.get_pixel(326, 2130+y).a > 0.9,
					"single connector clearance")
			check(art.get_pixel(327, 2090+y).r8 < 140 if i == 3 else art.get_pixel(327, 2090+y).r8 > 160,
					"connector versus touching cuffs")

func _inspect(label: String, expected: int, phase := 0.0) -> void:
	var mat := panel.leg_material
	check(mat.get_shader_parameter(&"cuff_pose") == expected, "ankle pose " + label)
	check(mat.get_shader_parameter(&"wearing_heels") == body.wearing_heels, "shoes " + label)
	if DisplayServer.get_name() == "headless": return
	panel.idle_time = phase
	panel._process(0.0)
	# Share the HUD's live deformed mesh and material, at source resolution.
	mesh.mesh = panel.figure.surface.mesh
	mesh.texture = panel.figure.surface.texture
	mesh.material = mat
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := view.get_texture().get_image()
	check(frame.get_pixel(32, 2050-1536).a8 < 5, "shackle strip must keep transparent sides " + label)
	var area := Rect2i(214, 1930-1536, 373, 178) if expected == 5 else Rect2i(232, 2056-1536, 186, 98)
	var silver := 0
	var red := 0
	var chain := 0
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var pixel := frame.get_pixel(x, y)
			if pixel.a8 < 190: continue
			if pixel.g8 > 110 and abs(pixel.r8 - pixel.b8) < 34:
				silver += 1
				if x > 360 and x < 460: chain += 1
			# The right shoe strap rises to y=2007 at the upper swing limit.
			if pixel.r8 - pixel.g8 > 50 and (x < 465 or y < 2006-1536):
				red += 1
	check(silver > 4800, "two silver cuffs " + label)
	check(expected != 5 or chain > 400, "large chain " + label)
	check(red < 6, "no leather cuff " + label)
	if not OS.get_cmdline_user_args().is_empty():
		check(frame.save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png")) == OK, "capture " + label)

func _check_shackle_sources() -> void:
	if DisplayServer.get_name() == "headless": return
	var mat := panel.leg_material
	var missing := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	missing.fill(Color("8080ff"))
	var placeholder := ImageTexture.create_from_image(missing)
	for slot in [&"heel_plates", &"metal_plates"]:
		var original = mat.get_shader_parameter(slot)
		mat.set_shader_parameter(slot, placeholder)
		await _inspect("missing_" + str(slot), 7)
		mat.set_shader_parameter(slot, original)

func _remove(site: StringName) -> void:
	body.unlock(site)
	body.take_off(site)
	check(not body.is_worn(site), "removed " + site)

func run() -> void:
	_atlas()
	change_scene_to_file(preload("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	panel = hud.console.portrait
	panel.set_process(false)
	body = current_scene.player.body
	for site in body._worn.keys(): _remove(site)
	view.size = Vector2i(662, 874)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	mesh.position.y = -1536
	mesh.texture_filter = panel.figure.surface.texture_filter
	view.add_child(mesh)
	for family in [Binding.Family.ROPE, Binding.Family.LEATHER]:
		body.primary_family = family
		body.equip_binding(&"below_knee")
		body.equip_binding(&"ankle", Binding.Kind.SHORT_ANKLE_SHACKLES)
		var prefix := "rope" if family == Binding.Family.ROPE else "leather"
		for heels in [false, true]:
			var label := prefix + ("_heels" if heels else "_bare")
			if heels: body.equip_binding(&"footwear")
			for phase in [0.0, 3.08, 6.03]:
				await _inspect(label + "_spread_" + str(int(phase)), 5, phase)
			for point in [&"mid_calf", &"sole", &"toes"]:
				if heels and point == &"toes": continue
				body.equip_binding(point, Binding.Kind.TOE_CUFFS if point == &"toes" else -1)
				await _inspect(label + "_" + point, 6)
				_remove(point)
				check(panel.leg_material.get_shader_parameter(&"cuff_pose") == 5, "restore chain after " + point)
			_remove(&"ankle")
			body.equip_binding(&"ankle", Binding.Kind.ANKLE_SHACKLES)
			if not heels and family == Binding.Family.LEATHER:
				await _check_shackle_sources()
			await _inspect(label + "_linked", 7)
			body.equip_binding(&"sole")
			await _inspect(label + "_linked_sole", 7, 3.08)
			_remove(&"sole")
			_remove(&"ankle")
			check(panel.leg_material.get_shader_parameter(&"cuff_pose") == (4 if family == Binding.Family.ROPE and not heels else 0),
					"original knee pose after removal")
			if not heels: body.equip_binding(&"ankle", Binding.Kind.SHORT_ANKLE_SHACKLES)
		_remove(&"footwear")
		_remove(&"below_knee")
	view.queue_free()
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("ANKLE SHACKLES ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
