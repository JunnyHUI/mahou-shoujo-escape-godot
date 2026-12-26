extends RefCounted

# The only reader of rooms.json. Room names double as save keys, so never rename them.
# Lists keep file order, which feeds seeded draws. Returned values are read-only.
const TableData := preload("res://factory/table_data.gd")
# Passages and gates are not rooms. OLD_* belong to the fixed layout of early saves.
const HALL := "环廊"
const GATE := "基地大门"
const EXIT := "出口"
const OLD_GATE := "东侧大门"
const OLD_EXIT := "东侧出口"
# Gate name to the name of the floor behind it.
const GATES := {OLD_GATE: OLD_EXIT, GATE: EXIT}

static var _table := TableData.read("res://factory/rooms.json")
static var _latest := _resolve(TableData.LATEST)
static var START := _with_role("start")
static var MONITOR := _with_role("monitor")
static var ARCHIVE := _with_role("archive")

static func names() -> Array:
	return _latest.keys()

# Fields of a room, empty for anything else. Pass a layout revision to rebuild an older world.
static func info(room: String, revision := TableData.LATEST) -> Dictionary:
	if revision == TableData.LATEST: return _latest.get(room, {})
	return _fields(_table.get(room, {}), revision)

static func with(field: String) -> Array:
	var rooms := names().filter(func(room): return _latest[room].has(field))
	rooms.make_read_only()
	return rooms

# Gate name to floor name and back. Other names pass through.
static func behind(gate: String) -> String:
	return GATES.get(gate, gate)

static func gate_of(area: String) -> String:
	var gate = GATES.find_key(area)
	return gate if gate else area

static func _with_role(role: String) -> String:
	for room: String in _latest:
		if _latest[room].get("role") == role: return room
	push_error("No room with role " + role)
	return ""

static func _resolve(revision: int) -> Dictionary:
	var rooms := {}
	for room: String in _table: rooms[room] = _fields(_table[room], revision)
	rooms.make_read_only()
	return rooms

static func _fields(source: Dictionary, revision: int) -> Dictionary:
	var fields := {}
	for field: String in source:
		var value = TableData.at(source[field], revision)
		if value != null: fields[field] = value
	fields.make_read_only()
	return fields
