extends Resource

const Binding := preload("res://player/restraint.gd")
enum Rarity { COMMON = 1, UNCOMMON, RARE }
const RECORDING_LIMIT := 3
const SHARD_LIMIT := 3
var is_shard := false
enum Category { DOCUMENT, RECORDING, TOOL, KEY }
const RARITY_NAMES := ["", "普通", "罕见", "稀有"]
const CATEGORY_NAMES := ["资料", "音像", "道具", "钥匙"]
enum Height { LOW = 1, MEDIUM = 2, HIGH = 4 }
const HEIGHT_NAMES := {Height.HIGH: "高", Height.MEDIUM: "中", Height.LOW: "低"}

@export var is_needle := false
@export var is_garter := false
enum Relic { NONE, ORB, DAGGER }
var relic := Relic.NONE
@export var display_name: String
@export var icon: Texture2D
@export var inspect_model: PackedScene
@export var inspection_note: String
@export var display_upright := false
@export var pixel_inspection := false
@export var exposed_blade_length := 0.0
@export var installable := true
@export var use_time_factor := 1.0
@export var maximum_uses := 1
@export var reusable := false
@export var key_for: StringName = &""
@export var use_method := Binding.Method.CUT
@export var effect_fraction := 0.0
# Recording stacks share a rarity. Each member keeps its own skill.
@export var rarity := Rarity.COMMON
@export var tier := 1
@export var recording_id: StringName
var stock_rooms: Array = []
var supply_id: StringName
@export var document_id: StringName
@export var quantity := 1
# Preserve source identities when custody restocks the original containers.
var stack_members: Array[Resource] = []

func category() -> Category:
	if document_id: return Category.DOCUMENT
	if recording_id: return Category.RECORDING
	if use_method == Binding.Method.KEY: return Category.KEY
	return Category.TOOL

func category_label() -> String:
	return CATEGORY_NAMES[category()]

func rarity_label() -> String:
	return RARITY_NAMES[rarity]

func stackable() -> bool:
	return is_shard or document_id != &"" or recording_id != &""

func stack_items() -> Array:
	return [self] + stack_members

func documents() -> Array:
	return stack_items() if document_id else []

func mixed_stack() -> bool:
	for file in stack_members:
		if file.document_id != document_id or file.recording_id != recording_id:
			return true
	return false

func stack_name() -> String:
	if not mixed_stack(): return display_name
	return "录像带" if recording_id else "资料"

func inventory_label() -> String:
	return "%s ×%d" % [stack_name(), quantity] if stackable() else display_name

func stack_summary() -> String:
	if not mixed_stack():
		return ""
	var counts := {}
	var types := {}
	for file in stack_items():
		var id: StringName = file.recording_id if recording_id else file.document_id
		types[id] = file
		counts[id] = counts.get(id, 0) + 1
	var lines := PackedStringArray()
	for id in types:
		var file = types[id]
		lines.append("%s ×%d　%s" % [file.display_name, counts[id], file.rarity_label()])
	return "\n".join(lines)

var uses_spent := 0
var remaining_uses: int:
	get: return maximum_uses - uses_spent
var height: int = Height.LOW

func usable() -> bool:
	return remaining_uses > 0 and (is_needle or effect_fraction > 0.0 or use_method in [Binding.Method.KEY, Binding.Method.PICK])

static func is_room_code(code: StringName) -> bool:
	return String(code).begins_with("room_") or String(code).begins_with("access_") or String(code).begins_with("pin_")

func is_vault_card() -> bool:
	return String(key_for).begins_with("pin_")

func is_room_key() -> bool:
	return is_room_code(key_for)

func opens_lock(lock_kind: StringName) -> bool:
	if String(lock_kind).begins_with("pin_"): return false
	if String(lock_kind).begins_with("access_"):
		return usable() and use_method == Binding.Method.KEY and key_for == lock_kind
	return usable() and lock_kind != &"" and use_method in [Binding.Method.KEY, Binding.Method.PICK] and (key_for == &"" or key_for == lock_kind)

func can_use_on(binding: Binding, point: StringName = &"") -> bool:
	if binding and binding.kind == Binding.Kind.LATEX_SUIT_II:
		if point not in Binding.SUIT_HANDS: return false
		return usable() and (not binding.leaking if is_needle else use_method == Binding.Method.CUT and binding.leaking)
	if is_needle: return false
	if use_method in [Binding.Method.KEY, Binding.Method.PICK]:
		return binding.locked_at(point) and opens_lock(binding.lock_kind)
	return usable() and binding.allows(use_method)

func use_once() -> float:
	if not usable():
		return 0.0
	if is_shard and quantity > 1:
		stack_members.pop_back()
		quantity -= 1
	elif not reusable:
		uses_spent += 1
	return effect_fraction

func wear_label() -> String:
	return "∞" if reusable else "%d/%d" % [remaining_uses, maximum_uses]

func height_label() -> String:
	return format_heights(height)

static func format_heights(heights: int) -> String:
	var labels := PackedStringArray()
	for level: int in HEIGHT_NAMES:
		if heights & level:
			labels.append(HEIGHT_NAMES[level])
	return "、".join(labels)

func description() -> String:
	if relic: return display_name + " · 稀有\n" + inspection_note
	if is_garter: return display_name + " · 罕见\n" + inspection_note
	if stackable():
		var summary := stack_summary()
		return "%s　高度 %s" % [inventory_label(), height_label()] + ("\n" + summary if summary else "")
	return "%s　高度 %s　耐久 %s" % [display_name, height_label(), wear_label()]
