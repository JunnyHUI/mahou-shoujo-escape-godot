extends RefCounted

# Reads the JSON tables. Everything returned is read-only; duplicate before editing.
const LATEST := 0x7fffffff

static func read(path: String) -> Dictionary:
	var table = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not table is Dictionary:
		push_error("Missing or invalid table: " + path)
		table = {}
	return _settle(table)

# A value may be written as {"1": a, "23": b}: a from revision 1, b from revision 23.
# Returns null before the first listed revision. Without a revision, returns the newest value.
static func at(value, revision := LATEST) -> Variant:
	if not _versioned(value): return value
	var result = null
	for key: String in value:
		if key.to_int() <= revision: result = value[key]
	return result

static func _versioned(value) -> bool:
	return value is Dictionary and not value.is_empty() and value.keys().all(func(key): return key.is_valid_int())

# JSON numbers arrive as floats. Whole ones become integers here, once.
static func _settle(value) -> Variant:
	if value is float and value == floorf(value): return int(value)
	if value is Array:
		value = value.map(_settle)
		value.make_read_only()
	elif value is Dictionary:
		for key in value: value[key] = _settle(value[key])
		value.make_read_only()
	return value
