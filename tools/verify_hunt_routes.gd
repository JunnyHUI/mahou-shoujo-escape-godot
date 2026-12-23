extends SceneTree

const Alert := preload("res://factory/alert_rules.gd")
const Slots := preload("res://factory/save_slots.gd")
const Patrol := preload("res://factory/patrol.gd")
const Layout := preload("res://factory/random_layout.gd")
const DT := 0.05
var failures := 0
var checks := 0
var enc
var floor_plan

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Hunt routes: " + label)

func bind_stage() -> void:
	enc = current_scene.get_node("PatrolEncounter")
	floor_plan = current_scene.get_node("Floor")
	enc.set_physics_process(false)
	for unit in enc.units: unit.set_physics_process(false)

func run() -> void:
	Alert.initial = 0
	var scene = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	seed(31416)
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	bind_stage()
	var pool: Array = enc.hunt_routes.hunts.duplicate(true)
	check(pool.size() >= enc.units.size(), "enough routes for the whole shift")
	if pool.is_empty():
		quit(1)
		return
	var rooms := {}
	for route in pool:
		var visited := {}
		for point in route:
			var room: String = floor_plan.location_at(point)
			check(room not in Layout.CORNERS and room != "旧工具间" and enc._doors_by_room.has(room), "main rooms only")
			visited[room] = true
			rooms[room] = true
		check(route.size() in [3,4] and visited.size() == route.size(), "distinct rooms per tour")
	check(rooms.has_all(Layout.PATROL_ROOMS), "include both reader rooms")
	current_scene.player.invisible_left = 999.0
	enc._visibility_changed(true)
	var before: int = enc.rng.state
	var selected := {}
	var starts := {}
	enc._hunt_active = true
	enc._inspection_left = 999.0
	for guard: Patrol in enc.units:
		check(guard.hunt_route == -1, "ordinary patrol keeps its own circuit")
		guard._update_behavior(DT)
		selected[guard.hunt_route] = true
		starts[pool[guard.hunt_route][0]] = true
	check(selected.size() == enc.units.size() and starts.size() == selected.size(), "spread initial searches")
	check(enc.rng.state == before, "selection leaves inspection rolls alone")
	var entered := {}
	var changed := {}
	for tick in 3000:
		for guard: Patrol in enc.units:
			var old := guard.hunt_route
			var stop := guard.hunt_stop
			guard._update_behavior(DT)
			if guard._look_time > 0.0:
				var room: String = floor_plan.location_at(guard.global_position)
				if not entered.has(guard): entered[guard] = {}
				entered[guard][room] = true
			var end: int = guard.hunt_stop if old == guard.hunt_route else pool[old].size()
			for skipped in range(stop + 1,end):
				var claimed := false
				for peer: Patrol in enc.units:
					if peer != guard and pool[peer.hunt_route][peer.hunt_stop] == pool[old][skipped]:
						claimed = true
				check(claimed, "finish all unclaimed stops before reroll")
			if old != guard.hunt_route:
				check(guard.hunt_stop == 0, "start at the first stop")
				check(pool[old][stop] != pool[guard.hunt_route][0], "avoid immediate backtracking")
				changed[guard] = true
		enc._physics_process(DT)
		if changed.size() == enc.units.size(): break
	for guard in enc.units:
		check(entered.get(guard,{}).size() >= 2, "physically enter multiple rooms")
	check(changed.size() >= 2, "multiple units finish and select again")
	var first: Patrol = enc.units[0]
	var index := first.hunt_route
	var step := first.hunt_stop
	first.investigate(first.global_position)
	first._update_behavior(0.1)
	check(first.mode == Patrol.Mode.INVESTIGATE, "investigation preempts route")
	first.disengage()
	first._update_behavior(DT)
	check(first.hunt_route == index and first.hunt_stop == step, "resume after distraction")
	var next: int = enc.hunt_routes.pick_hunt(first,enc.units)
	var data = current_scene.RunState.capture(current_scene)
	if not Slots._can_restore(data) or not Slots.load_run(self,bytes_to_var(var_to_bytes(data))):
		check(false,"load mid-tour")
		quit(1)
		return
	await scene_changed
	bind_stage()
	first = enc.units[0]
	check(enc._hunt_active and enc.hunt_routes.hunts == pool, "regenerate the same pool")
	check(first.hunt_route == index and first.hunt_stop == step and first.hunt_lap == data.shift.units[0].hunt_lap, "restore tour cursor")
	check(enc.hunt_routes.pick_hunt(first,enc.units) == next, "same next draw after loading")
	var pos := first.global_position
	enc._hunt_active = false
	first._update_behavior(DT)
	check(first.hunt_route < 0 and first.global_position.distance_to(pos) <= first.speed * DT + 0.01, "return without teleporting")
	await check_traffic()
	unload_current_scene()
	await create_timer(0.4).timeout
	print("HUNT ROUTES ",checks," checks ",failures," failures")
	quit(int(failures > 0))

func check_traffic() -> void:
	# Advance the physics world between moves so each hull sees the other one.
	var incoming: Patrol = enc.units[0]
	var outgoing: Patrol = enc.units[1]
	incoming.flight_height = Patrol.Item.Height.MEDIUM
	enc._hunt_active = true
	enc._scheduled_patrols = false
	current_scene.set_physics_process(false)
	enc.actor.set_physics_process(false)
	var pool: Array = enc.hunt_routes.hunts
	incoming.mode = Patrol.Mode.PATROL
	outgoing.mode = Patrol.Mode.PATROL
	incoming.hunt_route = 0
	incoming.hunt_stop = 0
	outgoing.hunt_route = 0
	outgoing.hunt_stop = 1
	incoming.global_position = pool[0][1] + Vector2.RIGHT * incoming.speed
	outgoing.global_position = pool[0][1] - Vector2.RIGHT * outgoing.speed
	var pair := [incoming,outgoing]
	check(enc.hunt_routes.next_stop(incoming,pair) == 2, "skip shared second stop with matching arrival")
	outgoing.global_position = pool[0][1] - Vector2.RIGHT * outgoing.speed * 10
	check(enc.hunt_routes.next_stop(incoming,pair) == 1, "keep visits far apart in time")
	outgoing.global_position = pool[0][1]
	outgoing._look_time = 0.5
	incoming.hunt_stop = 1
	incoming._look_time = 0.0
	incoming._hunt(DT)
	check(incoming.hunt_stop >= 2 or incoming.hunt_route != 0, "nearby sweep covers a duplicate visit")
	for room in ["档案室","机体装配间","暂存间"]:
		var door: Node2D = enc._doors_by_room[room][0]
		var inside := door.to_global(Vector2(-3,35 * enc._inside_side(door)))
		var outside := door.to_global(Vector2(-3,-56 * enc._inside_side(door)))
		incoming.global_position = door.to_global(Vector2(-3,-35 * enc._inside_side(door)))
		outgoing.global_position = inside
		await physics_frame
		var passed := false
		for tick in 300:
			incoming.move_toward_point(enc.door_waypoint(incoming,inside),1.0/60)
			outgoing.move_toward_point(enc.door_waypoint(outgoing,outside),1.0/60)
			enc._physics_process(1.0/60)
			await physics_frame
			if incoming.global_position.distance_to(inside) < 12 and outgoing.global_position.distance_to(outside) < 12:
				passed = true
				break
		check(passed, "opposite directions clear doorway: " + room)
