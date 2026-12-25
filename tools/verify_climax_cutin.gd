extends SceneTree

# The tools directory is excluded from exports. Run this script externally
# with --main-pack to exercise the game's own scenes and imported animations.
var checks := 0
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("Climax cutin: " + label)

func _capture(label: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(args[0].path_join(label + ".png")) == OK, label)

func _play(stage, rope: bool, amount: float) -> void:
	var actor = stage.player
	var meter = actor.pleasure
	var cutin = stage.get_node("Overlay/Location/ClimaxCutin")
	var figure = cutin.figure
	var cue := &"climax_muffled" if actor.body.is_worn(&"mouth") else &"climax"
	check(not cutin.visible, "cutin hidden before threshold")
	meter.gain(amount)
	check(cutin.is_visible_in_tree() and actor.movement_locked, "threshold presents cutin during lock")
	check(figure.mesh == (cutin.RopeClip if rope else cutin.Clip), "motion follows run material")
	check(figure.texture == (cutin.RopeAtlas if rope else cutin.Atlas), "atlas matches motion")
	check(cutin.lettering.text.is_empty() and cutin.prompt.visible, "wait for voice before speaking")
	check(is_zero_approx(figure._frame), "motion starts at first frame")
	if rope:
		check(figure.last_frame == 150 and figure.fps == 30, "rope uses complete five-second motion")
		check(cutin.card.position.y >= 58.0, "rope clears the top bar")
	var duration: float = meter.lock_duration
	var tag := ("rope" if rope else "leather") + str(int(amount))
	for part in [0.24, 0.62, 0.94]:
		meter.advance(meter.lock_left - duration * (1.0 - part))
		check(cutin.visible and is_equal_approx(cutin.progress, part), "cutin follows remaining lock")
		if meter.voice_elapsed >= meter.VOICE_TIMEOUT:
			check(cutin.lettering.text in load("res://factory/action_barks.gd").choices_for(cue, 0), "speech follows mouth state")
		var cycles := 1 if rope else maxi(1, roundi(duration * figure.fps / figure.last_frame))
		var expected := fposmod(part * cycles, 1.0) * float(figure.last_frame)
		check(is_equal_approx(figure.shader_material.get_shader_parameter(&"motion_frame"), expected), "pose at " + str(part))
		if rope:
			var history = stage.get_node("Overlay/Location").event_log
			check(not cutin.lettering.get_global_rect().intersects(history.list.get_global_rect()), "rope line clears live event log")
			check(cutin.stage.encloses(cutin.lettering.get_rect()), "rope line stays on stage")
		if part != 0.94:
			await _capture(tag + "_" + str(roundi(part * 100)))
	meter.advance(meter.lock_left)
	check(not cutin.visible and not actor.movement_locked and meter.after_left > 0, "cutin and lock end together")
	meter.advance(meter.after_left)

func run() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/play_scene")) as PackedScene
	for rope in [true, false]:
		var stage := scene.instantiate()
		for candidate in 100:
			seed(candidate)
			if (randi() & 1) == int(rope):
				seed(candidate)
				break
		root.add_child(stage)
		current_scene = stage
		await process_frame
		paused = true
		var body = stage.player.body
		check(body.primary_family == (body.Binding.Family.ROPE if rope else body.Binding.Family.LEATHER), "real run material")
		await _play(stage, rope, 100.0)
		for site in body._worn.keys():
			body.unlock(site)
			body.take_off(site)
		await _play(stage, rope, 200.0)
		unload_current_scene()
		paused = false
		# Let the mixer release voice playback after the accelerated lock.
		await create_timer(0.3).timeout
	print("CLIMAX CUTIN ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
