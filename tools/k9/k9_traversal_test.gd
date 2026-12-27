extends "res://tools/k9/k9_suite.gd"
const T=preload("res://mods/k9/equipment.gd").Terms
const Actions=preload("res://mods/k9/actions.gd")

func _init():
	if OS.get_environment("K9_TEST_SAVE") != "isolated" or not OS.get_user_data_dir().contains("test-k9-gear"):
		quit(2)
		return
	run.call_deferred()

func run():
	set_meta(T.PENDING,{"k9_mode":3})
	set_meta(T.DRAFT_SEED,701)
	change_scene_to_file("res://factory.tscn")
	for i in 6: await process_frame
	var s=current_scene
	var p=s.get_node("PatrolEncounter")
	var a=s.player
	var g=s.exit_gate
	p.process_mode=Node.PROCESS_MODE_DISABLED
	s.get_node("Patrols").process_mode=Node.PROCESS_MODE_DISABLED
	s.traps.process_mode=Node.PROCESS_MODE_DISABLED
	for door in [s.cell_gate,g]:
		door.unlock()
		door.open_for_enemy(a)
		assert(door.opened)
	for i in 8: await process_frame
	var origin=a.global_position
	assert(Actions.front(a.body) and Actions.hind(a.body))
	# Seed 701, collision sample window spanning both doors and the north aisle.
	var grid=AStarGrid2D.new()
	grid.region=Rect2i(165,-16,240,205)
	grid.cell_size=Vector2(8,8)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var q=PhysicsShapeQueryParameters2D.new()
	q.shape=CircleShape2D.new()
	q.shape.radius=9
	q.exclude=[a.get_rid()]
	q.collision_mask=a.collision_mask
	var space=a.get_world_2d().direct_space_state
	for x in range(165,405):
		for y in range(-16,189):
			var id=Vector2i(x,y)
			q.transform=Transform2D(0,grid.get_point_position(id))
			if space.intersect_shape(q,1): grid.set_point_solid(id)
	var start=Vector2i((a.global_position/8).round())
	var end=Vector2i(((g.global_position+Vector2(40,0))/8).round())
	print(start,end,grid.is_point_solid(start),grid.is_point_solid(end),s.cell_gate.opened,g.opened)
	grid.set_point_solid(start,false)
	var path=grid.get_point_path(start,end)
	assert(path.size()>100)
	print("path ",path.size(),path.slice(-4))
	var keys=["move_east","move_west","move_north","move_south"]
	var index=1
	for i in 75000:
		for key in keys: Input.action_release(key)
		a.stamina=100
		if a.k9_prone and not a.locked: a.set_posture(a.Posture.SUPINE)
		if a.posture==a.Posture.SUPINE and a.can_request_posture(a.Posture.SITTING) and i%30==0:
			a.set_posture(a.Posture.SITTING)
		assert(Actions.front(a.body) and Actions.hind(a.body))
		if s.escaped or index>=path.size(): break
		var diff=path[index]-a.global_position
		if diff.length()<5:
			index+=1
			continue
		if abs(diff.x)>3: Input.action_press(keys[0 if diff.x>0 else 1])
		if abs(diff.y)>3: Input.action_press(keys[3 if diff.y>0 else 2])
		await process_frame
		if i%5000==0: print(index,a.global_position,diff,a.posture,a.locked,paused,a.movement_locked,a.velocity,a.restraint_controls,a.capture_arm)
	print("finish ",index,a.global_position,s.escaped)
	assert(s.escaped and origin.distance_to(a.global_position)>1400)
	assert(Actions.front(a.body) and Actions.hind(a.body))
	print("K9 ESCAPE ROUTE PASS")
	await finish_suite()
