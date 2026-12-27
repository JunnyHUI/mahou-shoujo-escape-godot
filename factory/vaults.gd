extends RefCounted

const Item := preload("res://items/item.gd")
const Rooms := preload("res://factory/rooms.gd")
# The online branch compares its layout with this.
const REVISION := 15
# Room order matches the two carrier kinds, drone then box.
static var ROOMS := Rooms.with("vault")
static var SITES := _sites()

static func _sites() -> Array:
	var sites := ROOMS.map(_site)
	sites.make_read_only()
	return sites

static func _site(room: String) -> Vector3:
	var spot: Array = Rooms.info(room).vault
	return Vector3(spot[0], spot[1], spot[2])

static func code(run_seed: int, room: String) -> String:
	var first := hash([run_seed, "monitor"]) % 10000
	if room == ROOMS[0]: return "%04d" % first
	# Draw from the other 9999 values, keeping leading zeroes.
	var second := hash([run_seed, "archives"]) % 9999
	return "%04d" % (second + int(second >= first))

# Avoid both previous codes, including a swap between the two rooms.
static func next_seed(previous: int) -> int:
	var expired := [code(previous, ROOMS[0]), code(previous, ROOMS[1])]
	var candidate := hash([previous, "vaults"])
	while code(candidate, ROOMS[0]) in expired or code(candidate, ROOMS[1]) in expired:
		candidate += 1
	return candidate

static func card(room: String, run_seed: int = -1, returned := {}) -> Item:
	var key := StringName("pin_" + room)
	var item: Item = returned.get(key)
	if not item:
		item = preload("res://items/exit_keycard.tres").duplicate()
		item.display_name = room + "密码卡"
		item.icon = preload("res://items/vault_card.svg")
		item.key_for = key
		item.inspect_model = preload("res://items/models/gear/vault_monitor.glb") if room == ROOMS[0] else preload("res://items/models/gear/vault_archive.glb")
		item.maximum_uses = 0
		item.reusable = true
	item.inspection_note = room + "电子保险箱"
	if run_seed != -1: item.inspection_note += "　" + code(run_seed, room)
	return item
