extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Interaction: " + label)

func check_contacts(actor, obstacle: StaticBody2D) -> void:
	var marker = actor.marker
	var standing = actor.Posture.STANDING
	var point := obstacle.global_position + Vector2.RIGHT * 7
	check(marker.fit_center(standing, point, 0, false) == Vector2.INF, "panel blocks movement")
	check(marker.fit_center(standing, point, 0, false, obstacle.get_rid()) == point, "joint pull ignores panel")
	check(marker.fit_center(standing, point, 0, false) == Vector2.INF, "panel restored after pull")
	var start: Vector2 = actor.global_position
	actor.global_position = point
	check(marker.solid_in_reach(1) and not marker.solid_in_reach(2), "support height")
	actor.add_collision_exception_with(obstacle)
	check(not marker.solid_in_reach(1), "temporary collision exception")
	actor.remove_collision_exception_with(obstacle)
	check(marker.solid_in_reach(1), "support restored")
	# A lying figure clears the panel at both ends but intersects it mid-turn.
	actor.global_position = obstacle.global_position + Vector2.RIGHT * 9
	var angle: float = marker.global_rotation
	marker.global_rotation = 0.0
	var pose = actor.Posture.SUPINE
	check(marker.fit_center(pose, actor.global_position, PI, false) != Vector2.INF, "end pose fits")
	check(marker.turn_center(pose, PI, false) == Vector2.INF, "sweep catches intermediate collision")
	marker.global_rotation = angle
	actor.global_position = start

func check_spring(stage) -> void:
	var p = stage.player
	var fx = stage.spell_fx
	var source = stage.mana_springs.front()
	var start: Vector2 = source.position
	var available: float = source.remaining
	var mana: float = p.mana
	p.mana = p.mana_limit - 4
	source.global_position = p.global_position + Vector2.RIGHT * 10
	source.remaining = 2.0
	var hud = stage.get_node("Overlay/Location")
	hud._update_prompt(source, false)
	var prompt = hud.door_prompt
	var original: Rect2 = prompt.get_rect()
	check(prompt.text == "吸收" and prompt._icon == source.Wisp and prompt._detail == "2 / %d" % source.CAPACITIES[source.grade] and prompt.progress > 0, "spring action and remaining charge")
	check(stage.try_interact(source, &"interact") and fx.spring == source, "spring stream starts")
	hud._update_prompt(source, false)
	var center: Vector2 = p.get_global_transform_with_canvas().origin
	check(hud.door_prompt.position.y > center.y + 30, "spring prompt leaves room for the character and stream")
	stage._physics_process(0.1)
	check(source.remaining == 1.0 and p.mana == p.mana_limit - 3, "spring recovery")
	hud._update_prompt(source, false)
	check(prompt.text == "停止" and prompt._detail.begins_with("1 /") and original == prompt.get_rect(), "toggle stays under the pointer")
	check(is_equal_approx(prompt.progress, 1.0 / source.CAPACITIES[source.grade]), "charge follows remaining mana")
	check(stage.try_interact(source, &"interact") and not fx.spring and fx.flashes.is_empty(), "cancel without depletion")
	stage.try_interact(source, &"interact")
	stage._physics_process(0.2)
	check(not source.visible and not fx.spring and fx.flashes.size() == 1 and fx.flashes[0].effect == fx.Cue.DEPLETED, "last drop dissolves once")
	fx._process(0.5)
	check(not fx.is_processing() and fx.flashes.is_empty(), "spring idle after dissolution")
	p.mana = p.mana_limit
	var stored: float = p.mana_stored
	p.mana_stored = p.mana_storage_capacity - 1
	source.remaining = 2.0
	source.show()
	stage.try_interact(source, &"interact")
	stage._physics_process(0.2)
	check(not fx.spring and source.remaining == 1 and fx.flashes.is_empty(), "full reserve stops without a false depletion flash")
	hud._update_prompt(source, false)
	check(prompt.text == "已满" and prompt._key.is_empty(), "full reserve hides interaction key")
	hud._update_prompt(stage.cell_gate, false)
	check(prompt.progress < 0 and prompt.tooltip_text.is_empty(), "new target clears spring feedback")
	p.mana_stored = stored
	p.mana = mana
	source.position = start
	source.visible = true
	source.remaining = available
	source.set_process(true)

func check_prompts(stage) -> void:
	var actor = stage.player
	var hud = stage.get_node("Overlay/Location")
	var slot = actor.Inventory.Slot.LEFT_HAND
	var door = stage.openables.back()
	check(door.attach_grip(actor, slot), "grip last fixture")
	check(stage.interaction_target() == door, "held fixture has priority")
	door.release_grip()
	check(stage._gripped_fixture() == null, "release clears priority")
	var site = stage.crevices.front()
	site.global_position = actor.global_position + Vector2.RIGHT * 12
	hud._present_fixture(stage.fixture_info(site, true))
	var initial: String = hud.info_summary.text
	var tool = stage.Loot.tool(0)
	var height = actor.held_height(slot)
	check(actor.inventory.receive(tool, slot, height, height), "receive tool")
	hud._present_fixture(stage.fixture_info(site, true))
	check(hud.info_summary.text != initial and tool.display_name in hud.info_summary.text, "new installation hint")
	actor.inventory.remove_at(slot)
	hud._present_fixture([])
	check(not hud.info_panel.visible, "hide card")
	hud._present_fixture(stage.fixture_info(site, true))
	check(hud.info_panel.visible and hud.info_summary.text == initial, "refresh on return")

func check_patrol_labels(stage) -> void:
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	var survey = stage.perception
	var unit = stage.get_node("PatrolEncounter").units[0]
	unit.visible = true
	unit.global_position = stage.player.global_position + Vector2(12, 0)
	var draws := [0]
	survey._tags.draw.connect(func(): draws[0] += 1)
	for i in 3:
		survey._process(0.0)
		await process_frame
	var index: int = survey.indices.get(unit, -1)
	check(index >= 0, "patrol entered view")
	if index < 0:
		return
	check(survey.show_detail(index), "select visible patrol")
	await process_frame
	check(draws[0] > 0, "initial tag draw")
	draws[0] = 0
	var pulses := [0]
	survey._focus.draw.connect(func(): pulses[0] += 1)
	survey._focus_tween.custom_step(0.12)
	await process_frame
	check(pulses[0] == 1 and survey._focus_glow > 0, "selection pulse drawn")
	check(draws[0] == 0, "selection pulse redrew unrelated tags")
	unit.global_position.x += 350
	survey._process(0.0)
	await process_frame
	check(survey.findings[index].bounds == unit.survey_bounds(), "offscreen patrol bounds")
	check(survey.selected == -1, "lost patrol selection")
	check(draws[0] == 0, "patrol motion redrew unrelated tags")
	unit.global_position = stage.player.global_position + Vector2(12, 0)
	unit.cargo.append(stage.Loot.master_key())
	survey.on_spell_cast(preload("res://player/perception_spell.tres"), survey.Spell.Result.SUCCESS, survey.Spell.Method.MOUTH)
	survey._process(0.0)
	await process_frame
	check(unit.sensed_cargo == unit.cargo.size(), "scan visible patrol cargo")
	draws[0] = 0
	unit.global_position.y += 2
	survey._process(0.0)
	await process_frame
	check(draws[0] == 1, "visible cargo tag follows patrol")

func check_container_labels(stage) -> void:
	var survey = stage.perception
	var index := -1
	for box in stage.containers:
		var i: int = survey.indices.get(box, -1)
		if i < 0:
			continue
		var candidate: Dictionary = survey.findings[i]
		if survey._has_tag(candidate) and survey.anchor_for(candidate) != Vector2.INF:
			index = i
			break
	check(index >= 0, "visible container after scan")
	if index < 0:
		return
	var entry: Dictionary = survey.findings[index]
	var anchor: Vector2 = survey.anchor_for(entry)
	var screen: Vector2 = survey.get_canvas_transform() * anchor
	var point: Vector2 = survey._tag(entry, screen).get_center()
	var item: int = survey.indices[entry.key.loot[0]]
	var view: Rect2 = survey.sight.view()
	survey._sync_nearby(Rect2(view.end + view.size, view.size))
	check(index not in survey._near_tags, "exclude distant container")
	survey._build_cycle_order()
	check(index not in survey._cycle_order and item not in survey._cycle_order, "skip distant box and contents when cycling")
	check(survey.tag_at(point) == index, "container tag clickable on return")
	survey._build_cycle_order()
	check(item in survey._cycle_order and survey._cycle_order.find(item) < survey._cycle_order.find(index), "cycle contents before container on return")

func check_field_feedback() -> void:
	const GripFx := preload("res://factory/grip_fx.gd")
	change_scene_to_file(preload("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	await physics_frame
	var stage = current_scene
	var p = stage.player
	p.set_physics_process(false)
	stage.set_physics_process(false)
	var gate = stage.exit_gate
	var start: Vector2 = p.global_position
	p.global_position = gate.front.to_global(Vector2(0,12))
	p.marker.global_rotation = gate.front.global_rotation
	gate.advance(0.35, p)
	check(gate.front.progress > 0 and not gate.front.granted, "partial scan")
	p.global_position = start
	gate.advance(0.1, p)
	check(gate.front.progress == 0 and not gate.front.is_processing(), "cancel scan without confirmation")
	p.global_position = gate.front.to_global(Vector2(0,12))
	gate.advance(8.0, p)
	check(gate.front.granted and gate.front.is_processing() and not gate.back.is_processing(), "confirm only on scanned side")
	gate.front._process(1.0)
	gate.restore_reader(gate.reader_state(p), p)
	check(gate.front.granted and not gate.front.is_processing(), "restore without replay")
	var door = stage.cell_gate
	p.global_position = door.interaction_point() + door.face_normal() * 12
	p.marker.global_rotation = door.global_rotation
	door.has_lock = true
	var fx = stage.spell_fx
	check(not door.grab(p) and stage._unlock_fixture(door), "locked handle blocks grip until unlock")
	check(not stage._unlock_fixture(door) and fx.flashes.size() == 1, "one flash per unlock")
	check(fx.to_global(fx.flashes.back().origin).is_equal_approx(door.handle_toward(p.global_position)), "flash at handle")
	var hud = stage.get_node("Overlay/Location")
	hud._update_prompt(door, false)
	var handle: Vector2 = door.get_canvas_transform() * door.handle_toward(p.global_position)
	check(hud.door_prompt.position.y + hud.door_prompt.size.y <= handle.y - 18 * door.get_canvas_transform().get_scale().y, "prompt clears rising lock")
	check(door.grab(p) and door.get_children().any(func(child): return child is GripFx), "grip feedback")
	door.release_grip()
	p.global_position = start
	for box in stage.containers:
		if box.loot.is_empty(): continue
		while not box.loot.is_empty():
			stage.finish_box_pickup(box, box.loot.back(), true)
		check(box.searched and box.is_processing(), "pulse on last pickup")
		box._process(1.0)
		check(not box.is_processing(), "idle after pickup")
		break
	await physics_frame
	var slot = p.Inventory.Slot.LEFT_HAND
	var height = p.held_height(slot)
	p.inventory.select(slot)
	var capsule = preload("res://items/shock_capsule.tres").duplicate()
	check(p.inventory.receive(capsule, slot, height, height), "hold capsule")
	check(not stage._throw_capsule(start + Vector2.RIGHT*200) and stage._held_capsule() == capsule, "out of reach keeps capsule")
	var impacts: Array[StringName] = []
	p.action_reported.connect(func(_message, cue):
		if cue == &"info": impacts.append(cue)
	)
	var at := start + Vector2.RIGHT * 24
	var unit = stage.Patrol.new()
	unit.position = at
	stage.get_node("Patrols").add_child(unit)
	unit.set_physics_process(false)
	unit.take_hit(0, true)
	check(unit.down_left > 0 and not unit.is_stunned(), "ordinary knockdown has no stun orbit")
	if not stage._throw_capsule(at):
		check(false, "throw in sight")
		return
	const Flight := preload("res://factory/capsule_flight.gd")
	var flights = stage.get_children().filter(func(child): return child is Flight)
	if flights.size() != 1:
		check(false, "one flight per throw")
		return
	var flight = flights[0]
	check(not stage._held_capsule() and not flight.landed and flight.global_position == at, "in flight before impact")
	paused = true
	await create_timer(0.25).timeout
	check(not flight.landed and impacts.is_empty(), "pause freezes flight and impact")
	paused = false
	await create_timer(0.35).timeout
	check(flight.landed and impacts.size() == 1, "land and resolve after travel")
	check(unit.is_stunned() and unit.down_left == capsule.SECONDS, "impact extends knockdown to full stun")
	unit._physics_process(capsule.SECONDS)
	check(not unit.is_stunned(), "clear stun on recovery")
	await create_timer(0.5).timeout
	check(not is_instance_valid(flight) and impacts.size() == 1, "fade without another impact")

func run() -> void:
	seed(12538)
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	var obstacle := StaticBody2D.new()
	var collision := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4, 60)
	collision.shape = rect
	obstacle.add_child(collision)
	obstacle.position = Vector2(-500,-500)
	current_scene.add_child(obstacle)
	await physics_frame
	await process_frame
	check_contacts(current_scene.player, obstacle)
	check_spring(current_scene)
	check_prompts(current_scene)
	await check_patrol_labels(current_scene)
	check_container_labels(current_scene)
	await check_field_feedback()
	print("RESULT interaction failures=", failures)
	unload_current_scene()
	await create_timer(0.4).timeout
	quit(int(failures > 0))
