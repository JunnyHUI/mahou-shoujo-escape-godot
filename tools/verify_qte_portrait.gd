extends "res://tools/verify_touch.gd"

# Run with a graphics driver and --fixed-fps 60 for frame-by-frame pixel checks.
# An optional user argument is an existing directory for diagnostic stills.
const Binding := State.Binding
const Arm := preload("res://factory/art/qte/arm_motion.res")
const Leg := preload("res://factory/art/qte/leg_motion.res")
const Shoulder := &"shoulder_left"

var trial
var portrait
var graphics := DisplayServer.get_name() != "headless"
var output := ""
var max_changed := 0

func _drawn() -> void:
	await process_frame
	if graphics: await RenderingServer.frame_post_draw

func _check_action(frame: Image, first: Image, label: String) -> void:
	# Sample above the speech bubble so its text cannot count as animation.
	var changed := 0
	var bright := 0
	for y in range(0, frame.get_height() * 3 / 4, 3):
		for x in range(0, frame.get_width(), 3):
			var c := frame.get_pixel(x, y)
			if c.r > 0.5: bright += 1
			if first and absf(c.r - first.get_pixel(x, y).r) > 0.08: changed += 1
	check(bright * 100 > frame.get_width() * frame.get_height(), label + ": no blank frame")
	max_changed = maxi(max_changed, changed)

func _check_crop(label: String) -> void:
	var still = portrait.still
	if not still or not still.figure.is_visible_in_tree():
		check(false, label + ": missing front portrait")
		return
	var surface: Transform2D = still.figure.surface.get_global_transform_with_canvas()
	var bounds: Rect2 = portrait.get_global_rect()
	check(portrait.clip_contents and not portrait.figure.visible and
			bounds.has_point(surface * Vector2(331, 12)) and bounds.has_point(surface * Vector2(331, 950)) and
			not bounds.has_point(surface * Vector2(331, 1400)), label + ": show head through waist only")

func _sample(label: String, clip: ArrayMesh, save := false, first: Image = null) -> Image:
	check(trial.live and portrait.is_visible_in_tree() and is_equal_approx(trial.instrument_panel.modulate.a, 1.0),
			label + ": no repeated fade")
	var actor = portrait.figure
	var still = portrait.still
	if clip:
		check(actor.is_visible_in_tree() and actor.mesh == clip and actor.texture == (portrait.ArmAtlas if clip == Arm else portrait.LegAtlas)
				and not (still and still.visible), label + ": limb clip alone")
		if actor.mesh:
			var bounds := Rect2(actor.position, actor.canvas_size * actor.scale)
			check(Rect2(Vector2.ZERO, portrait.size).grow(0.01).encloses(bounds) and
					is_equal_approx(bounds.get_center().x, portrait.size.x * 0.5) and bounds.size.x > portrait.size.x * 0.5,
					label + ": action centered and fitted")
	else:
		_check_crop(label)
		var body = current_scene.player.body
		check(still and still.gag.visible == body.is_worn(&"mouth") and still.blindfold.visible == body.is_worn(&"eyes") and
				(still.upper_rope != null) == (body.upper_rope != null), label + ": live face and ropes")
	if not graphics: return null
	var screen := root.get_texture().get_image()
	if save and output != "":
		check(screen.save_png(output.path_join(label + ".png")) == OK, "capture " + label)
	if not clip and still:
		# The original failing screenshot showed rectangles of the blue QTE field
		# in the opaque center of the head and torso. Exclude the speech bubble.
		var transform: Transform2D = root.get_final_transform() * still.figure.surface.get_global_transform_with_canvas()
		var caption := Rect2()
		if not trial.voice.feed.lines.is_empty():
			caption = root.get_final_transform() * trial.voice.feed.lines[0].get_global_rect().grow(3)
		var holes := 0
		for x in range(242, 422, 10):
			for y in range(242, 938, 10):
				var pt := Vector2i(transform * Vector2(x, y))
				if caption.has_point(pt): continue
				var c := screen.get_pixelv(pt)
				if (c.b - c.r > 0.07 and c.r < 0.37) or c.v < 0.03: holes += 1
		check(holes < 24, label + ": opaque head and torso, gaps " + str(holes))
	var frame := screen.get_region(Rect2i(root.get_final_transform() * portrait.get_global_rect()))
	if clip: _check_action(frame, first, label)
	return frame

func _check_side_portrait(before: Image, label: String) -> void:
	if not graphics: return
	var screen := root.get_texture().get_image()
	var main: Rect2 = trial.get_parent().console.portrait.get_global_rect()
	var area := Rect2i(root.get_final_transform() * main)
	# Compare the whole portrait, including its underlay. Facial animation moves a few pixels.
	var loss := 0.0
	var count := 0
	for y in range(area.position.y,area.end.y,4):
		for x in range(area.position.x,area.end.x,4):
			loss += before.get_pixel(x,y).get_luminance() - screen.get_pixel(x,y).get_luminance()
			count += 1
	check(count > 0 and absf(loss / count) < .025, label + ": field portrait brightness retained")
	var gauges: Rect2 = root.get_final_transform() * trial.readout.get_global_rect()
	for row in 3:
		var lit := 0
		var cell := Rect2i(gauges.position + Vector2(0,row * gauges.size.y / 3),Vector2(gauges.size.x,gauges.size.y / 3))
		for y in range(cell.position.y,cell.end.y):
			for x in range(cell.position.x,cell.position.x+int(cell.size.x*.24)):
				if screen.get_pixel(x,y).v > .7: lit += 1
		check(lit > 10,label + ": visible gauge icon " + str(row))

func _start(point: StringName, clip: ArrayMesh, label: String, method := Method.STRUGGLE) -> void:
	trial.inspector._select(point)
	trial.inspector._act(method)
	check(trial.live and trial.target_slot == point and trial.instrument_panel.modulate.a < 1.0, label + ": genuine entry fades in")
	for i in 150:
		await _drawn()
		if not clip: _check_crop(label + " entry " + str(i))
		if is_equal_approx(trial.instrument_panel.modulate.a, 1.0): break
	_sample(label, clip, true)

func _hold(clip: ArrayMesh, label: String) -> void:
	var board = trial._active_board()
	var side: int = trial.slip_board.trial.lead if trial.slip_board.trial else trial.round_state.active_side
	var point: Vector2 = board.get_global_transform_with_canvas() * (board.key_origin(side) + Vector2(0, 16))
	var before: float = current_scene.player.stamina
	var first := _sample(label, clip)
	var prev := 0.0
	max_changed = 0
	var frames := 0
	var start := Engine.get_physics_frames()
	finger(0, point, true)
	while Engine.get_physics_frames() - start < 24 and frames < 180:
		await _drawn()
		frames += 1
		_sample(label, clip, false, first)
		if not clip: continue
		check(portrait.frame >= prev, label + ": no motion reset")
		prev = portrait.frame
	finger(0, point, false)
	_sample(label, clip, true)
	check(current_scene.player.stamina < before, label + ": real input spends stamina")
	if clip:
		check(prev > 0.0 and is_equal_approx(portrait.figure.shader_material.get_shader_parameter(&"motion_frame"), prev),
				label + ": paid motion reached shader")
		if graphics: check(max_changed > 10, label + ": action pixels move")
	if graphics and clip: print(label, " frames ", frames, " changed samples ", max_changed)

func _switch(button: BaseButton, clip: ArrayMesh, label: String) -> void:
	check(button.is_visible_in_tree() and not button.disabled, label + ": reachable")
	tap(button)
	for i in 3:
		await _drawn()
		_sample(label, clip, i == 0)

func _close() -> void:
	trial._close()
	await _drawn()
	check(not portrait.is_visible_in_tree() and not portrait.playing and is_zero_approx(portrait.frame)
			and trial.inspector.visible, "close restores inspector and resets motion")

func _head_cases(p) -> void:
	var body = p.body
	for point in [&"above_knee", &"below_knee", &"ankle", &"mouth"]:
		body.equip_binding(point)
	check(body.binding_at(&"mouth").kind == Binding.Kind.BALL_GAG, "ordinary gag")
	await _start(&"mouth", null, "gag_without_upper")
	var still = portrait.still
	var initial: int = still.expression_tier
	p.pleasure.value = 60.0
	await _drawn()
	check(still.expression_tier > initial and still.eye_expression.surface.is_visible_in_tree() and
			still.gag.surface.is_visible_in_tree() and not still.mouth_expression.visible, "gag: only eyes change expression")
	await _close()
	check(body.equip_upper_rope(Binding.Upper.Front.BOX, Binding.Upper.Back.PRAYER, 2), "fit box and prayer")
	body.equip_binding(&"nipples")
	body.binding_at(&"mouth").set_fit(0.65)
	await _start(&"mouth", null, "gag_chest")
	check(still.upper_rope and still.upper_rope.chest and still.arms.current == still.upper_rope.front_frame() and
			still.leg_material.get_shader_parameter(&"rope_slots") == 44, "box and chest wrap over three leg ropes")
	# Fault injection: on the old shared shader, leg-strap clipping on this plate
	# cut out the torso except for one small rectangle at the right shoulder.
	var arms = still.arms.surface
	check(arms.material != still.garter.surface.material and arms.material != still.belt.surface.material,
			"front plate does not share either accessory mask")
	arms.set_instance_shader_parameter(&"garter_pose", 1)
	await _drawn()
	_sample("gag_clipping_probe", null, true)
	arms.set_instance_shader_parameter(&"garter_pose", null)
	await _hold(null, "gag_effort")
	await _switch(trial.mode_buttons[1], null, "gag_slip")
	check(trial.slip_board.trial and p.escape.slip_round == trial.slip_board.trial, "gag switches to slip")
	await _hold(null, "gag_slip_effort")
	await _close()
	body.take_off(body.chest_belt_slot())
	body.take_off(&"mouth")
	body.equip_binding(&"eyes")
	body.binding_at(&"eyes").set_fit(0.65)
	await _start(&"eyes", null, "blindfold", Method.SLIP)
	check(trial.slip_board.trial and still.blindfold.surface.is_visible_in_tree() and not still.eye_expression.visible and
			still.mouth_expression.surface.is_visible_in_tree() and still.upper_rope and not still.upper_rope.chest,
			"blindfold replaces eyes, mouth expression returns and chest wrap clears")
	await _hold(null, "blindfold_effort")
	await _close()
	for point in [&"eyes", &"above_knee", &"below_knee"]: body.take_off(point)
	p.pleasure.value = 0.0

func run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): output = OS.get_cmdline_user_args()[0]
	change_scene_to_file(ProjectSettings.get_setting("application/run/play_scene") if OS.has_feature("public_release") else State.Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	trial = current_scene.get_node("Overlay/Location/StruggleTrial")
	portrait = trial.portrait
	p.strength = 9
	p.dexterity = 8
	p.stamina = 80.0
	var body = p.body
	for point in body._worn.keys():
		body.unlock(point)
		body.take_off(point)
	body.primary_family = Binding.Family.ROPE
	await _head_cases(p)
	body.binding_at(Shoulder).set_fit(0.65)
	await _drawn()
	var before := root.get_texture().get_image() if graphics else null
	await _start(Shoulder, Arm, "shoulder")
	_check_side_portrait(before, "struggle")
	await _hold(Arm, "shoulder_effort")
	await _switch(trial.close_button, Arm, "summary")
	check(trial.round_state.phase == State.Round.Phase.FINISHED, "shoulder summary")
	await _switch(trial.again, Arm, "retry")
	check(trial.round_state == p.escape.balance and portrait.frame == 0.0, "new round starts at rest")
	await _switch(trial.mode_buttons[1], Arm, "slip")
	_check_side_portrait(before, "slip")
	check(trial.slip_board.trial and trial.slip_board.trial == p.escape.slip_round, "switch to slip")
	await _hold(Arm, "slip_effort")
	await _switch(trial.mode_buttons[0], Arm, "back")
	check(trial.round_state and trial.round_state == p.escape.balance, "back to struggle")
	await _close()
	body.binding_at(&"ankle").set_fit(0.65)
	await _start(&"ankle", Leg, "ankle")
	await _hold(Leg, "ankle_effort")
	await _switch(trial.mode_buttons[1], Leg, "ankle_slip")
	check(trial.slip_board.trial and trial.slip_board.trial == p.escape.slip_round, "ankle slip")
	await _hold(Leg, "ankle_slip_effort")
	await _close()
	body.equip_binding(&"vagina_outer")
	await _start(&"vagina_outer", Leg, "crotch")
	await _close()
	body.take_off(&"vagina_outer")
	for point in Binding.Upper.ALL_SLOTS: body.take_off(point)
	body.take_off(&"ankle")
	body.primary_family = Binding.Family.LEATHER
	body.equip_binding(&"mid_forearm")
	await _start(&"mid_forearm", Arm, "leather")
	await _hold(Arm, "leather_effort")
	await _close()
	body.take_off(&"mid_forearm")
	body.equip_binding(&"vagina_outer")
	await _start(&"vagina_outer", Leg, "leather_waist")
	await _close()
	body.take_off(&"vagina_outer")
	body.equip_binding(&"armbinder", Binding.Kind.REINFORCED_ARMBINDER)
	await _start(&"armbinder_upper_band", Arm, "reinforcement")
	await _close()
	body.take_off(&"armbinder")
	body.primary_family = Binding.Family.ROPE
	body.equip_binding(&"suit")
	for point in [&"sole", &"toes"]:
		body.equip_binding(point)
		check(body.is_worn(&"suit") and body.binding_at(point).kind == Binding.Kind.FINE_ROPE, "suit exposes " + point)
		body.binding_at(point).set_fit(0.65)
		await _start(point, Leg, "suit_" + point)
		await _switch(trial.mode_buttons[1], Leg, "suit_slip_" + point)
		check(trial.slip_board.trial and trial.slip_board.trial == p.escape.slip_round, "suit slip " + point)
		await _hold(Leg, "suit_slip_effort_" + point)
		await _close()
	portrait.present(body, &"suit")
	await _drawn()
	check(not portrait.figure.visible and portrait.still.visible and portrait.still.figure.texture == portrait.Portrait.SuitArt,
			"suit target retains its own artwork with foot ropes worn")
	unload_current_scene()
	await create_timer(0.4).timeout
	print("QTE PORTRAIT ", checks, " checks ", errors, " errors, graphics ", graphics)
	quit(int(errors > 0))
