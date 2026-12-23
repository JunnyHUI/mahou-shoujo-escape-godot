extends SceneTree

const Patrol := preload("res://factory/patrol.gd")
const Paths := preload("res://factory/patrol_paths.gd")
const DT := 1.0 / 60
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Patrol navigation: " + label)

func wall(at: Vector2, size: Vector2) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	var collider := CollisionShape2D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	root.add_child(body)
	return body

func check_routes() -> void:
	var divider := wall(Vector2(100, 90), Vector2(10, 80))
	var panel := wall(Vector2(60, 175), Vector2(10, 10))
	await physics_frame
	var grid := Paths.Grid.new(root.world_2d, Rect2i(0, 0, 200, 200), 4.0, 1)
	var agent := Paths.new()
	var start := Vector2(10, 80)
	var goal := Vector2(190, 80)
	var first := agent.waypoint(start, goal, grid, DT)
	check(first != goal and first != start and grid.clear_between(start, first), "detour around divider")
	var retry := agent.retry
	for tick in 6:
		panel.position.x += 1
		panel.force_update_transform()
		grid.door_moved(Rect2(50, 165, 30, 20), 1)
		check(agent.waypoint(start, goal, grid, DT) == first and agent.retry < retry, "keep route past distant edits")
		retry = agent.retry
	# Block the smoothed first leg between its endpoints.
	panel.position = (start + first) * 0.5
	panel.force_update_transform()
	grid.door_moved(Rect2(50, 165, 30, 20), 1)
	grid.door_moved(Rect2(panel.position - Vector2(5,5), Vector2(10,10)), 1)
	var next := agent.waypoint(start, goal, grid, DT)
	check(not grid.clear_between(start, first) and grid.clear_between(start, next) and next != start, "reroute blocked shortcut")
	var later := agent.path[agent.path.size() - 7]
	var gate := wall(later, Vector2(10,10))
	await physics_frame
	grid.door_moved(Rect2(later - Vector2(5,5), Vector2(10,10)), 1)
	agent.waypoint(start, goal, grid, DT)
	check(not agent.path.is_empty() and not agent.path.has(later), "reroute before reaching a blocked cell")
	var old := agent.path[agent.path.size() - 9]
	gate.position = old
	gate.force_update_transform()
	grid.door_moved(Rect2(old - Vector2(5,5), Vector2(10,10)).merge(Rect2(later - Vector2(5,5), Vector2(10,10))), 1)
	grid.sync()
	grid.door_moved(Rect2(10,160,20,20), 1)
	grid.sync()
	agent.waypoint(start, goal, grid, DT)
	check(not agent.path.is_empty() and not agent.path.has(old), "resume after missing two grid updates")
	for body in [gate, divider, panel]:
		body.free()
	await physics_frame
	check(agent.waypoint(start, goal, grid, DT) == goal and agent.path.is_empty(), "return to direct travel")

func check_traffic() -> void:
	var level := load("res://pixel_top/factory_top.tscn")
	seed(345)
	change_scene_to_packed(level)
	await scene_changed
	await physics_frame
	var stage = current_scene
	var enc = stage.get_node("PatrolEncounter")
	enc.set_physics_process(false)
	stage.player.set_physics_process(false)
	stage.player.invisible_left = 90.0
	for unit in enc.units:
		unit.set_physics_process(false)
		unit.global_position -= Vector2(4000,4000)
	var junction: Vector2 = stage.get_node("Floor").active_plan.junction
	var center: Vector2 = stage.MapFloor.world(junction.x - 94, junction.y)
	var left := center - Vector2(40,0)
	var right := center + Vector2(40,0)
	var a: Patrol = enc._create_unit(Patrol.Kind.BOX)
	var b: Patrol = enc._create_unit(Patrol.Kind.BOX)
	a.set_physics_process(false)
	b.set_physics_process(false)
	a.global_position = left
	b.global_position = right
	a.investigate(right)
	b.investigate(left)
	var closest := INF
	for tick in 200:
		await physics_frame
		a.advance_investigation(DT)
		b.advance_investigation(DT)
		closest = minf(closest, a.position.distance_to(b.position))
		if a._look_time > 0 and b._look_time > 0: break
	check(closest > a.hull_radius + b.hull_radius - 0.1, "head-on pass keeps both hulls separate")
	check(a._look_time > 0 and b._look_time > 0, "both reach opposite sound sources")
	var barrier := wall(center + Vector2(0,17), Vector2(94,4))
	a.global_position = left
	b.global_position = center
	a.investigate(right)
	for tick in 190:
		await physics_frame
		a.advance_investigation(DT)
		if a._look_time > 0: break
	check(a._look_time > 0 and a.position.x > center.x, "pass on open side next to wall")
	barrier.free()
	# With the same last sighting in view, search behind a partner already looking.
	a.global_position = center - Vector2(34,0)
	b.global_position = center - Vector2(18,0)
	for unit in [a, b]:
		unit.mode = Patrol.Mode.SEARCH
		unit.last_seen = center
		unit.memory_left = Patrol.LOST_SECONDS
		unit._look_time = 0.0
	await physics_frame
	b._search_last_seen(DT)
	var waiting_at := a.global_position
	a._search_last_seen(DT)
	check(a._look_time > 0.0 and a.position == waiting_at, "sweep behind partner without crowding")
	a.last_seen = right
	a._search_last_seen(DT)
	check(a.position != waiting_at, "different destination still needs a detour")
	b.global_position = right + Vector2(10,0)
	a.assign_circuit(PackedVector2Array([left,center,center+Vector2.DOWN*12,left+Vector2.DOWN*12]),0)
	a.mode = Patrol.Mode.PATROL
	await physics_frame
	var before := a.position
	a.push_back(Vector2.UP * 12.0)
	for tick in 40:
		if a.recoil.length_squared() < 0.01: break
		a._physics_process(DT)
	var displaced := a.position
	check(before.y - displaced.y > 11.8, "apply recoil before returning")
	a._physics_process(DT)
	check(displaced.distance_to(a.position) <= a.speed * DT + 0.01, "no snap to circuit after recoil")
	for tick in 50: a._physics_process(DT)
	check(a.mode == Patrol.Mode.PATROL, "resume circuit after recoil")
	await check_recovery(enc, a, center)
	unload_current_scene()
	await create_timer(0.4).timeout

func check_recovery(enc, bot: Patrol, center: Vector2) -> void:
	# The authored return point is temporarily inside a solid obstruction.
	var left := center - Vector2(40,0)
	var right := center + Vector2(40,0)
	bot.assign_circuit(PackedVector2Array([left,right,right+Vector2.DOWN*12,left+Vector2.DOWN*12]),0)
	bot._distance = bot._route.get_closest_offset(center - bot._start)
	var blocked := bot._distance
	bot.mode = Patrol.Mode.RETURN
	var obstacle := wall(center,Vector2(12,12))
	await physics_frame
	# Losing sight must not send the unit into the obstruction until the stall timer fires.
	var origin := center - Vector2(0,24)
	bot.position = origin
	bot.mode = Patrol.Mode.CHASE
	bot.lose_actor()
	bot.memory_left = DT
	bot._update_behavior(DT)
	var home: Vector2 = bot._start + bot._route.sample_baked(bot._distance)
	check(bot.mode == Patrol.Mode.RETURN and bot.position == origin, "search ends without teleporting")
	check(home.distance_to(center) > bot.hull_radius + 6, "rejoin clear part of obstructed circuit after cloak")

	# A point can also become blocked while the unit is already returning.
	bot.position = left
	bot._distance = blocked
	var biggest := 0.0
	for tick in 360:
		await physics_frame
		var before := bot.position
		bot._update_behavior(DT)
		biggest = maxf(biggest,bot.position.distance_to(before))
		if bot.mode == Patrol.Mode.PATROL: break
	check(bot.mode == Patrol.Mode.PATROL and bot._distance != blocked, "bypass blocked return point")
	check(biggest <= bot.speed * DT + 0.1, "recovery respects movement speed")

	# An inspection cannot skip its destination to rejoin the patrol.
	bot.position = left
	bot.mode = Patrol.Mode.RETURN
	enc._visitor = bot
	var saved := bot._distance
	var sidestep := false
	# Allow time to walk to the closest reachable grid point before the stall.
	for tick in 270:
		await physics_frame
		bot.move_toward_point(center,DT)
		if bot._detour_left > 0.0 and bot.position.distance_to(bot._travel_origin) > 8.0:
			sidestep = true
			break
	check(sidestep and enc._visitor == bot and bot._distance == saved, "stalled visitor sidesteps without losing assignment")
	obstacle.free()
	for tick in 180:
		await physics_frame
		bot.move_toward_point(center,DT)
		if bot.position.distance_to(center) < 0.1: break
	check(bot.position.distance_to(center) < 0.1, "reach inspection goal after blockage clears")
	enc._visitor = null

func run() -> void:
	await check_routes()
	await check_traffic()
	print("NAVIGATION ", checks, " checks ", failures, " failures")
	quit(int(failures > 0))
