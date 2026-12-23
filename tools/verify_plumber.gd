extends SceneTree

var checks := 0
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(why)

func positions(stage) -> Array:
	return stage.ducts.map(func(v): return v.global_position)

func play(rank: int, legacy := false) -> void:
	var stage = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	if legacy: stage.layout_revision = 19
	var p = stage.get_node("Player")
	if rank: p.build.skills = {&"plumber":rank}
	seed(197)
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	var floor_plan = stage.get_node("Floor")
	var points := positions(stage)
	check(points.size() == 8 + mini(rank,2)*2, "duct count at rank %d" % rank)
	var links := {}
	var tools := 0
	for i in range(0,points.size(),2):
		var link := []
		for j in [i,i+1]:
			var v = stage.ducts[j]
			var room: String = floor_plan.location_at(points[j] + v.normal*5.0)
			if room == "旧工具间": tools += 1
			check(room == v.room and room != "" and (legacy or room not in ["档案室","监控室"]), "room " + room)
			check(points.count(points[j]) == 1 and v.other == stage.ducts[j^1], "unique paired grate")
			link.append(room)
		link.sort()
		check(link[0] != link[1] and not links.has(link), "distinct route %s" % str(link))
		links[link] = true
	check(tools == stage.get_node("PatrolEncounter")._tool_vents.size(), "patrol registers every tool room grille")
	var vent = stage._tool_duct[0]
	var exit = vent.other
	var info: String = "通往" + floor_plan.location_at(exit.global_position + exit.normal*5.0)
	var q = stage.perception
	check(not stage.landmarks.routes.has(0), "no preview of unexplored route")
	p.global_position = vent.global_position + vent.normal*18
	p.marker.global_rotation = Vector2.UP.angle_to(-vent.normal)
	stage.camera.offset = Vector2.ZERO
	stage.camera.reset_smoothing()
	stage.camera.force_update_scroll()
	for frame in 15: await physics_frame
	check(q.indices.has(vent), "nearby grille discovered at rank %d" % rank)
	if q.indices.has(vent):
		var entry = q.findings[q.indices[vent]]
		check((q._has_tag(entry) and entry.title == info) == (rank == 3), "destination label " + str(entry.title))
	check((info in stage.describe_fixture(vent)[1]) == (rank == 3), "exit in details")
	check(stage.landmarks.route_by_vent.has(vent) == (rank == 3), "map preview on discovery")
	check(not exit.opened and not vent.opened, "preview keeps both grilles closed")
	if rank == 3 or legacy or rank == 1:
		var data = bytes_to_var(var_to_bytes(stage.RunState.capture(stage)))
		if stage.RunState.Slots.load_run(self,data):
			await scene_changed
			await physics_frame
			stage = current_scene
			check(not has_meta(&"load_error") and positions(stage) == points, "saved duct coordinates")
			check(stage.landmarks.routes.has(3) == (rank == 3), "saved map preview")
			check((info in stage.describe_fixture(stage._tool_duct[0])[1]) == (rank == 3), "saved destination")
		else:
			check(false,"load saved run")
	unload_current_scene()
	await process_frame

func run() -> void:
	for rank in 4: await play(rank)
	await play(0,true)
	OS.delay_msec(180)
	await process_frame
	print("PLUMBER ",checks," checks ",errors," errors")
	quit(int(errors > 0))
