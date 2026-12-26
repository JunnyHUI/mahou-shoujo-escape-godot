extends RefCounted

const Reader := preload("res://factory/access_door.gd")
const Rooms := preload("res://factory/rooms.gd")
static var WireRooms := _rooms_for("wire")
static var BeamRooms := _rooms_for("beam")

static func _rooms_for(kind: String) -> Array:
	var rooms := Rooms.with("lines").filter(func(room): return kind in Rooms.info(room).lines)
	rooms.make_read_only()
	return rooms

# Intersect an axis with solid faces. Keep the endpoints on the open side of each face.
static func _gap(center: Vector2, axis: int, solids: Array[Rect2]) -> Vector2:
	var cross := 1-axis
	var edges := Vector2(-INF,INF)
	for solid in solids:
		if center[cross]<solid.position[cross] or center[cross]>solid.end[cross]: continue
		if solid.end[axis]<=center[axis]:
			edges.x=maxf(edges.x,solid.end[axis])
		elif solid.position[axis]>=center[axis]:
			edges.y=minf(edges.y,solid.position[axis])
		else:return Vector2.ZERO
	return edges

static func _candidate(at: Vector2, axis: int, solids: Array[Rect2], access, forbidden: Array[Vector3]) -> Rect2:
	var edges := _gap(at,axis,solids)
	if edges.y-edges.x<29 or edges.y-edges.x>104:return Rect2()
	var along := Vector2.RIGHT if axis==0 else Vector2.DOWN
	var across := along.orthogonal()
	var a := at+along*(edges.x-at[axis]+2)
	var b := at+along*(edges.y-at[axis]-2)
	var middle := (a+b)*.5
	# No corners, dead ends or single-sided trips against a solid panel.
	for offset in [-4,4]:
		var other := _gap(middle+across*offset,axis,solids)
		if not other.is_equal_approx(edges):return Rect2()
	for offset in [-20,0,20]:
		if not access.contains(middle+across*offset):return Rect2()
	for zone in forbidden:
		var point:=Vector2(zone.x,zone.y)
		if Geometry2D.get_closest_point_to_segment(point,a,b).distance_squared_to(point)<zone.z*zone.z:return Rect2()
	return Rect2(a,b-a)

static func near_doors(stage,strip: Rect2,room: String) -> Array:
	var doors:=[]
	for door in stage.new_doors:
		if door is Reader or door==stage.cell_gate:continue
		var near:=Geometry2D.get_closest_point_to_segment(door.position,strip.position,strip.end)
		if door.get_meta("room")==room or (room==Rooms.HALL and near.distance_to(door.position)<=165):
			doors.append(door)
	return doors

static func choose(stage,access,solids: Array[Rect2]) -> Array:
	var rng:=RandomNumberGenerator.new()
	rng.seed=stage.run_seed ^ 0x4c494e45
	var floor_map=stage.get_node("Floor")
	var forbidden:Array[Vector3]=[]
	var entry:Vector2=stage.player.global_position
	forbidden.append(Vector3(entry.x,entry.y,155))
	for obj in stage.ducts+stage.new_doors.keys()+stage.mana_springs:
		var p:Vector2=obj.global_position
		forbidden.append(Vector3(p.x,p.y,47))
	for arm in stage.capture_arms:
		forbidden.append(Vector3(arm.position.x,arm.position.y,70))
	for cell in stage.traps.plates:
		forbidden.append(Vector3(cell.x*stage.traps.GRID,cell.y*stage.traps.GRID,24))
	var candidates := []
	var seen:={}
	for patch in floor_map.patches:
		var room:String=patch.name
		if room!=Rooms.HALL and room not in WireRooms and room not in BeamRooms:continue
		var bounds:Rect2=patch.area
		var nearby:Array[Rect2]=[]
		var search:=bounds.grow(105)
		for solid in solids:
			if search.intersects(solid):nearby.append(solid)
		for center in access.free_points(bounds.grow(-10),24):
			for axis in 2:
				var strip:=_candidate(center,axis,nearby,access,forbidden)
				if strip.size==Vector2.ZERO or seen.has(strip.position):continue
				if floor_map.location_at(strip.get_center())!=room:continue
				seen[strip.position]=true
				candidates.append([strip,room,rng.randf(),bounds])
	var sites:=[]
	var counts:=[rng.randi_range(5,8),rng.randi_range(4,6)]
	var used:={}
	var beam:=rng.randi_range(1,3)
	# One line per passage / room. Alternate between the two pools for shared sites.
	for i in 16:
		var kind:=i%2
		if counts[kind]<=0:continue
		var best:Array=[]
		var high:=-INF
		for item in candidates:
			var strip:Rect2=item[0]
			var room:String=item[1]
			var key:Variant=item[3] if room==Rooms.HALL else room
			if used.has(key):continue
			var score:float=item[2]
			if room==Rooms.HALL:score+=.8 if i%6<2 else .0
			elif room in (WireRooms if kind==0 else BeamRooms):score+=.7
			if score<=high or (kind and near_doors(stage,strip,room).is_empty()):continue
			var clear:=true
			for prior in sites:
				if strip.get_center().distance_to(prior[0].get_center())<155:
					clear=false
					break
			if clear:
				high=score
				best=[strip,room,key]
		if best.is_empty():continue
		used[best[2]]=true
		sites.append([best[0],best[1],beam if kind else 0,rng.randf()*7.0])
		if kind:beam=beam%3+1
		counts[kind]-=1
	return sites
