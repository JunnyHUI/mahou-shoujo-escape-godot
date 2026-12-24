extends RefCounted

const SlideDoor := preload("res://factory/door.gd")
const HingedDoor := preload("res://factory/hinged_door.gd")

# Each front is clipped to one zone. AI and ring rendering use the same snapshot.
class Front:
	var zone: String
	var center: Vector2
	var radius: float
	var travelled: float
	var regions: Array[Rect2] = []

	func _init(room: String, at: Vector2, remaining: float, distance: float) -> void:
		zone = room
		center = at
		radius = remaining
		travelled = distance

	func contains(point: Vector2) -> bool:
		if center.distance_squared_to(point) > radius * radius: return false
		for region in regions:
			if region.has_point(point): return true
		return false

var _rooms: Dictionary[String, Array] = {}
var _links: Dictionary[String, Dictionary] = {}

func _init(floor_plan, doors: Array) -> void:
	var patches: Array[Dictionary] = floor_plan.patches
	# Match location_at: the last patch owns the overlap, including door recesses.
	var covered: Array[Rect2] = []
	for i in range(patches.size() - 1, -1, -1):
		var patch := patches[i]
		var pieces: Array[Rect2] = [patch.area]
		for other in covered:
			if not other.intersects(patch.area):
				continue
			var remaining: Array[Rect2] = []
			for piece in pieces:
				_subtract(piece, other, remaining)
			pieces = remaining
		covered.append(patch.area)
		_rooms.get_or_add(patch.name, []).append_array(pieces)
	# Door frames are fixed. Sample the two sides once, but read the leaf on each sound.
	for door in doors:
		if not (door is SlideDoor or door is HingedDoor): continue
		var a: String = floor_plan.location_at(door.to_global(Vector2(0, -12)))
		var b: String = floor_plan.location_at(door.to_global(Vector2(0, 12)))
		if a == b or a.is_empty() or b.is_empty(): continue
		_links.get_or_add(a, {})[door] = b
		_links.get_or_add(b, {})[door] = a

static func _subtract(area: Rect2, other: Rect2, result: Array[Rect2]) -> void:
	var cut := area.intersection(other)
	if not cut.has_area():
		result.append(area)
		return
	if area.position.y < cut.position.y:
		result.append(Rect2(area.position.x, area.position.y, area.size.x, cut.position.y - area.position.y))
	if area.end.y > cut.end.y:
		result.append(Rect2(area.position.x, cut.end.y, area.size.x, area.end.y - cut.end.y))
	if area.position.x < cut.position.x:
		result.append(Rect2(area.position.x, cut.position.y, cut.position.x - area.position.x, cut.size.y))
	if area.end.x > cut.end.x:
		result.append(Rect2(cut.end.x, cut.position.y, area.end.x - cut.end.x, cut.size.y))

func regions(room: String) -> Array:
	return _rooms.get(room, [])

static func opening(door: Node2D) -> float:
	if door.breached: return 1.0
	if door.is_closed(): return 0.0
	if door is HingedDoor:
		return clampf(absf(door.angle) / (PI * 0.5), 0.0, 1.0)
	return clampf(door.slide / SlideDoor.TRAVEL, 0.0, 1.0)

func propagate(room: String, origin: Vector2, radius: float) -> Array[Front]:
	var fronts: Array[Front] = []
	var pending := {null: Front.new(room, origin, radius, 0.0)}
	var crossed := {}
	# Propagate the strongest arrival first. Any later path through the same
	# doorway can only have less range, even in a room with several exits.
	while not pending.is_empty():
		var next: Node2D
		for key in pending:
			if not next or pending[key].radius > pending[next].radius: next = key
		var front: Front = pending[next]
		pending.erase(next)
		crossed[next] = true
		var extent := Vector2.ONE * front.radius
		var bounds := Rect2(front.center - extent, extent * 2.0).grow(0.01)
		for area: Rect2 in regions(front.zone):
			if area.intersects(bounds): front.regions.append(area.intersection(bounds))
		fronts.append(front)
		var links: Dictionary = _links.get(front.zone, {})
		for door: Node2D in links:
			if crossed.has(door) or links[door] == room: continue
			var distance := front.center.distance_to(door.global_position)
			if distance >= front.radius: continue
			var remaining := (front.radius - distance) * opening(door)
			if remaining <= 0.0 or (pending.has(door) and pending[door].radius >= remaining): continue
			pending[door] = Front.new(links[door], door.global_position, remaining, front.travelled + distance)
	return fronts
