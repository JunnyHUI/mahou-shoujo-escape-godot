extends "res://tools/verify_touch.gd"

const Patrol := preload("res://factory/patrol.gd")
const MapFloor := preload("res://search_floor.gd")

func run() -> void:
	set_meta(&"opening_seed", 81)
	preload("res://factory/alert_rules.gd").initial = 0
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var stage = current_scene
	var floor_map: MapFloor = stage.get_node("Floor")
	var e = stage.get_node("PatrolEncounter")
	var areas := {}
	for patch in floor_map.patches:
		if patch.name not in floor_map._room_zones: continue
		var room: Rect2 = patch.area
		var district := floor_map.support_zone(room.get_center())
		areas[district] = true
		check(district == floor_map.support_zone(room.position + Vector2.ONE) and district == floor_map.support_zone(room.end - Vector2.ONE), "support: whole room " + patch.name)
	check(areas.size() == 4, "support: four populated districts")
	var junction: Vector2 = floor_map.active_plan.junction
	var edge := MapFloor.world(junction.x, floor_map.active_plan.support_split.y)
	var origin := edge + Vector2.UP * 12
	var across := edge + Vector2.DOWN * 12
	check(floor_map.location_at(origin) == "环廊" and floor_map.location_at(across) == "环廊", "support: continuous aisle")
	check(e.support_zone(origin) != e.support_zone(across), "support: opposite districts")
	stage.open_map()
	var borders: Array[Rect2] = stage.overview._district_edges
	check(stage.overview.visible and not borders.is_empty() and stage.minimap._district_edges.is_empty(), "support: only the overview draws borders")
	var marked := false
	for border in borders:
		var mid := MapFloor.OFFSET + border.get_center() * MapFloor.PLAN_SCALE
		var offset := border.size.normalized().orthogonal() * 0.25
		check(e.support_zone(mid+offset) != e.support_zone(mid-offset), "support: visible border separates actual districts")
		if border.grow(0.1).has_point((edge-MapFloor.OFFSET)/MapFloor.PLAN_SCALE): marked = true
	check(marked, "support: crossing between the radio targets is marked")
	stage.overview.dismissed.emit()
	stage.player.global_position = origin
	stage.player.force_update_transform()
	stage.camera.reset_smoothing()
	stage.camera.force_update_scroll()
	e._awaken()
	var boss: Patrol = e.iron_unit
	var local: Patrol = e.units[0]
	var neighbor: Patrol = e.units[1]
	var elite: Patrol = e.units[2]
	elite.make_elite(e.alert.tier)
	for unit in e.units:
		unit.mode = Patrol.Mode.PATROL
		unit.global_position = across + Vector2.DOWN * 1200
	local.global_position = origin + Vector2.UP * 36
	neighbor.global_position = across
	elite.global_position = across
	boss.global_position = across
	e.dispatch_nearby(origin, 64)
	check(local.mode == Patrol.Mode.INVESTIGATE and neighbor.mode == Patrol.Mode.PATROL, "support: local radio only")
	check(legal_response(elite,origin) and legal_response(boss,origin), "support: elite and iron can answer across boundary")
	stage.player.noise_made.emit(stage.player.NoiseCue.BELL_SMALL, origin)
	check(legal_response(neighbor,origin), "support: an audible bell crosses the same boundary")
	check(e.units[3].mode == Patrol.Mode.PATROL, "support: distant robot cannot hear bell")
	var remote: Vector2 = floor_map.local_world("旧工具间",148,395)
	var distant: Patrol = e.units[3]
	distant.global_position = remote
	neighbor.mode = Patrol.Mode.PATROL
	stage.player.noise_made.emit(stage.player.NoiseCue.ALARM, remote)
	check(legal_response(distant,remote) and neighbor.mode == Patrol.Mode.PATROL, "support: remote alarm heard near sensor, not camera")
	elite.global_position += Vector2.DOWN * 30
	elite.down_left = 1.0
	check(not e._nearest_box(origin,false,e.support_zone(origin)), "support: foreign ordinary box excluded")
	elite.down_left = 0.0
	e.call_box()
	check(e._dispatch == elite, "support: drone calls eligible elite over closer foreign box")
	e._advance_dispatch(0.01)
	check(legal_response(elite,origin), "support: elite investigates call")
	var before: int = e.units.size()
	var view: Rect2 = stage.get_node("Sight").view().grow(21)
	var entry: Vector2i = e._entry_point(Patrol.Kind.DRONE,-1,view)
	var site: Vector2 = e._posts[entry.x].points[entry.y]
	e.security.alarm(site)
	var extra: Patrol = e.units.back()
	check(e.units.size() == before+1 and extra.reinforcement and legal_response(extra,site), "support: fresh alarm response")
	check(e.support_zone(extra.global_position) == e.support_zone(site) and not view.has_point(extra.global_position), "support: fresh arrival in same district off screen")
	for i in range(e.security.limit() - e.security.live_count()): e._spawn(Patrol.Kind.DRONE)
	for unit in e.units:
		unit.mode = Patrol.Mode.PATROL
		unit.global_position = across
	e.security.alarm(origin)
	check(e.units.all(func(u): return u.mode == Patrol.Mode.PATROL), "support: repeated alarm at cap leaves foreign drones alone")
	local.global_position = origin + Vector2.UP * 50
	e.security.alarm(origin)
	check(legal_response(local,origin), "support: local drone chosen despite closer foreign drones")
	extra.make_elite(e.alert.tier)
	e.security.alarm(origin)
	check(legal_response(extra,origin), "support: elite drone can respond when full")
	elite.down_left = 1.0
	e.call_box()
	e._advance_dispatch(5.0)
	check(not e._dispatch and e._summon_left == 0.0 and e.security.live_count() == e.security.limit(), "support: no remote box or drone eviction for ordinary backup")
	var actor = stage.player
	for unit in e.units:
		if unit.kind == Patrol.Kind.BOX: unit.down_left = 1.0
	local.begin_chase(false)
	actor.stamina = 1.0
	e.damage_player(local.DRONE_HIT_DAMAGE)
	e._physics_process(0.0)
	check(e._summon_left > 0.0 and e._recovering and not e._dispatch, "support: defeat queues pickup when all boxes are down")
	actor.stamina = 10.0
	actor.set_posture(actor.Posture.SITTING)
	check(not e._recovering and e.awaiting_pickup(), "support: sitting up ends protection but preserves the order")
	var foreign = e.units.filter(func(u): return u.kind == Patrol.Kind.BOX and not u.elite and not u.iron).front()
	foreign.down_left = 0.0
	e._advance_dispatch(5.0)
	check(e._dispatch == foreign, "support: pending custody still dispatches across districts at cap")
	unload_current_scene()
	await process_frame
	print("SUPPORT ",checks," checks ",errors," errors")
	quit(int(errors>0))

func legal_response(unit: Patrol, at: Vector2) -> bool:
	return unit.mode == Patrol.Mode.INVESTIGATE and unit.sound_origin == at
