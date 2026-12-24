extends "res://tools/verify_touch.gd"

# The optional user argument is an existing capture directory outside the project.
const Mode := preload("res://factory/build_mode.gd")
const Portrait := preload("res://factory/portrait_panel.gd")
const Binding := State.Binding
const Rear := ["japanese", "straight", "prayer"]

var sheet
var console
var panel: Portrait
var flip: Button
var body: Portrait.Body
var graphics := DisplayServer.get_name() != "headless"
var output := ""
var fronts := {}
var backs := {}

func _pick(button: OptionButton, index: int) -> void:
	if index == button.selected: return
	button.select(index)
	button.item_selected.emit(index)

func _inspect() -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_B
		key.pressed = down
		root.push_input(key, true)
	await create_timer(0.26).timeout
	check(paused and sheet.backdrop.visible, "B opens body details")

func _click(button: BaseButton) -> void:
	await process_frame
	check(button.is_visible_in_tree() and not button.disabled and root.get_visible_rect().encloses(button.get_global_rect()),
			"reachable " + button.text)
	if graphics:
		var motion := InputEventMouseMotion.new()
		motion.position = button.get_global_rect().get_center()
		motion.relative = Vector2.RIGHT
		root.push_input(motion, true)
		check(root.gui_get_hovered_control() == button, "hover " + button.text)
	tap(button)
	await process_frame

func _save(image: Image, label: String) -> void:
	if output != "":
		check(image.save_png(output.path_join(label + ".png")) == OK, "save " + label)

func _render(area: Rect2) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().get_region(Rect2i(root.get_final_transform() * area))

func _ui(label: String) -> void:
	if not graphics or output.is_empty(): return
	var area := panel.get_global_rect()
	if flip.is_visible_in_tree(): area = area.merge(flip.get_global_rect())
	if sheet.backdrop.visible:
		area = area.merge(sheet.sheet.get_global_rect()).merge(sheet.rope_home.get_global_rect())
	_save(await _render(area), label)

func _open_trial(active: bool) -> void:
	await _inspect()
	check(not sheet.trying and not sheet.rope_controls.is_visible_in_tree(), "closed trial controls stay hidden")
	await _click(sheet.trial)
	check(sheet.trying and sheet.rope_controls.is_visible_in_tree(), "trial reveals preview")
	check(sheet.rope_style.disabled != active and sheet.rope_grade.disabled != active, "secondary controls follow preview")
	check(sheet.rope_front.item_count == 3 and sheet.rope_style.item_count == 3 and sheet.rope_grade.item_count == 3,
			"off plus two fronts, three backs, three dyes")

func _exercise_ui(label: String) -> void:
	await _open_trial(false)
	_pick(sheet.rope_front, 2)
	_pick(sheet.rope_style, 1)
	_pick(sheet.rope_grade, 2)
	await process_frame
	check(panel.get_parent() == sheet.rope_home and panel.figure.is_visible_in_tree(), "front enters trial")
	if label == "small": await _small_rings()
	for button in [sheet.rope_front, sheet.rope_style, sheet.rope_grade]:
		check(root.get_visible_rect().encloses(button.get_global_rect()) and not button.disabled, "visible " + button.text)
	for button in [sheet.rope_chest, sheet.rope_crotch, sheet.rope_tape]:
		await _click(button)
		check(button.button_pressed, "toggle " + button.text)
	check(panel.upper_rope.chest and panel.upper_rope.crotch and panel.upper_rope.taped, "all toggles reach display")
	await _ui(label + "_trial_front")
	await _click(flip)
	check(panel.rope_back and panel.rope_back.is_visible_in_tree(), "tap rear in preview")
	await _ui(label + "_trial_back")
	for rear in [2, 0, 1]:
		_pick(sheet.rope_style, rear)
		check(panel.rope_back.is_visible_in_tree() and panel.rope_back.current.resource_path.ends_with(Rear[rear] + ".png"),
				"switch style without losing pinned rear " + Rear[rear])
	await _click(sheet.close_button)
	check(not paused and not sheet.trying and panel.get_parent() == console and panel.rope_back.is_visible_in_tree(),
			"close keeps rear on HUD")
	await _ui(label + "_hud_back")
	await _click(flip)
	check(panel.figure.is_visible_in_tree() and not panel.rope_back.visible, "tap front on HUD")
	await _ui(label + "_hud_front")
	await _open_trial(true)
	check(panel.get_parent() == sheet.rope_home and panel.upper_rope.taped and panel.upper_rope.chest and
			panel.upper_rope.crotch and panel.upper_rope.grade == 4, "reopen restores toggles")
	_pick(sheet.rope_front, 0)
	check(panel.upper_rope == null and not sheet.rope_home.visible and panel.get_parent() == console, "off returns HUD")
	for button in [sheet.rope_chest, sheet.rope_crotch, sheet.rope_tape]:
		button.button_pressed = false
	await _click(sheet.close_button)

func _capture_view(cache: Dictionary, key: String) -> void:
	if not graphics: return
	var frame := await _render(panel.get_global_rect())
	if cache.has(key):
		check(cache[key].get_data() == frame.get_data(), "independent layers " + key)
	else:
		cache[key] = frame
		_save(frame, key)

func _combination(front: int, rear: int, grade: int, bits: int) -> void:
	var chest := bits & 1 != 0
	var crotch := bits & 2 != 0
	var tape := bits & 4 != 0
	sheet.rope_chest.button_pressed = chest
	sheet.rope_crotch.button_pressed = crotch
	sheet.rope_tape.button_pressed = tape
	var key := "front_%d_%d_%d_%d" % [front, int(rear == 1), grade, bits & 3]
	var art := panel.arms.current as AtlasTexture
	check(panel.figure.is_visible_in_tree() and panel.figure.texture == Portrait.BaseArt and
			panel.leg_material.get_shader_parameter(&"rope_upper") and not panel.chest.current and
			not panel.chest.surface.mesh, "front " + key)
	check(art and art.atlas.resource_path.ends_with("portrait_rope_front.png") and panel.upper_rope.chest == chest and
			panel.upper_rope.front == front and panel.upper_rope.back == rear and panel.upper_rope.grade == grade,
			"front plate " + key)
	check(not panel.rings.current and not panel.rings.surface.visible, "no accessory overlay " + key)
	var waist := panel.belt.current as AtlasTexture
	check((waist and waist.atlas.resource_path.ends_with("portrait_rope_crotch.png")) if crotch else waist == null, "waist " + key)
	await _capture_view(fronts, key)
	flip.pressed.emit()
	key = "back_%s_%d_%d" % [Rear[rear], grade, int(tape)]
	var mat := panel.rope_back.surface.material as ShaderMaterial
	check(not panel.figure.visible and panel.rope_back.is_visible_in_tree() and panel.rope_back.current.resource_path.ends_with(
			"portrait_rope_back_" + Rear[rear] + ".png"), "rear pose " + key)
	check(mat.get_shader_parameter(&"taped") == tape and mat.get_shader_parameter(&"rope_grade") == grade and
			mat.get_shader_parameter(&"patches").resource_path.ends_with(Rear[rear] + "_atlas.png"), "rear dye " + key)
	check(is_equal_approx(panel.rope_back.get_rect().end.y, panel.size.y), "aligned rear " + key)
	await _capture_view(backs, key)
	flip.pressed.emit()

func _matrix() -> void:
	await _open_trial(false)
	_pick(sheet.rope_front, 1)
	await process_frame
	await process_frame
	# Pause only the portrait animation. The real UI continues processing each change.
	panel.set_process(false)
	panel.idle_time = 0.0
	panel._process(0.0)
	var saved: Dictionary = State.capture(current_scene).actor.wear
	for front in 2:
		_pick(sheet.rope_front, front + 1)
		for rear in 3:
			_pick(sheet.rope_style, rear)
			for grade in [2, 3, 4]:
				_pick(sheet.rope_grade, grade - 2)
				for bits in 8:
					await _combination(front, rear, grade, bits)
	check(State.capture(current_scene).actor.wear == saved, "preview does not equip or serialize bindings")
	print("UPPER ROPE 144 combinations, rendered unique views ", fronts.size(), " / ", backs.size())

func _matching_dye(a: Image, b: Image, c: Image) -> int:
	var count := 0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var red := b.get_pixel(x, y)
			if red.r8 - maxi(red.b8, red.g8) < 41: continue
			var tan := a.get_pixel(x, y)
			var blue := c.get_pixel(x, y)
			if tan.r > tan.g and tan.g8 - tan.b8 > 10 and blue.b8 - blue.r8 > 18 and blue.g > blue.r:
				count += 1
	return count

func _changes(a: Image, b: Image, region: Rect2i) -> int:
	var count := 0
	for x in range(region.position.x, region.end.x):
		for y in range(region.position.y, region.end.y):
			var first := a.get_pixel(x, y)
			var second := b.get_pixel(x, y)
			if maxi(absi(first.r8 - second.r8), maxi(absi(first.g8 - second.g8), absi(first.b8 - second.b8))) > 9:
				count += 1
	return count

func _check_registration() -> void:
	# Compare final mip-filtered pixels at the top cut as well as the unchanged face and legs.
	var surface := root.get_final_transform() * panel.figure.surface.get_global_transform_with_canvas()
	surface.origin -= (root.get_final_transform() * panel.get_global_rect()).position.floor()
	var reference: Image = fronts["front_0_0_3_0"]
	var top := Rect2i(surface * Rect2(12, 385, 638, 30))
	var face := Rect2i(surface * Rect2(156, 116, 348, 266))
	var legs := Rect2i(surface * Rect2(50, 1200, 540, 1100))
	var visible := 0
	for key in fronts:
		var frame: Image = fronts[key]
		check(frame.get_region(face).get_data() == reference.get_region(face).get_data() and
				frame.get_region(legs).get_data() == reference.get_region(legs).get_data(), "face and legs unchanged " + key)
		# Compare rows within a dye column. Different atlas columns shift the mip grid by two texels.
		var parts := String(key).split("_")
		var same_column: Image = fronts["front_%s_0_%s_0" % [parts[1], parts[3]]]
		visible = maxi(visible, _changes(same_column, frame, top))
	check(visible == 0, "no adjacent atlas bleed across shoulders " + str(visible))
	print("UPPER ROPE shoulder strip ", top, " peak changed pixels ", visible)
	for front in 2:
		for chest in 2:
			var a: Image = fronts["front_%d_0_3_%d" % [front, chest]]
			var b: Image = fronts["front_%d_1_3_%d" % [front, chest]]
			for x in [130, 435]:
				check(_changes(a, b, Rect2i(surface * Rect2(x, 790, 110, 126))) > 10,
						"straight arm edge %d/%d/%d" % [front, chest, x])

func _check_pixels() -> void:
	check(fronts.size() == 48 and backs.size() == 18, "all unique front and rear states captured")
	_check_registration()
	for front in 2:
		for pose in 2:
			for flags in 4:
				var pattern := "front_%d_%d_%%d_%d" % [front, pose, flags]
				check(_matching_dye(fronts[pattern % 2], fronts[pattern % 3], fronts[pattern % 4]) > 10, "front dyes " + pattern)
	for pose in Rear:
		for tape in 2:
			var pattern := "back_%s_%%d_%d" % [pose, tape]
			check(_matching_dye(backs[pattern % 2], backs[pattern % 3], backs[pattern % 4]) > 100, "back dyes " + pattern)
		var plain: Image = backs["back_%s_3_0" % pose]
		var tape: Image = backs["back_%s_3_1" % pose]
		var silver := 0
		for y in range(0, tape.get_height(), 2):
			for x in range(0, tape.get_width(), 2):
				var c := tape.get_pixel(x, y)
				if c.v < 0.35 or c.s > 0.24 or absf(plain.get_pixel(x, y).r - c.r) < 0.08: continue
				if c == backs["back_%s_2_1" % pose].get_pixel(x, y) and c == backs["back_%s_4_1" % pose].get_pixel(x, y):
					silver += 1
		check(silver > 30, "silver tape independent of dye " + pose + " " + str(silver))
	var unique := {}
	for frame in fronts.values() + backs.values():
		unique[hash(frame.get_data())] = true
	check(unique.size() == 66, "front, straight arms, chest, waist, back and tape all change pixels")
	if output != "": _contact_sheet()

func _contact_sheet() -> void:
	# Six real rendered pairs. Keep the full height and trim the front's empty side rails.
	var size: Vector2i = fronts.values()[0].get_size()
	var trim := roundi(size.x * 0.19)
	var width := 2 * (size.x - trim) + 18
	var page := Image.create_empty(3 * width + 14, 2 * size.y + 42, false, fronts.values()[0].get_format())
	page.fill(Color("#222038"))
	for front in 2:
		for rear in 3:
			var grade := 2 + rear
			var offset := Vector2i(14 + rear * width, 14 + front * (size.y + 14))
			var a: Image = fronts["front_%d_%d_%d_%d" % [front, int(rear == 1), grade, 3 * front]]
			var b: Image = backs["back_%s_%d_%d" % [Rear[rear], grade, front]]
			page.blit_rect(a, Rect2i(trim, 0, size.x - 2 * trim, size.y), offset)
			page.blit_rect(b, Rect2i(Vector2i.ZERO, size), offset + Vector2i(size.x - 2 * trim + 4, 0))
	page.resize(roundi(page.get_width() * 0.72), roundi(page.get_height() * 0.72), Image.INTERPOLATE_LANCZOS)
	_save(page, "pairs")

func _check_mark() -> void:
	var frames := []
	for waist in [false, true]:
		sheet.rope_crotch.button_pressed = waist
		var pair := []
		for active in [false, true]:
			current_scene.player.pleasure.mark_left = 50.0 if active else 0.0
			panel.refresh_expression(body)
			check(panel.mark.is_visible_in_tree() == active, "mark follows live state")
			if graphics:
				var pose := panel.figure.surface.get_global_transform_with_canvas()
				pair.append(await _render(pose * Rect2(221, 952, 230, 158)))
		frames.append(pair)
	current_scene.player.pleasure.mark_left = 0.0
	panel.refresh_expression(body)
	if not graphics: return
	var shown := 0
	var hidden := 0
	for x in frames[0][0].get_width():
		for y in frames[0][0].get_height():
			if frames[0][0].get_pixel(x,y) == frames[0][1].get_pixel(x,y): continue
			if frames[1][0].get_pixel(x,y) == frames[1][1].get_pixel(x,y):
				hidden += 1
			else:
				shown += 1
	check(hidden > 5 and shown > 20, "waist rope partially covers mark %d/%d" % [hidden, shown])

func _ring_layer(shown: bool, label: String, bound := true) -> void:
	if shown:
		var motor := body.motor
		var plate := &"rings" if motor else &"tension_rings"
		check(body.nipple_rings and panel.ring_motor == motor and panel.rings.surface.is_visible_in_tree() and
				panel.rings.current == Portrait.ChestLayers.get_frame_texture(plate, Portrait.RingFrame.SINGLE) and
				panel.ring_material.get_shader_parameter(&"rope_rings") == bound and
				is_equal_approx(panel.ring_material.get_shader_parameter(&"ring_light"), motor.light if motor else -1.0), label)
	else:
		check(not panel.rings.current and not panel.rings.surface.visible and not panel.ring_motor and
				panel.ring_material.get_shader_parameter(&"ring_light") == -1.0 and
				not panel.ring_material.get_shader_parameter(&"rope_rings"), label)

# Render both original, unmasked SINGLE halves at their rope attachment points.
# Moving the meshes instead of their UVs keeps the reference independent of the rope shader branch.
func _original_plate() -> Image:
	var original := panel.rings.surface
	var material := panel.ring_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"rope_rings", false)
	material.set_shader_parameter(&"ring_light", body.motor.light if body.motor else -1.0)
	var name := &"rings" if body.motor else &"tension_rings"
	var source := Portrait.ChestLayers.get_frame_texture(name, Portrait.RingFrame.SINGLE) as AtlasTexture
	var halves: Array[MeshInstance2D] = []
	for side in 2:
		var part := source.duplicate() as AtlasTexture
		var width := source.region.size.x * 0.5
		part.region.size.x = width
		part.region.position.x += side * width
		part.margin.position += Vector2(side * width, 0) + (Vector2(9, -18) if side == 0 else Vector2(-2, -17))
		var half := MeshInstance2D.new()
		half.mesh = Portrait.StandingLayer._build(part)
		half.texture = part.atlas
		half.texture_filter = original.texture_filter
		half.transform = original.transform
		half.material = material
		panel.rings.add_child(half)
		halves.append(half)
	original.hide()
	var reference := await _render(panel.get_global_rect())
	for half in halves: half.free()
	original.show()
	return reference

func _ring_pixels(before: Image, after: Image, label: String, light_only := false) -> void:
	var surface := root.get_final_transform() * panel.figure.surface.get_global_transform_with_canvas()
	surface.origin -= (root.get_final_transform() * panel.get_global_rect()).position.floor()
	for anchor in [Vector2(204, 787), Vector2(499, 774)]:
		# Passive hoops hang below the anchor, the motor is centered on it.
		var center: Vector2 = anchor if body.motor else anchor + Vector2(0, 10)
		var bounds := Rect2(surface * Rect2(center, Vector2.ZERO).grow(26))
		var region := Rect2i(bounds.position.floor(), bounds.end.ceil() - bounds.position.floor())
		var count := _changes(before, after, region)
		check(count >= 4, label + " changed near attachment " + str(anchor))
		if not light_only:
			var above := Rect2i(surface * Rect2(anchor - Vector2(30, 66), Vector2(60, 36)))
			check(_changes(before, after, above) > 6, label + " torn fabric above " + str(anchor))
	var reference := await _original_plate()
	var mismatch := _changes(reference, after, Rect2i(Vector2i.ZERO, after.get_size()))
	check(mismatch == 0, label + " matches full SINGLE artwork including hardware, mismatches " + str(mismatch))

func _lit_motor() -> void:
	body.nipple_rings = true
	var motor := body.motor
	motor.rng.seed = 42
	motor.switch_mode(Binding.Motor.Mode.HIGH)
	motor.offset = 0.0
	for i in 100:
		motor.advance(0.05, func(_band): pass, func(): pass)
		if motor.light > 0: break
	panel._process(0.0)
	check(motor.light > 0, "lit motor fixture")

func _small_rings() -> void:
	panel.set_process(false)
	sheet.set_physics_process(false)
	panel.idle_time = 0.0
	panel._process(0.0)
	var bare := await _render(panel.get_global_rect())
	body.equip_binding(&"nipples", Binding.Kind.TENSION_RING)
	for active in [false, true]:
		var label := "small_" + ("motor" if active else "passive")
		if active: _lit_motor()
		_ring_layer(true, label)
		var shown := await _render(panel.get_global_rect())
		await _ring_pixels(bare, shown, label)
		_save(shown, label)
	body.nipple_rings = false
	sheet.set_physics_process(true)
	panel.set_process(true)

func _suit_arcs(anchors: Array[Vector2], label: String) -> void:
	# The suit moves the live portrait behind the fitting sheet.
	var sheet_color: Color = sheet.backdrop.modulate
	sheet.backdrop.modulate.a = 0.0
	await process_frame
	var lit := await _render(panel.get_global_rect())
	var motor := body.motor
	var saved := motor.snapshot()
	motor.respond_to_remote(true)
	panel._process(0.0)
	var dark := await _render(panel.get_global_rect())
	sheet.backdrop.modulate = sheet_color
	motor.restore(saved)
	panel._process(0.0)
	var surface := root.get_final_transform() * panel.figure.surface.get_global_transform_with_canvas()
	surface.origin -= (root.get_final_transform() * panel.get_global_rect()).position.floor()
	for anchor in anchors:
		var width := 0.5 if anchor.x == 660 else 1.0
		for side in [-1, 1]:
			var start := anchor + Vector2((side * 55 - 28) * width, -10)
			var strip := Rect2i(surface * Rect2(start, Vector2(56 * width, 20)))
			check(_changes(lit, dark, strip) > 1, label + " suit arc at " + str(strip))

func _worn_rings(face: int) -> void:
	var straight := face == Binding.Upper.Front.BOX
	var back := Binding.Upper.Back.STRAIGHT if straight else Binding.Upper.Back.JAPANESE
	check(body.equip_upper_rope(face, back, 2 if straight else 3), "rings: real upper rope")
	_ring_layer(false, "rings: bare upper rope")
	var bare: Image
	var covered: Image
	if graphics:
		await process_frame
		bare = await _render(panel.get_global_rect())
	body.equip_binding(&"nipples", Binding.Kind.ROPE)
	if graphics: covered = await _render(panel.get_global_rect())
	body.take_off(&"nipples")
	body.equip_binding(&"nipples", Binding.Kind.TENSION_RING)
	for active in [false, true]:
		var label := "worn_%d_%s" % [face, "motor" if active else "passive"]
		if active:
			body.nipple_rings = true
			body.motor.rng.seed = 42
			body.motor.switch_mode(Binding.Motor.Mode.LOW)
			panel._process(0.0)
			check(not body.motor.running and not body.motor.switched_off and body.motor.charge > 0.0 and
					body.motor.light == 0.0, label + " waiting with battery")
			_ring_layer(true, label + " waiting keeps metal")
			if graphics:
				var waiting := await _render(panel.get_global_rect())
				await _ring_pixels(bare, waiting, label + " waiting")
				_save(waiting, label + "_waiting")
				if not straight:
					sheet._select(&"nipples")
					await _ui("japanese_waiting_sheet")
			_lit_motor()
		var item := body.binding_at(&"nipples")
		var motor := body.motor
		var saved := motor.snapshot() if motor else {}
		check(item.kind == (Binding.Kind.VIBRATION_RING if active else Binding.Kind.TENSION_RING), label + " equipped")
		_ring_layer(true, label + " visible")
		var shown: Image
		if graphics:
			shown = await _render(panel.get_global_rect())
			await _ring_pixels(bare, shown, label)
			_save(shown, label)
			if not active and not straight:
				sheet._select(&"nipples")
				await _ui("japanese_passive_sheet")
		if motor:
			motor.respond_to_remote(true)
			panel._process(0.0)
			check(motor.light == 0.0, "rings: shutdown fixture")
			_ring_layer(true, label + " shutdown keeps metal")
			if graphics:
				var dark := await _render(panel.get_global_rect())
				_save(dark, label + "_off")
				await _ring_pixels(shown, dark, label + " light changes", true)
		body.equip_binding(&"nipples", Binding.Kind.ROPE)
		var wrap := body.binding_at(&"nipples_outer")
		check(wrap and wrap.is_chest_rope and panel.upper_rope.chest, label + " covered")
		if motor:
			motor.restore(saved)
			panel._process(0.0)
		_ring_layer(false, label + " no metal or light through chest")
		check(panel.covered_waves.visible == active, label + " covered pulse only for running motor")
		if graphics:
			var frame := await _render(panel.get_global_rect())
			if active:
				var surface := root.get_final_transform() * panel.figure.surface.get_global_transform_with_canvas()
				surface.origin -= (root.get_final_transform() * panel.get_global_rect()).position.floor()
				for anchor: Vector2 in [Vector2(204,787),Vector2(499,774)]:
					var region := Rect2i(surface * Rect2(anchor, Vector2.ZERO).grow(86))
					check(_changes(frame, covered, region) > 4, label + " pulse at " + str(anchor))
				motor.respond_to_remote(true)
				panel._process(0.0)
				check(not panel.covered_waves.visible, label + " shutdown clears covered pulse")
				var without_wave := await _render(panel.get_global_rect())
				motor.restore(saved)
				panel._process(0.0)
				check(without_wave.get_data() == covered.get_data(), label + " only the pulse shows through")
			else:
				check(frame.get_data() == covered.get_data(), label + " covered pixels unchanged")
			_save(frame, label + "_covered")
		check(body.take_off(&"nipples_outer") and body.binding_at(&"nipples") == item, label + " uncover same item")
		_ring_layer(true, label + " current light after uncover")
		check(not panel.covered_waves.visible and not panel.covered_ring, label + " uncover clears wave")
		flip.pressed.emit()
		check(panel.rope_back.is_visible_in_tree() and not panel.rings.surface.is_visible_in_tree(), label + " hidden from rear")
		flip.pressed.emit()
		_ring_layer(true, label + " flip restores front")
		if straight:
			body.equip_binding(&"suit")
			check(panel.figure.texture == Portrait.SuitArt, label + " suit over straight set")
			_ring_layer(false, label + " suit hides metal and light")
			if graphics and motor:
				await _suit_arcs([Vector2(209,720), Vector2(523,720)], label + " type I")
			body.open_zipper(&"suit")
			_ring_layer(true, label + " suit removal restores front")
			body.equip_binding(&"suit", Binding.Kind.LATEX_SUIT_II)
			check(panel.figure.texture == Portrait.SuitIIArt and panel.covered_waves.visible == active,
					label + " type II covered motor")
			check(panel.covered_waves.transform.is_equal_approx(panel.figure.surface.transform), label + " type II canvas")
			if graphics and motor:
				await _suit_arcs([Vector2(376,654), Vector2(660,642)], label + " type II")
			check(body.pierce_suit(&"wrist") and body.sealed_suit, label + " type II puncture keeps suit on")
			body.apply_tool(&"wrist", Binding.Method.CUT, 1.0)
			check(not body.sealed_suit and not panel.covered_waves.visible and
					panel.covered_waves.transform.is_equal_approx(panel.figure.surface.transform), label + " type II removal")
			_ring_layer(true, label + " type II removal restores front")
		if motor: check(motor.snapshot() == saved, label + " changing coverage preserves motor")
	body.nipple_rings = false
	_ring_layer(false, "rings: remove accessory while bound")
	body.remove_upper_rope()

func _ring_matrix(label: String) -> void:
	var motor := body.motor
	var saved := motor.snapshot() if motor else {}
	var wear: Dictionary = State.capture(current_scene).actor.wear
	var covered := 0
	var exposed := 0
	for face in 2:
		_pick(sheet.rope_front, face + 1)
		for rear in 2:
			_pick(sheet.rope_style, rear)
			for grade in [2, 3, 4]:
				_pick(sheet.rope_grade, grade - 2)
				for bits in 4:
					sheet.rope_chest.button_pressed = bits & 1 != 0
					sheet.rope_crotch.button_pressed = bits & 2 != 0
					var key := "front_%d_%d_%d_%d" % [face, rear, grade, bits]
					panel._process(0.0)
					var chest := bits & 1 != 0
					check(body.motor == motor, "preview keeps worn motor " + key)
					_ring_layer(not chest, label + " accessory and light " + key)
					check(panel.covered_waves.visible == (chest and motor != null), label + " preview pulse " + key)
					# Compare the hardware and cloth separately from the active wave overlay.
					if chest and graphics: panel.covered_waves.hide()
					if not graphics: continue
					var frame := await _render(panel.get_global_rect())
					if chest:
						check(frame.get_data() == fronts[key].get_data(), label + " covered pixels unchanged " + key)
						covered += 1
					else:
						await _ring_pixels(fronts[key], frame, label + " " + key)
						exposed += 1
					_save(frame, label + "_" + key)
	if graphics:
		check(covered == 24 and exposed == 24, "all 48 accessory fronts compared")
		print("UPPER ROPE ", label, " pixel comparisons ", exposed, " exposed, ", covered, " covered")
	_pick(sheet.rope_front, 0)
	panel._process(0.0)
	check(body.motor == motor and (not motor or motor.snapshot() == saved) and State.capture(current_scene).actor.wear == wear,
			"preview preserves equipment, motor and charge")
	_ring_layer(true, label + " original unbound overlay", false)

func _check_accessory() -> void:
	# The sheet normally advances the motor even while paused. Hold its clock for snapshot equality.
	sheet.set_physics_process(false)
	body.equip_binding(&"nipples", Binding.Kind.TENSION_RING)
	await _ring_matrix("passive")
	_lit_motor()
	await _ring_matrix("equipped")
	body.nipple_rings = false
	var family := body.primary_family
	body.primary_family = Binding.Family.ROPE
	for face in Binding.Upper.Front.values():
		await _worn_rings(face)
	body.primary_family = family
	body.nipple_rings = true
	sheet.set_physics_process(true)
	await _click(sheet.close_button)
	await _ui("restored_accessory")
	await _open_trial(false)
	_pick(sheet.rope_front, 2)
	sheet.rope_chest.button_pressed = false
	_ring_layer(true, "rings: reopen preview")
	body.nipple_rings = false
	_ring_layer(false, "rings: removing in preview leaves no overlay")

func _check_masks() -> void:
	# Isolate the plates from the live HUD's item notices and the fitting window.
	var layer := CanvasLayer.new()
	layer.layer = 100
	root.add_child(layer)
	var view := Portrait.new()
	layer.add_child(view)
	view.set_process(false)
	view.size = Vector2(280, 720)
	var family := body.primary_family
	body.primary_family = Binding.Family.ROPE
	var garter := view.garter.surface.material as ShaderMaterial
	var belt := view.belt.surface.material as ShaderMaterial
	check(garter.shader != belt.shader and garter.shader != view.cloth_material.shader and
			belt.shader != view.cloth_material.shader, "separate leg and waist masks")
	for bound in [false, true]:
		if bound: check(body.equip_upper_rope(0, 2), "strap with upper ropes")
		check(body.wear_garter(), "wear thigh strap")
		view.show_equipment(body)
		check(view.garter.surface.is_visible_in_tree() and
				garter.get_shader_parameter(&"garter_pose") == (1 if bound else 2), "leg strap follows arm pose")
		if graphics:
			var after := await _render(view.get_global_rect())
			view.garter.hide()
			var before := await _render(view.get_global_rect())
			view.garter.show()
			var surface := root.get_final_transform() * view.figure.surface.get_global_transform_with_canvas()
			surface.origin -= (root.get_final_transform() * view.get_global_rect()).position.floor()
			var changed := _changes(before, after, Rect2i(surface * Rect2(60, 1150, 290, 130)))
			var total := _changes(before, after, Rect2i(Vector2i.ZERO, after.get_size()))
			check(changed > 8 and changed == total, "leg strap changes only the thigh %s: %d/%d" % [bound, changed, total])
		body.take_off(&"thigh_root")
	body.remove_upper_rope()
	body.equip_binding(&"ankle")
	body.equip_binding(&"vagina_outer")
	for bound in [false, true, false]:
		if bound: check(body.equip_upper_rope(0, 2), "waist with upper ropes")
		elif body.upper_rope: body.remove_upper_rope()
		view.show_equipment(body)
		check(view.belt.current and belt.get_shader_parameter(&"waist_y_only") == (not bound),
				"standalone waist crop follows upper ropes")
		if not graphics: continue
		# Toggle only this plate, preserving the pose, worn items and current upper wrap.
		var pose := view.figure.surface.get_global_transform_with_canvas()
		var area := pose * Rect2(70, 780, 530, 420)
		var shown := await _render(area)
		view.belt.hide()
		var hidden := await _render(area)
		view.belt.show()
		var height := shown.get_height()
		var width := shown.get_width()
		# The Y branches legitimately rise along both flanks even without a wrap.
		var top := _changes(shown, hidden, Rect2i(width / 4, 0, width / 2, height / 3))
		var bottom := _changes(shown, hidden, Rect2i(0, height / 2, width, height / 2))
		check(bottom > 8 and (top > 8 if bound else top == 0),
				"waist strands and upper anchor %s: %d/%d" % [bound, top, bottom])
	body.take_off(&"vagina_outer")
	body.take_off(&"ankle")
	body.primary_family = family
	layer.free()

func _check_framing() -> void:
	# Match the narrow HUD in the report, then switch the same mesh to a wide trial.
	var view := Portrait.new()
	root.add_child(view)
	view.set_process(false)
	for rear in 3:
		view.upper_rope = Portrait.UpperRope.new(0, rear, 2, false, false, false)
		view.show_facing(body, &"", Portrait.Facing.BACK)
		for extent in [Vector2(212, 690), Vector2(154, 510), Vector2(320, 400)]:
			view.size = extent
			var layer := view.rope_back
			var transform := layer.get_transform() * layer.surface.get_transform()
			var top: Vector2 = transform * Vector2(535, [16, 6, -32][rear])
			var tag: String = Rear[rear] + str(extent)
			check(top.y > 4.0 and top.y < extent.y * 0.15, "headroom " + tag)
			check(is_equal_approx(transform.x.length(), transform.y.length()), "no stretch " + tag)
			for point in [[Vector2(407,812),Vector2(742,812)], [Vector2(464,1340),Vector2(632,1340)], [Vector2(462,700),Vector2(615,700)]][rear]:
				check(Rect2(Vector2.ZERO, extent).grow(-6).has_point(transform * point), "hand in frame " + tag)
	view.free()

func _check_motion() -> void:
	body.nipple_rings = true
	panel._process(0.08)
	var idle: Vector2 = panel.cloth_material.get_shader_parameter(&"idle_pose")
	panel._process(0.4)
	check(panel.leg_material.get_shader_parameter(&"idle_pose") != idle and
			panel.leg_material.get_shader_parameter(&"idle_pose") == panel.cloth_material.get_shader_parameter(&"idle_pose"),
			"front rope and base share motion")
	_ring_layer(true, "rings: visible during idle motion")
	for uniform in [&"idle_pose", &"chest_offset", &"torso_turn"]:
		check(panel.ring_material.get_shader_parameter(uniform) == panel.cloth_material.get_shader_parameter(uniform),
				"rings: follow the torso " + uniform)
	body.nipple_rings = false
	flip.pressed.emit()
	for rear in 3:
		_pick(sheet.rope_style, rear)
		var mat := panel.rope_back.surface.material as ShaderMaterial
		var pose = mat.get_shader_parameter(&"suit_pose")
		var point: Vector4 = Portrait.UpperRope.BACKS[rear].eyes
		var event := InputEventMouseMotion.new()
		event.position = panel.rope_back.surface.get_global_transform_with_canvas() * Vector2(point.x, point.y)
		event.relative = Vector2.LEFT
		panel._clear_pointer()
		root.push_input(event, true)
		var before := panel.idle_time
		panel._process(0.4)
		check(is_equal_approx(panel.idle_time, fmod(before + 0.4, Portrait.TorsoTurn.max_domain)) and
				is_equal_approx(panel.suit_frame, fmod(panel.idle_time * 30.0, Portrait.suit_idle.size() - 1)), "rear shares idle phase " + Rear[rear])
		check(panel.rope_back.visible and mat.get_shader_parameter(&"suit_pose") != pose and
				mat.get_shader_parameter(&"look").x < -0.1, "rear idle and gaze " + Rear[rear])
	flip.pressed.emit()
	panel.set_process(true)

func _check_layers() -> void:
	_pick(sheet.rope_front, 0)
	body.primary_family = Binding.Family.LEATHER
	for slot in [&"mid_upper_arm", &"wrist", &"nipples", &"vagina_outer", &"mouth", &"ankle"]:
		body.equip_binding(slot)
	var old := [panel.arms.current, panel.chest.current, panel.belt.current]
	check(null not in old and panel.gag.visible, "old equipment fixture")
	var wear: Dictionary = State.capture(current_scene).actor.wear
	_pick(sheet.rope_front, 1)
	check(panel.arms.current != old[0] and not panel.chest.current and panel.belt.current != old[2] and
			panel.gag.visible and panel.leg_material.get_shader_parameter(&"worn_slots") != 0, "only superseded layers replaced")
	sheet.rope_chest.button_pressed = false
	sheet.rope_crotch.button_pressed = false
	check(panel.belt.current and not panel.chest.current, "independent waist belt")
	sheet.rope_chest.button_pressed = true
	sheet.rope_crotch.button_pressed = true
	body.nipple_rings = true
	check(body.nipple_rings and not panel.rings.surface.visible and not panel.rings.current and
			panel.belt.get_index() > panel.mark.get_index(), "waist rope covers mark with accessory hidden")
	body.nipple_rings = false
	_pick(sheet.rope_front, 0)
	check([panel.arms.current, panel.chest.current, panel.belt.current] == old and
			panel.belt.get_index() > panel.egg_layers[0].get_index() and not panel.leg_material.get_shader_parameter(&"rope_upper"),
			"restore leather layers and original depth")
	check(State.capture(current_scene).actor.wear == wear, "restore worn state")
	_pick(sheet.rope_front, 2)
	flip.pressed.emit()
	body.equip_binding(&"suit")
	check(panel.upper_rope == null and not panel.rope_back.visible and panel.figure.texture == Portrait.SuitArt and
			not panel.arms.visible and not sheet.rope_home.visible, "suit wins over active rear")
	flip.pressed.emit()
	check(panel.suit_back.visible, "suit flip still works")
	body.open_zipper(&"suit")
	check(panel.upper_rope and panel.figure.visible and not panel.suit_back.visible, "remove suit restores preview")
	body.equip_binding(&"suit")
	check(not sheet.rope_front.disabled and sheet.rope_front.is_item_disabled(1) and sheet.rope_front.is_item_disabled(2)
			and sheet.rope_grade.disabled and sheet.rope_style.disabled, "suit only allows turning preview off")
	_pick(sheet.rope_front, 0)
	check(sheet.rope_front.disabled and not sheet.rope_preview, "suit blocks restart")
	body.open_zipper(&"suit")
	check(not sheet.rope_front.disabled and not panel.upper_rope, "suit removal enables start without obsolete preview")

func _check_facing() -> void:
	sheet._select(&"wrist")
	body.equip_binding(&"armbinder", Binding.Kind.ARMBINDER)
	check(panel.figure.visible, "sleeve starts on front at wrist")
	flip.pressed.emit()
	check(panel.armbinder_motion.visible, "pin sleeve rear")
	_pick(sheet.rope_front, 1)
	check(panel.figure.visible and not panel.armbinder_motion.visible and panel.get_parent() == sheet.rope_home,
			"preview replaces pinned sleeve")
	_pick(sheet.rope_front, 0)
	check(panel.armbinder_motion.visible and not panel.rope_back.visible, "restore pinned sleeve rear at wrist")
	flip.pressed.emit()
	sheet._select(&"armbinder")
	_pick(sheet.rope_front, 2)
	flip.pressed.emit()
	_pick(sheet.rope_front, 0)
	check(panel.figure.visible and not panel.armbinder_motion.visible, "restore pinned front even on sleeve selection")
	_pick(sheet.rope_front, 1)
	body.take_off(&"armbinder")
	_pick(sheet.rope_front, 0)
	check(panel.figure.visible and not flip.visible and console.portrait_facing == Portrait.Facing.AUTO,
			"do not restore obsolete facing after equipment change")
	# A real straight-arm set worn inside a sleeve must not take preview priority.
	check(body.equip_upper_rope(Binding.Upper.Front.BOX, Binding.Upper.Back.STRAIGHT, 2, 1.0, true), "fit real straight set")
	body.equip_binding(&"armbinder", Binding.Kind.ARMBINDER)
	sheet._select(&"armbinder")
	check(Portrait.is_armbinder_view(body, &"armbinder") and panel.armbinder_motion.is_visible_in_tree(),
			"real sleeve selection still triggers auto rear")
	sheet._select(Binding.Upper.WRIST_SLOT)
	check(body.upper_rope and body.is_worn(&"armbinder") and panel.figure.visible, "sleeve and straight set coexist")
	check(panel.arms.current == panel.upper_rope.front_frame() and panel.armbinder_front.surface.is_visible_in_tree()
			and panel.armbinder_front.get_index() > panel.arms.get_index(), "sleeve harness over real front rope")
	flip.pressed.emit()
	check(panel.armbinder_motion.is_visible_in_tree() and not panel.rope_back.visible, "real sleeve remains outermost")
	_pick(sheet.rope_front, 1)
	check(not Portrait.is_armbinder_view(body, &"armbinder", panel.upper_rope), "preview takes priority over automatic sleeve rear")
	flip.pressed.emit()
	check(panel.rope_back.is_visible_in_tree() and not panel.armbinder_motion.visible, "explicit preview uses rope rear")
	_pick(sheet.rope_front, 0)
	check(panel.armbinder_motion.is_visible_in_tree() and not panel.rope_back.visible, "preview exit restores actual sleeve rear")
	flip.pressed.emit()
	var inner = panel.arms.current
	body.take_off(&"shoulder_left")
	check(body.is_worn(&"armbinder") and body.is_worn(&"rope_shoulder_left") and panel.figure.visible
			and panel.arms.current == inner and panel.armbinder_front.current == null, "removing straps reveals unchanged inner rope")
	body.take_off(&"armbinder")
	check(body.is_worn(&"shoulder_left") and panel.armbinder_front.current == null, "rope shoulders alone never show sleeve harness")

func run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		output = OS.get_cmdline_user_args()[0]
	var release := OS.has_feature("public_release")
	check(Mode.allows_tools() != release, "build flags")
	change_scene_to_file("res://pixel_top/factory_top.tscn" if release else State.Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	sheet = hud.get_node("BodyInspector")
	console = hud.console
	panel = console.portrait
	flip = console.portrait_flip
	body = current_scene.player.body
	if release:
		await _inspect()
		check(not sheet.trial and not sheet.rope_controls and not sheet.rope_front and not sheet.rope_home and
				not sheet.rope_preview and not panel.upper_rope and not panel.rope_back, "release has no trial or preview")
	else:
		for slot in body._worn.keys():
			body.unlock(slot)
			body.take_off(slot)
		if graphics:
			root.size = Vector2i(1024, 640)
			await process_frame
			await _exercise_ui("small")
			root.size = Vector2i(1440, 900)
			await process_frame
		await _exercise_ui("standard")
		await _matrix()
		if graphics: _check_pixels()
		await _check_mark()
		await _check_masks()
		await _check_accessory()
		_check_framing()
		_check_motion()
		_check_layers()
		_check_facing()
	sheet._close()
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("UPPER ROPE ", "release" if release else "whitebox", " ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
