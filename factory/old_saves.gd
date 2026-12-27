extends RefCounted

# Only for saves written by 0.04. They carry no scene seed and no list of their stock, so loading one
# replays the box rolls from its seed. That gives the saved items back only while the tables those rolls read are as
# 0.04 shipped them. Once they are not, the save is refused and its file is left alone.
const Catalog := preload("res://items/catalog.gd")
const Rooms := preload("res://factory/rooms.gd")
const Skills := preload("res://player/skills.gd")
# Fingerprint of those tables as 0.04 shipped them. 0.04 drew evenly, which the table writes as weight 1000 on every
# tool, paper and star pool item; no other row has a weight.
const TABLES_004 := "e24cd5fbba921f3da9303e37d7e22e675bc7ece13a53dc3f69dc5b4ed2162bdd"

# Worked out once; null until then.
static var _readable: Variant = null

static func readable() -> bool:
	if _readable == null: _readable = _tables().sha256_text() == TABLES_004
	return _readable

# The tables populate() reads, in file order: bands, both odds rows and the extra drop rows, every item's id/kind/
# rarity/weight/share/once, every room's role/stock/tools/papers/no_card, and the recording lists in player/skills.gd.
# Names, notes, uses, effect, time, base, art and star_pool are not read by the replay, so tuning them leaves
# old saves readable.
# The wording of these lines is part of the fingerprint: changing it, even without changing the values, refuses
# every 0.04 save without a scene seed. To change it, recompute TABLES_004 on the tables of cf29093.
static func _tables() -> String:
	var lines := PackedStringArray()
	var chances: Dictionary = Catalog._table.get("chances", {})
	var bands: Dictionary = chances.get("bands", {})
	lines.append("bands %s %s %s %s" % [bands.get("tape"), bands.get("paper"), bands.get("general"), bands.get("tool")])
	for row_name in ["rarity", "placement"]:
		for row in chances.get(row_name, []): lines.append("%s %s" % [row_name, str(row)])
	for row in Catalog.COMMON_MEDIA: lines.append("media %s" % str(row))
	for id: StringName in Catalog._rows:
		var row: Dictionary = Catalog._rows[id]
		# A field the row does not write is read as "none": weight prints "-", share 0 and once false.
		lines.append("item %s %s %s %s %s %s" % [id, row.get("kind", ""), row.get("rarity", 0),
			row.get("weight", "-"), row.get("share", 0), row.get("once", false)])
	for room: String in Rooms._table:
		var info := Rooms.info(room)
		# A missing stock field keeps the room out of ROOM_STOCK, which is not the same as a zero stock.
		var stock = info.get("stock")
		var kept := "stock -"
		if stock is Dictionary: kept = "stock %s %s %s" % [stock.get("tape"), stock.get("paper"), stock.get("tool")]
		lines.append("room %s %s %s tools %s papers %s no_card %s" % [room, info.get("role", ""), kept,
			str(info.get("tools", [])), str(info.get("papers", [])), info.has("no_card")])
	# Tapes are picked from these by position, so order counts too.
	lines.append("common %s" % str(Skills.COMMON))
	lines.append("uncommon %s" % str(Skills.UNCOMMON))
	lines.append("rare %s" % str(Skills.RARE))
	return "\n".join(lines)

# Their scenery continued the stream that had just stocked the boxes. Return the seed that puts the shared
# generator at that point, so the run can be saved again with a scene seed.
static func continued_seed(run_seed: int) -> int:
	var next := [randi(), randi(), randi(), randi()]
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	for i in 1000000:
		var state := rng.state
		if rng.randi() != next[0]: continue
		var resume := rng.state
		if next.slice(1).all(func(value): return rng.randi() == value): return _seed_for(state)
		rng.state = resume
	push_error("Lost the random stream of an old save")
	return run_seed

# Seeding maps a seed to state = seed * step + origin, modulo 2^64. Invert it.
static func _seed_for(state: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = 0
	var origin := rng.state
	rng.seed = 1
	var step := rng.state - origin
	var inverse := step
	for i in 5: inverse *= 2 - step * inverse
	return (state - origin) * inverse
