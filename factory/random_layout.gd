extends RefCounted

# Layout coordinates use the same units as layout.json. All geometry is local to one run.
const Rooms := preload("res://factory/rooms.gd")
static var CORNERS := Rooms.with("corner")
# The first two regular posts are a drone and a box. Both rooms open south.
static var PATROL_ROOMS := _patrol_rooms()
const HALL := Rooms.HALL
const HALF := 30
const SPUR := 16
const SPUR_NECK := 33
const NECK_HALF := 24
var rng := RandomNumberGenerator.new()
var plan: Dictionary
var bounds := {}
var rooms := {}
var cells := {}
var branches := {}
var sides := []
var exits := []
var required := {}
var lanes := []
var mouths := []

static func _patrol_rooms() -> Array:
	var names := [Rooms.MONITOR, Rooms.ARCHIVE]
	names.make_read_only()
	return names

func shuffle(values: Array) -> void:
	for i in range(values.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = values[j]
		values[j] = values[i]
		values[i] = tmp

func generate(source: Dictionary, run_seed: int) -> Dictionary:
	rng.seed = run_seed ^ 0x4c414e45
	plan = source.duplicate(true)
	plan.merge({"shifts":{}, "branches":{}, "circuits":[], "crevices":[], "ducts":[],
		"cover":[], "aisle_cover":[], "walls":[], "floors":[]}, true)
	for f in source.floors:
		if not source.wall_layouts.has(f[4]): continue
		var rect := Rect2(f[0], f[1], f[2], f[3])
		bounds[f[4]] = rect if not bounds.has(f[4]) else bounds[f[4]].merge(rect)
	var main := bounds.keys().filter(func(key): return key not in CORNERS)
	var ends := CORNERS.duplicate()
	shuffle(main)
	shuffle(ends)
	for room: String in bounds:
		# Add usable floor beyond the authored minimum. Keep fixed bed/workbench groups intact.
		var base: Rect2 = bounds[room]
		var growth := Vector2(rng.randi_range(0,int(base.size.x * 0.15)), rng.randi_range(0,int(base.size.y * 0.15)))
		if Rooms.info(room).has("grow_left"):
			base = base.grow_side(SIDE_LEFT, growth.x)
		else:
			base.size += growth
		rooms[room] = base
	_wings(main,ends)
	var room_paths := {}
	for f in source.floors:
		if not rooms.has(f[4]): continue
		var room: String = f[4]
		var patch := Rect2(f[0], f[1], f[2], f[3])
		var a: Rect2 = bounds[room]
		var b: Rect2 = rooms[room]
		if is_equal_approx(patch.end.x,a.end.x): patch.size.x += b.end.x-a.end.x
		if is_equal_approx(patch.end.y,a.end.y): patch.size.y += b.end.y-a.end.y
		if is_equal_approx(patch.position.x,a.position.x): patch = patch.grow_side(SIDE_LEFT,a.position.x-b.position.x)
		patch.position += plan.shifts[room]
		_floor(patch,room)
	for f in plan.furnishings:
		_shift(f,plan.shifts[f[3]])
	for d in plan.doors:
		var room: String = d[3]
		# The exit gate is the only door without a room of its own.
		if not rooms.has(room):
			_exit(d)
			continue
		var base: Rect2 = bounds[room]
		var adjusted: Rect2 = rooms[room]
		var p := Vector2(d[0],d[1])
		var normal := Vector2.ZERO
		if d[2]:
			normal = Vector2.RIGHT if p.x > base.get_center().x else Vector2.LEFT
			p.x = adjusted.end.x if normal.x > 0 else adjusted.position.x
		else:
			normal = Vector2.DOWN if p.y > base.get_center().y else Vector2.UP
			p.y = adjusted.end.y if normal.y > 0 else adjusted.position.y
		p += plan.shifts[room]
		d[0] = p.x
		d[1] = p.y
		if room == Rooms.MONITOR: plan.monitoring.door = d
		if room in ends:
			_spur(room,p,normal,branches[room][0])
			continue
		var cell: Rect2 = cells[room]
		var axis := 0 if d[2] else 1
		var limit := cell.end[axis] if normal[axis]>0 else cell.position[axis]
		if d[2]: required[Vector2(limit,cell.position.y)] = true
		var street := _neck(p,normal,absf(limit-p[axis]))
		if room in PATROL_ROOMS:
			room_paths[room] = _room_circuit(p,street)
	for edge in sides:
		if required.has(edge[0]) or rng.randf()<0.33: _lane(edge[0],edge[1])
	_details()
	for i in PATROL_ROOMS.size():
		plan.circuits[i] = room_paths[PATROL_ROOMS[i]]
	_outline()
	# A dedicated stream keeps emplacement rolls independent of loot and patrols.
	rng.seed = run_seed ^ 0x54555252
	plan.turret_candidates = _turret_candidates()
	return plan

# Candidate coordinates are in plan units. Keep both flanks until the clearance pass.
func _turret_candidates() -> Array:
	var doors := []
	var corners := []
	var flanks := []
	var junctions := []
	for d in plan.doors:
		var room: String = d[3]
		if room == Rooms.START or branches.has(room): continue
		var p := Vector2(d[0],d[1])
		var normal: Vector2 = -plan.exit_direction
		if rooms.has(room):
			var delta: Vector2 = p - (rooms[room].get_center() + plan.shifts[room])
			normal = Vector2(signf(delta.x),0) if d[2] else Vector2(0,signf(delta.y))
		for side in [-1,1]:
			doors.append(p + normal * rng.randf_range(32,52) + normal.orthogonal() * side * 10)
	for path: Array in plan.branches.values():
		for i in range(1,path.size()-1):
			var bend: Vector2 = path[i]
			var incoming: Vector2 = path[i-1].direction_to(bend)
			var outgoing := bend.direction_to(path[i+1])
			if absf(incoming.dot(outgoing)) > 0.01: continue
			corners.append(bend - incoming * 2 + outgoing * rng.randf_range(6,24))
			corners.append(bend - outgoing * 2 - incoming * 6)
	for cover in plan.cover:
		var box := Rect2(cover[0],cover[1],cover[2],cover[3])
		var axis := Vector2.RIGHT if box.size.x > box.size.y else Vector2.DOWN
		for side in [-1,1]:
			flanks.append(box.get_center() + axis * side * rng.randf_range(30,46))
	for lane in lanes:
		for i in 2:
			var along: Vector2 = lane[i].direction_to(lane[1-i])
			junctions.append(lane[i] + along * rng.randf_range(26,62) + along.orthogonal() * rng.randf_range(-16,16))
	var groups := [doors,corners,flanks,junctions]
	for group in groups: shuffle(group)
	# Two draws per category allow a run to skip a type, or favour it.
	groups.append_array(groups.duplicate())
	shuffle(groups)
	return groups

# Each wing has an independent outline. Crossings join staggered levels through doglegs.
func _wings(main: Array, ends: Array) -> void:
	var gap := rng.randi_range(195,255)
	var dy := rng.randi_range(90,200)*(1 if rng.randi()%2 else -1)
	var west := _wing(Vector2(980,350),-1,main.slice(0,6),ends.slice(0,2))
	var east := _wing(Vector2(980+gap,350+dy),1,main.slice(6),ends.slice(2))
	# Each wing has its own row heights. Keep the middle aisle of a two-row wing intact.
	plan.support_split = Vector3((west[0].x+east[0].x)*0.5, _wing_split(west), _wing_split(east))
	for i in [0,-1]:
		var a: Vector2 = west[i]
		var b: Vector2 = east[i]
		if i==0:
			if dy>0 and rng.randi()%2: a = west[1]
			elif dy<0 and rng.randi()%2: b = east[1]
		var middle := a.x+gap*rng.randf_range(0.4,0.6)
		if absf(a.y-b.y)<65:
			# Avoid short double bends.
			var y := minf(a.y,b.y) if i<0 else maxf(a.y,b.y)
			_lane(Vector2(a.x,y),Vector2(b.x,y))
		else:
			var u := Vector2(middle,a.y)
			var v := Vector2(middle,b.y)
			_lane(a,u)
			_lane(u,v)
			_lane(v,b)
	plan.junction = west[0]

func _wing_split(levels: Array) -> float:
	if levels.size() == 3: return levels[1].y + HALF
	return (levels[1].y + levels[2].y) * 0.5

func _wing(origin: Vector2, side: int, names: Array, corners: Array) -> Array:
	var rows: Array = [[2,2,2],[3,3],[2,3,1],[1,3,2],[3,1,2],[2,1,3]][rng.randi_range(0,5)]
	var levels := [origin]
	var reaches := [0.0]
	var index := 0
	for j in rows.size():
		var count: int = rows[j]
		var height := 0
		for k in count: height = maxi(height,ceili(rooms[names[index+k]].size.y))
		var top: Vector2 = levels.back()
		var bottom := top+Vector2(0,height+rng.randi_range(103,140))
		levels.append(bottom)
		_lane(top,bottom)
		var x := origin.x
		for k in count:
			var name: String = names[index]
			index += 1
			var next := x+side*(ceilf(rooms[name].size.x)+rng.randi_range(102,141))
			var cell := Rect2(Vector2(x,top.y),Vector2(next-x,bottom.y-top.y)).abs()
			cells[name] = cell
			_place(name,cell.get_center()+Vector2(rng.randi_range(-9,9),rng.randi_range(-9,9)))
			x = next
			var edge := [Vector2(x,top.y),Vector2(x,bottom.y)]
			sides.append(edge)
			if k==count-1:
				exits.append([cell.get_center()+Vector2(side*cell.size.x*0.5,0),Vector2(side,0),edge])
		var reach := absf(x-origin.x)
		reaches[j] = maxf(reaches[j],reach)
		reaches.append(reach)
		if j==0 or j==rows.size()-1:
			var outward := Vector2.UP if j==0 else Vector2.DOWN
			var street := top if j==0 else bottom
			var room: String = corners[0 if j==0 else 1]
			_place(room,street+Vector2(side*maxf(124 if count==1 else 285,reach-rng.randi_range(123,158)),0)+outward*rng.randi_range(145,181))
			branches[room] = [street.y,side]
			var level := j if j==0 else j+1
			var center: Vector2 = rooms[room].get_center()+plan.shifts[room]
			reaches[level] = maxf(reaches[level],absf(center.x-origin.x)+139)
			if count>=2:
				exits.append([street+Vector2(side*rng.randi_range(76,97),0),outward,[]])
	for j in levels.size():
		_lane(levels[j],levels[j]+Vector2(reaches[j]*side,0))
	return levels

func _exit(d: Array) -> void:
	var option: Array = exits[rng.randi_range(0,exits.size()-1)]
	var direction: Vector2 = option[1]
	if not option[2].is_empty(): required[option[2][0]] = true
	var length := rng.randi_range(76,122)
	var gate: Vector2 = option[0]+direction*length
	plan.exit_direction = direction
	d[0] = gate.x
	d[1] = gate.y
	d[2] = direction.x!=0
	d[3] = Rooms.GATE
	var across := direction.orthogonal().abs()*NECK_HALF
	_floor(Rect2(gate-across,direction*43+across*2).abs(),Rooms.EXIT)
	_neck(gate,-direction,length)

func _place(room: String, center: Vector2) -> void:
	var base: Rect2 = bounds[room]
	var target: Rect2 = rooms[room]
	var offset := (center-target.get_center()).round()
	plan.shifts[room] = offset
	for option in plan.wall_layouts[room]:
		for spot in option:
			var delta := offset
			match int(spot[3]):
				1:
					if base.end.x-spot[1]<17: delta.x += target.end.x-base.end.x
				2:
					if base.end.y-spot[2]<17: delta.y += target.end.y-base.end.y
				3:
					if spot[1]-base.position.x<17: delta.x += target.position.x-base.position.x
			_shift(spot,delta)

func _shift(f: Array, offset: Vector2) -> void:
	f[1] += offset.x
	f[2] += offset.y

func _floor(rect: Rect2, room := HALL) -> void:
	plan.floors.append([snappedf(rect.position.x,0.1),snappedf(rect.position.y,0.1),snappedf(rect.size.x,0.1),snappedf(rect.size.y,0.1),room])

func _neck(p: Vector2, n: Vector2, length: float) -> Vector2:
	var across := n.orthogonal().abs()*NECK_HALF
	_floor(Rect2(p-across,n*length+across*2).abs())
	var street := p+n*length
	mouths.append(street)
	return street

# The open reader panel still covers the right edge. Keep both passes left of centre.
func _room_circuit(door: Vector2, street: Vector2) -> Array:
	return [street + Vector2(-70,5), street + Vector2(-70,-5), street + Vector2(-3,-5),
		door + Vector2(-3,-29), door + Vector2(-17,-42), door + Vector2(15,-42),
		door + Vector2(-1,-29), street + Vector2(-1,-5), street + Vector2(70,-5),
		street + Vector2(70,5)]

func _spur(room: String, p: Vector2, n: Vector2, street: float) -> void:
	var bend := p+n*rng.randi_range(49,56)
	var path := [p,bend]
	_neck(p,n,SPUR_NECK)
	if n.y:
		var side: int = branches[room][1]
		path.append(bend+Vector2(side*rng.randi_range(100,112),0))
	path.append(Vector2(path.back().x,street))
	for i in range(1,path.size()):
		var start: Vector2 = p+n*SPUR_NECK if i==1 else path[i-1]
		_floor(Rect2(start,path[i]-start).abs().grow(SPUR))
	mouths.append(path.back())
	plan.branches[room] = path

func _lane(a: Vector2, b: Vector2) -> void:
	if a.distance_to(b)>=150: lanes.append([a,b])
	mouths.append(a)
	mouths.append(b)
	_floor(Rect2(a,b-a).abs().grow(HALF))

func _details() -> void:
	shuffle(lanes)
	for edge in lanes:
		var a: Vector2 = edge[0]
		var b: Vector2 = edge[1]
		var t := a.direction_to(b)
		var n := t.orthogonal()
		if plan.circuits.size()<12:
			plan.circuits.append([a+t*10+n*5,b-t*10+n*5,b-t*10-n*5,a+t*10-n*5])
		for k in [0.5,0.29,0.71]:
			var mid := a.lerp(b,k)
			if mouths.any(func(pt): return mid.distance_to(pt)<52): continue
			if t.y and plan.crevices.size()<2:
				plan.crevices.append(mid+Vector2.RIGHT*HALF)
				break
			if plan.cover.size()<16:
				var size := t.abs()*30+n.abs()*13
				var pos := mid+n*(19 if rng.randi()%2 else -19)-size*0.5
				plan.cover.append([pos.x,pos.y,size.x,size.y])
			break
	for room: String in Rooms.with("crevice_y"):
		plan.crevices.push_front(Vector2(rooms[room].end.x,Rooms.info(room).crevice_y)+plan.shifts[room])

# Sweep both axes in tenths. Only the exterior of the union is solid, including at elbows.
func _outline() -> void:
	for axis in 2:
		var events := {}
		for f in plan.floors:
			var lo := roundi(f[axis]*10)
			var hi := roundi((f[axis]+f[axis+2])*10)
			var interval := Vector2i(roundi(f[1-axis]*10),roundi((f[1-axis]+f[3-axis])*10))
			events.get_or_add(lo,[]).append([interval,1])
			events.get_or_add(hi,[]).append([interval,-1])
		var coords := events.keys()
		coords.sort()
		var active := {}
		for coord in coords:
			var diff := {}
			for event in events[coord]:
				var span: Vector2i = event[0]
				diff[span.x] = diff.get(span.x,0)+event[1]
				diff[span.y] = diff.get(span.y,0)-event[1]
			var keys := active.keys()
			for key in diff:
				if not active.has(key): keys.append(key)
			keys.sort()
			var before := 0
			var after := 0
			var start := 0
			for k in keys:
				var prev := (before==0)!=(after==0)
				before += active.get(k,0)
				active[k] = active.get(k,0)+diff.get(k,0)
				after += active[k]
				if active[k]==0: active.erase(k)
				var edge := (before==0)!=(after==0)
				if edge and not prev: start = k
				if prev and not edge:
					plan.walls.append([coord*0.1,start*0.1,coord*0.1,k*0.1] if axis==0 else [start*0.1,coord*0.1,k*0.1,coord*0.1])
	# Each doorway touches a 48-wide landing. Leave the standard 32-wide opening.
	for d in plan.doors:
		for offset in [-24,16]:
			var x: float = d[0]
			var y: float = d[1]
			plan.walls.append([x,y+offset,x,y+offset+8] if d[2] else [x+offset,y,x+offset+8,y])
