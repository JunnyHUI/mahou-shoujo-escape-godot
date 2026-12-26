extends RefCounted

const FloorPlan := preload("res://search_floor.gd")
const Rooms := preload("res://factory/rooms.gd")
const Fixture := preload("res://search_fixture.gd")
# Authored in floor-plan units. Front edges face open floor to the south.
const SIZE := Vector2(32, 20)
static var SITES := _sites()

static func _sites() -> Dictionary:
	var sites := {}
	for room: String in Rooms.with("table"):
		var at: Array = Rooms.info(room).table
		sites[room] = Vector2(at[0], at[1])
	sites.make_read_only()
	return sites

static func roll(plan: Dictionary, run_seed: int, revision: int, scale: float) -> Dictionary:
	var rooms := {}
	var choices := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed ^ 0x5441424c
	for room: String in plan.wall_layouts:
		# Preserve the original rolls and order for stock, key IDs and legacy saves.
		var wanted: int = [1,2,2,3].pick_random()
		var options: Array = plan.wall_layouts[room]
		var sizes: Array = options.map(func(option): return option.size())
		while wanted > 1 and wanted not in sizes: wanted -= 1
		if wanted not in sizes: wanted = sizes.min()
		var layout: Array = options.filter(func(option): return option.size() == wanted).pick_random()
		rooms[room] = layout
		if revision < 5 or not SITES.has(room): continue
		var site: Vector2 = SITES[room] + plan.get("shifts",{}).get(room,Vector2.ZERO)
		var area := Rect2(site - SIZE * 0.5, SIZE)
		var candidates := []
		for i in layout.size():
			if layout[i][0] not in ["toolbox", "crate"]: continue
			if _clear(layout, i, area, scale): candidates.append(i)
		if not candidates.is_empty():
			choices[room] = candidates[rng.randi_range(0, candidates.size() - 1)]
	var available := choices.keys()
	for n in mini(rng.randi_range(3, 4), available.size()):
		var room: String = available.pop_at(rng.randi_range(0, available.size() - 1))
		# Never mutate the plan shared by later runs.
		var layout: Array = rooms[room].duplicate()
		var index: int = choices[room]
		var center: Vector2 = SITES[room] + plan.get("shifts",{}).get(room,Vector2.ZERO)
		layout[index] = [layout[index][0], center.x, center.y, 0, true]
		rooms[room] = layout
	return rooms

static func _clear(layout: Array, moving: int, area: Rect2, scale: float) -> bool:
	# Leave space for walking on all sides and backing up with a drawer open.
	var lane := area.grow(14).grow_side(SIDE_BOTTOM, 6)
	for i in layout.size():
		if i == moving: continue
		var spot: Array = layout[i]
		var size: Vector2 = Fixture.SOLIDS[spot[0]] * 40.0 * scale / FloorPlan.PLAN_SCALE
		if int(spot[3]) % 2: size = Vector2(size.y, size.x)
		if lane.intersects(Rect2(Vector2(spot[1], spot[2]) - size * 0.5, size)): return false
	return true
