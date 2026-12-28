extends RefCounted

# Reads the JSON tables. Everything returned is read-only; duplicate before editing.

static func read(path: String) -> Dictionary:
	var table = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not table is Dictionary:
		push_error("Missing or invalid table: " + path)
		table = {}
	return _settle(table)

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
