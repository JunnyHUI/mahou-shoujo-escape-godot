extends "res://tools/verify_touch.gd"

const Actor = preload("res://player/player.gd")
const Kind = State.Binding.Kind
var cues := []

func check_noise(fall: bool, loud: bool, label: String, simultaneous := false) -> void:
	var p: Actor = current_scene.player
	var encounter = current_scene.get_node("PatrolEncounter")
	var before: float = encounter._inspection_left
	var children: int = encounter.get_child_count()
	cues.clear()
	p.pleasure.lock_left = 0.0
	p.pleasure.value = p.pleasure.MAXIMUM - 0.01 if simultaneous else 0.0
	if fall:
		p._lose_balance()
	else:
		p.pleasure.gain(p.pleasure.MAXIMUM)
	check((p.pleasure.lock_left > 0.0) == (not fall or simultaneous), label + " climax")
	check(cues == [Actor.NoiseCue.FALL if fall else Actor.NoiseCue.CLIMAX], label + " single cue")
	check(encounter.get_child_count() == children + 1, label + " wave count")
	var wave = encounter.get_child(-1)
	check(wave.material.get_shader_parameter("loud") == loud, label + " ring")
	check(is_equal_approx(before - encounter._inspection_left, 20.0 if loud else 0.0), label + " patrol")

func check_cabinet(p: Actor, encounter, unit) -> void:
	p.pleasure.after_left = 0.0
	p.pleasure.lock_left = 0.0
	for slot in p.body._worn.keys():
		p.body._remove_binding(slot)
	var drawer := preload("res://cabinet_track.gd").new()
	drawer.size = Vector2(16, 12)
	drawer.drawer = true
	current_scene.add_child(drawer)
	drawer.open_changed.connect(current_scene._container_changed.bind(drawer))
	var start: Vector2 = current_scene.get_node("Floor").local_world("旧工具间",122,359)
	drawer.global_position = start
	var opened_at := drawer.interaction_point() + Vector2.DOWN * drawer.travel() * 0.72
	var pace := p.base_move_speed()
	for sample in [[0.25, false], [1.0, false], [1.0, true]]:
		var slow: bool = sample[0] <= 0.5 or sample[1]
		p.marker.rotation = PI
		p.stamina = p.stamina_limit
		p.exhausted = false
		p.apply_fitted_posture(Actor.Posture.SUPINE if sample[1] else Actor.Posture.STANDING, drawer.interaction_point()+Vector2.DOWN*12)
		unit.mode = unit.Mode.PATROL
		unit.global_position = opened_at + Vector2.RIGHT * (Actor.Bells.SMALL_RADIUS+2)
		check(drawer.attach_grip(p, Actor.Inventory.Slot.FEET if sample[1] else Actor.Inventory.Slot.LEFT_HAND),"cabinet grip")
		cues.clear()
		p.begin_handle_drag(drawer.drag_destination, Vector2.DOWN * 3.0)
		for tick in 120:
			p._drag_displacement = Vector2.DOWN * (30.0 if sample[1] else pace * float(sample[0]) * (tick+1) / 60.0)
			p._update_motion(1.0/60.0)
			if drawer.opened: break
		check(drawer.opened and cues == [Actor.NoiseCue.CONTAINER_SMALL if slow else Actor.NoiseCue.CONTAINER],"one cabinet sound " + str(sample))
		check((unit.mode == unit.Mode.INVESTIGATE) != slow, "cabinet hearing " + str(sample))
		var wave = encounter.get_child(-1)
		check(wave.get_child_count() == 1 and wave.get_child(0).volume_db == (-17.0 if slow else -12.0),"cabinet volume")
		if slow: check(wave.material.get_shader_parameter("reach") <= Actor.Bells.SMALL_RADIUS,"small cabinet wave")
		drawer.release_grip()
		drawer.close_for_enemy(p)
		check(cues.size()==1,"no closing sound")
	cues.clear()
	drawer.passcode = "1234"
	drawer.has_lock = true
	check(drawer.unlock("1234") and cues == [Actor.NoiseCue.CONTAINER],"automatic cabinet stays medium")
	drawer.queue_free()

func run() -> void:
	const TouchBuild := preload("res://player/talent_build.gd")
	TouchBuild.storage_path = "user://hook_build_%d.cfg" % OS.get_process_id()
	TouchBuild.Progress.storage_path = "user://hook_progress_%d.cfg" % OS.get_process_id()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await process_frame
	tap(current_scene.get_node("Menu/Actions/Start"))
	await process_frame
	var talents = current_scene.get_child(-1)
	tap(talents.skill_panel.next_button)
	await process_frame
	tap(talents.save_button)
	await process_frame
	await process_frame
	tap(current_scene.get_node("TermsMenu").start)
	await scene_changed
	await process_frame
	var p: Actor = current_scene.player
	# The starting loadout can have no impact-triggered gear.
	p.body.primary_family = State.Binding.Family.LEATHER
	p.body.equip_binding(&"vagina_outer")
	check(p.body.fall_stimulus() > 0.01, "impact can cross the threshold")
	p.noise_made.connect(func(cue, _origin): cues.append(cue))
	for kind in [Kind.BALL_GAG, Kind.HARNESS_GAG]:
		for variant in [false, true]:
			p.body.equip_binding(&"mouth", kind, variant)
			var gag := p.body.binding_at(&"mouth")
			var label := str(kind, "/", variant)
			check(gag.kind == kind and gag.dildo_gag == variant, label + " equipped")
			check_noise(false, not variant, label)
			check_noise(true, true, label + " fall")
			if variant:
				check_noise(true, true, label + " fall at threshold", true)
	p.body.equip_binding(&"nipples",Kind.BELL_RING)
	check_noise(false,true,"ring overrides muffled voice")
	check_noise(true,true,"combined impact",true)
	var encounter = current_scene.get_node("PatrolEncounter")
	var u = encounter.units[-1]
	p.global_position = encounter._sound_zones.reach("旧工具间",false,Rect2())[0].get_center()
	u.mode = u.Mode.PATROL
	u.global_position = p.global_position + Vector2(Actor.Bells.SMALL_RADIUS+1.0,0)
	p.bells.ring(0)
	check(u.mode != u.Mode.INVESTIGATE,"outside small")
	var patrol: float = encounter._inspection_left
	p.noise_made.emit(Actor.NoiseCue.HOOK_BREAK,p.global_position)
	check(u.mode == u.Mode.INVESTIGATE and encounter._inspection_left == patrol,"hook: medium investigation without loud patrol penalty")
	u.mode = u.Mode.PATROL
	p.bells.ring(1)
	check(u.mode == u.Mode.INVESTIGATE,"inside medium")
	u.mode = u.Mode.PATROL
	u.global_position = p.global_position + Vector2(Actor.Bells.SMALL_RADIUS,0)
	p.bells.ring(0)
	check(u.mode == u.Mode.INVESTIGATE,"small boundary")
	p.body._remove_binding(&"nipples")
	check(p.body.take_off(&"mouth"), "remove gag")
	check_noise(false, true, "no gag")
	check_cabinet(p,encounter,u)
	current_scene.get_node("Overlay/Location/PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(preload("res://factory/terms_presets.gd").path()))
	print("NOISE ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
