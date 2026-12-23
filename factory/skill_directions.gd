extends RefCounted

const COLORS := [Color("#8edaff"),Color("#ff938b"),Color("#ffda87")]
var targets := {}
var enemy_until := 0.0
# Perception already redraws on scan and camera or player movement.
var _last_positions: Dictionary[int, Vector2] = {}

func _pool(stage, index: int) -> Array:
	match index:
		0: return stage.mana_springs
		1: return stage.get_node("PatrolEncounter").units
		_: return stage.containers

func _eligible(stage, index: int, node) -> bool:
	if not is_instance_valid(node) or node.is_queued_for_deletion(): return false
	if index == 1: return node.health > 0 and node.down_left <= 0 and stage.run_seconds < enemy_until
	if stage.perception.known.has(node): return false
	return node.remaining > 0 if index == 0 else node.kind == "safe" and not node.searched

func scan(stage) -> void:
	targets.clear()
	_last_positions.clear()
	var rank: int = stage.player.build.skill(&"sense")
	if not rank: return
	enemy_until = stage.run_seconds + 10.0
	var origin: Vector2 = stage.player.global_position
	for i in rank:
		var best := INF
		for node in _pool(stage,i):
			if not _eligible(stage,i,node): continue
			var distance := origin.distance_squared_to(node.global_position)
			if distance >= best or stage.perception.sight.can_see(node.global_position,false,true): continue
			targets[i] = node
			best = distance

func update(stage) -> bool:
	if targets.is_empty(): return false
	var changed := false
	for i in COLORS.size():
		if not targets.has(i): continue
		var node = targets[i]
		if not _eligible(stage,i,node):
			targets.erase(i)
			_last_positions.erase(i)
			changed = true
		elif _last_positions.get(i) != node.global_position:
			_last_positions[i] = node.global_position
			changed = true
	return changed

func save(stage) -> Dictionary:
	var data := {}
	for i in targets:
		if not _eligible(stage,i,targets[i]): continue
		data[i] = _pool(stage,i).find(targets[i])
	if data.has(1): data["until"] = enemy_until
	return data

func restore(stage, data: Dictionary) -> void:
	enemy_until = data.get("until",0.0)
	for i in stage.player.build.skill(&"sense"):
		if not data.has(i): continue
		var pool := _pool(stage,i)
		if data[i] is int and data[i]>=0 and data[i]<pool.size(): targets[i]=pool[data[i]]

func draw(stage, canvas: Transform2D, layer: Node2D) -> void:
	var center: Vector2 = canvas * stage.player.global_position
	for i in targets:
		var node = targets[i]
		if not is_instance_valid(node): continue
		var direction := center.direction_to(canvas * node.global_position)
		var side := direction.orthogonal()
		var at: Vector2 = center + direction * (62.0 + 29.0*i)
		var ink: Color = COLORS[i]
		var rim := Color("#11172fed")
		layer.draw_circle(at,12,rim,true,-1,true)
		layer.draw_arc(at,11,0,TAU,24,ink,1.4,true)
		var tip := at + direction*20
		var points := PackedVector2Array([at+direction*12+side*6,tip,at+direction*12-side*6])
		layer.draw_polyline(points,rim,6,true)
		layer.draw_polyline(points,ink,3,true)
		match i:
			0:
				layer.draw_arc(at,6,0,5,18,ink,2,true)
				layer.draw_arc(at,2.5,PI,8,12,ink,2,true)
			1:
				layer.draw_line(at-Vector2(0,6),at+Vector2(0,1),ink,3,true)
				layer.draw_circle(at+Vector2(0,5),1.6,ink)
			2:
				layer.draw_rect(Rect2(at-Vector2(6,5),Vector2(12,10)),ink,false,1.5)
				layer.draw_circle(at,2,ink)
