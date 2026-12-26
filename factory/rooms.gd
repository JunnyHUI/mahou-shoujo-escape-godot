extends RefCounted

# The game reads rooms.json only here. Room names double as save keys, so never rename them.
# Lists keep file order, which feeds seeded draws. Returned values are read-only.
const TableData := preload("res://factory/table_data.gd")
# Passages and the gate are not rooms.
const HALL := "环廊"
const GATE := "基地大门"
const EXIT := "出口"

static var _table := TableData.read("res://factory/rooms.json")
static var START := _with_role("start")
static var MONITOR := _with_role("monitor")
static var ARCHIVE := _with_role("archive")

# Fields of a room, empty for anything else.
static func info(room: String) -> Dictionary:
	return _table.get(room, {})

# Rooms that have the field.
static func with(field: String) -> Array:
	var rooms := _table.keys().filter(func(room): return _table[room].has(field))
	rooms.make_read_only()
	return rooms

# Gate name to floor name and back. Other names pass through.
static func behind(gate: String) -> String:
	return EXIT if gate == GATE else gate

static func gate_of(area: String) -> String:
	return GATE if area == EXIT else area

static func _with_role(role: String) -> String:
	for room: String in _table:
		if _table[room].get("role") == role: return room
	push_error("No room with role " + role)
	return ""

