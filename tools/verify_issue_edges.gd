extends SceneTree

const Slots := preload("res://factory/save_slots.gd")
const Progress := preload("res://player/escape_progress.gd")
const Patrol := preload("res://factory/patrol.gd")
const State := preload("res://factory/run_state.gd")
const Capsule := preload("res://items/shock_capsule.tres")
var checks := 0
var failures := 0

class LowScrew extends Node2D:
	func screw_contacts(_actor, part) -> bool:
		return part in [&"", &"ankle"]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Issue regression: " + label)

func check_actions(stage) -> void:
	var p = stage.player
	var hud = stage.get_node("Overlay/Location")
	var original = p.build.points
	p.build.points = Vector3i(4, 9, 0)
	p.home_rank = 1
	p.posture = p.Posture.SUPINE
	check(p.strength >= 5 and p.dexterity == 10, "ordinary room bonus")
	check(not p.direct_rise(p.Posture.STANDING) and not p.escape.foot_in_reach(&"ankle"), "bonus does not unlock traits")
	p.build.points = Vector3i(5, 10, 0)
	check(p.direct_rise(p.Posture.STANDING) and p.escape.foot_in_reach(&"ankle"), "allocated traits")
	p.home_rank = 0
	p.build.points = original
	p.posture = p.Posture.STANDING
	p.body.equip_binding(&"ankle")
	var method = p.escape.Binding.Method.STRUGGLE
	check(p.escape.can_start(&"ankle", method), "rested action available")
	p.stamina = 0
	p.stamina = p.stamina_limit * 0.5
	check(not p.can_request_posture(p.Posture.CROUCHING) and not p.escape.can_start(&"ankle", method), "exhausted half threshold")
	p.posture = p.Posture.SITTING
	check(p.can_request_posture(p.Posture.SUPINE), "free posture available")
	p.posture = p.Posture.STANDING
	p.stamina = p.stamina_limit
	check(p.can_request_posture(p.Posture.CROUCHING) and p.escape.can_start(&"ankle", method), "actions return after rest")
	var source := LowScrew.new()
	p.screw_sources.assign([source])
	var panel = hud.console
	panel.sheet._select(&"ankle")
	panel._process(0)
	check(panel.sheet.strength_readout.last_values.z == p.SCREW_STRENGTH, "local screw bonus")
	panel.sheet._select(&"mouth")
	panel._process(0)
	check(panel.sheet.strength_readout.last_values.z == 0, "no remote screw bonus")
	p.screw_sources.clear()
	source.free()
	p.body._remove_binding(&"ankle")

func check_security(stage) -> void:
	var e = stage.get_node("PatrolEncounter")
	var boxes = e.units.filter(func(u): return u.kind == Patrol.Kind.BOX and u not in e._reserve)
	var first = boxes[0]
	var second = boxes[1]
	e._visitor = first
	e._visit_phase(e.Visit.SCANNING)
	e._visit_time = e.SCAN_SECONDS - 0.01
	first.take_hit(1, false)
	check(not e._visitor and e._visit_time == 0 and first.mode == Patrol.Mode.CHASE, "hit cancels scan")
	first.disengage()
	stage.player.invisible_left = 3.0
	e._dispatch = first
	first.global_position = stage.player.global_position + Vector2.RIGHT * 3.0
	var before = first.global_position
	e._advance_dispatch(0.1)
	check(not e._carrier and first.global_position == before and not stage.player.being_escorted, "invisible target ignored")
	e._dispatch = null
	stage.player.invisible_left = 0
	first.health = 0
	var extra = e._spawn(Patrol.Kind.DRONE)
	extra.reinforcement = true
	var cargo = Capsule.duplicate()
	extra.cargo.append(cargo)
	e.security.retire(extra)
	check(second.cargo.has(cargo) and not first.cargo.has(cargo), "retirement skips disabled box")
	for box in boxes: box.health = 0
	extra = e._spawn(Patrol.Kind.DRONE)
	extra.reinforcement = true
	extra.cargo.append(Capsule.duplicate())
	var ground = stage.get_node("GroundItems")
	var count = ground.get_child_count()
	e.security.retire(extra)
	check(extra.is_queued_for_deletion() and extra.cargo.is_empty() and ground.get_child_count() == count + 1 and not extra.bonus_claimed, "drop only actual cargo")

func check_report(stage) -> void:
	var report = stage.report
	var p = stage.player
	var old_path := Progress.storage_path
	var temp := "user://issue_test_%d.cfg" % Time.get_ticks_usec()
	Progress.storage_path = temp
	var profile := Progress.new()
	var cargo := Progress.Cargo.new(p.inventory, stage.exit_gate.access_code)
	profile.credit = 1
	report.present(profile, cargo, 0, 0, false)
	check(report.retry.has_focus() and not report.saved, "failed save focuses retry")
	report._leave(true)
	check(current_scene == stage and report.retry.has_focus(), "restart requires confirmation")
	report._leave(false)
	check(current_scene == stage and report.retry.has_focus(), "changing destination needs its own confirmation")
	profile.credit = 0
	report.retry.pressed.emit()
	check(report.saved and report.home.has_focus() and profile.credit == report.target, "retry saves reward")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	Progress.storage_path = old_path

func run() -> void:
	seed(31416)
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var stage = current_scene
	var p = stage.player
	for slot in p.body._worn.keys(): p.body._remove_binding(slot)
	check_actions(stage)
	p.jump_preparation = true
	var hand = p.Inventory.Slot.LEFT_HAND
	p.inventory.select(hand)
	var capsule = Capsule.duplicate()
	check(p.inventory.receive(capsule, hand, capsule.height), "equip capsule")
	check(stage._throw_capsule(p.global_position), "throw capsule")
	var shot = stage.get_children().filter(func(n): return n is State.CapsuleFlight).front()
	shot._advance(0.45)
	var door = stage.openables.front()
	p.casting = p.UNLOCK
	p._cast_slot = &""
	p._cast_target = door
	p.cast_progress = 0.25
	var snap := State.capture(stage)
	check(snap.shift.capsules.size() == 1 and Slots._can_restore(snap), "capsule in snapshot")
	var legacy := snap.duplicate(true)
	legacy.shift.erase("capsules")
	check(Slots._can_restore(legacy), "legacy snapshot")
	var invalid := snap.duplicate(true)
	invalid.shift.capsules[0].progress = NAN
	check(not Slots._can_restore(invalid), "invalid progress rejected")
	check(Slots.load_run(self, bytes_to_var(var_to_bytes(snap))), "reload flight")
	await scene_changed
	stage = current_scene
	p = stage.player
	var hud = stage.get_node("Overlay/Location")
	check(hud.get_node("PostureControls").preparation.button_pressed, "jump checkbox restored")
	check(stage.spell_fx.fixture == stage.openables[snap.cast.door] and stage.spell_fx.is_processing(), "unlock target restored")
	shot = stage.get_children().filter(func(n): return n is State.CapsuleFlight).front()
	check(is_equal_approx(shot.progress, 0.45) and not p.inventory.item_at(hand), "no refund and correct flight progress")
	var unit = stage.get_node("PatrolEncounter").units[0]
	unit.global_position = shot.global_position + Vector2.RIGHT * 5.0
	unit.set_physics_process(false)
	await create_timer(0.18).timeout
	check(shot.landed and unit.down_left > 0 and State.capture(stage).shift.capsules.is_empty(), "one impact and no replay")
	check_security(stage)
	var voice = hud.hero_voice
	voice._queue_physical(p.PhysicalCue.EXHAUSTED)
	voice.moment(&"escaped")
	await process_frame
	check(voice.pending_physical == -1 and voice.active_priority == voice.Priority.EXIT, "escape cancels queued voice")
	check_report(stage)
	voice.stop()
	unload_current_scene()
	await create_timer(0.5).timeout
	print("ISSUE EDGES ", checks, " checks ", failures, " failures")
	quit(int(failures > 0))
