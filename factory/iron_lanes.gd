extends RefCounted

const Layout := preload("res://factory/random_layout.gd")
const LAYER := 1 << 26
var regions: Array[Rect2] = []
var edges := {}
var half_width := 0.0
var exits: Array[Vector2] = []
var barrier := StaticBody2D.new()

func bind(stage) -> void:
	var floor_map = stage.get_node("Floor")
	var plan: Dictionary = floor_map.active_plan
	var scale: float = floor_map.PLAN_SCALE
	half_width = Layout.SPUR*scale
	barrier.collision_layer = LAYER
	barrier.collision_mask = 0
	stage.add_child(barrier)
	for room in plan.get("branches",{}):
		var path: Array = plan.branches[room]
		var road: Vector2 = floor_map.world(path[-1].x,path[-1].y)
		var inward: Vector2 = path[-1].direction_to(path[-2])
		var edge := road + inward * Layout.HALF * scale
		edges[road] = edge
		# End precisely at the main lane. Only the heavy chassis sees this layer.
		var crossbar := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = inward.abs() + inward.orthogonal().abs() * (2 * Layout.SPUR * scale + 1)
		crossbar.shape = shape
		crossbar.position = edge + inward * .5
		barrier.add_child(crossbar)
		var door: Vector2 = floor_map.world(path[0].x,path[0].y)
		var normal: Vector2 = path[0].direction_to(path[1])
		var neck := normal.orthogonal().abs()*Layout.NECK_HALF*scale
		regions.append(Rect2(door-neck,normal*Layout.SPUR_NECK*scale+2*neck).abs())
		exits.append(road)
		for i in range(1,path.size()):
			var a: Vector2 = door+normal*Layout.SPUR_NECK*scale if i==1 else floor_map.world(path[i-1].x,path[i-1].y)
			var b: Vector2 = floor_map.world(path[i].x,path[i].y)
			var r := Rect2(a,b-a).abs().grow(Layout.SPUR*scale)
			if i == path.size()-1:
				var across := inward.orthogonal().abs() * Layout.SPUR * scale
				r = Rect2(edge - across,(a-edge) + inward * Layout.SPUR * scale + 2 * across).abs()
			regions.append(r)
			exits.append(road)
		for f in plan.floors:
			if f[4] == room:
				regions.append(Rect2(floor_map.world(f[0],f[1]),Vector2(f[2],f[3])*scale))
				exits.append(road)

func mouth(point: Vector2) -> Vector2:
	for i in regions.size():
		if regions[i].has_point(point): return exits[i]
	return Vector2.INF

func redirect(point: Vector2) -> Vector2:
	var road := mouth(point)
	return road if road.is_finite() else point

func depth_outside(road: Vector2, point: Vector2) -> float:
	var edge: Vector2 = edges[road]
	return (point-edge).dot(edge.direction_to(road))

func at_entrance(road: Vector2, point: Vector2) -> bool:
	var edge: Vector2 = edges[road]
	var across := edge.direction_to(road).orthogonal()
	return depth_outside(road,point) <= 20 and absf((point-edge).dot(across)) <= half_width+12

# Pick a clear retreat along the main corridor without crossing the mouth.
func watch_position(unit, road: Vector2) -> Vector2:
	var edge: Vector2 = edges[road]
	var along := edge.direction_to(road).orthogonal()
	var origin: Vector2 = unit.global_position
	if along.dot(origin-road)<0: along = -along
	var grid = unit.encounter.grid_for(unit)
	for length in [48,36,24]:
		for side in [1,-1]:
			var point := origin.lerp(road,.3) + along * float(side*length)
			if point.distance_to(edge) < origin.distance_to(edge)+10: continue
			if grid.can_stand(point) and grid.clear_between(origin,point) and unit.sight.room.clear_between(point,edge,unit.eye_height):
				return point
	return origin
