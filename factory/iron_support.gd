extends RefCounted

# Only the two mobile patrol kinds share places alongside Iron.
const Patrol := preload("res://factory/patrol.gd")
const RADIUS := 5.0 * Patrol.UNITS_PER_METRE
const STANDOFF := 96.0
const REFILL := 8.0
const GRACE := 1.5
var encounter: Node
var fighters := []
var delays := []
var grace := 0.0
var capacity: int:
	get: return 2 if encounter.alert.value>=70 else 1

func _init(owner: Node) -> void:
	encounter = owner

func _engaged() -> bool:
	var boss = encounter.iron_unit
	return is_instance_valid(boss) and encounter._chasing_actor(boss) and encounter.can_engage() and not encounter._carrier

func _local(unit, targeting_player := false) -> bool:
	return not unit.iron and unit.kind!=unit.Kind.TURRET and not encounter.on_assignment(unit) and (targeting_player or not unit.pursuing_decoy) and unit.mode!=unit.Mode.ESCORT and unit.global_position.distance_squared_to(encounter.iron_unit.global_position)<=RADIUS*RADIUS

func advance(delta: float) -> void:
	grace = 0.0 if grace<=delta+.000001 else grace-delta
	for i in range(delays.size()-1,-1,-1):
		delays[i] -= delta
		if delays[i]<=.000001: delays.remove_at(i)
	refresh()

func refresh() -> void:
	if not _engaged():
		fighters.clear()
		return
	# Keep established fights stable even when another patrol gets closer.
	for i in range(fighters.size()-1,-1,-1):
		var unit = fighters[i]
		if not is_instance_valid(unit) or unit.is_queued_for_deletion() or not encounter._chasing_actor(unit) or not _local(unit):
			fighters.remove_at(i)
	while not fighters.is_empty() and fighters.size()+delays.size()>capacity:
		fighters.pop_back()
	for unit in encounter.units:
		if fighters.size()+delays.size()>=capacity: break
		if not unit.is_queued_for_deletion() and encounter._chasing_actor(unit): join(unit)

func join(unit) -> void:
	if _engaged() and _local(unit) and fighters.size()+delays.size()<capacity and unit not in fighters:
		fighters.append(unit)

func disabled(unit) -> void:
	if unit in fighters:
		fighters.erase(unit)
		if _engaged() and _local(unit): delays.append(REFILL)

func waiting(unit, targeting_player := false) -> bool:
	return not unit.direct_chase and _engaged() and _local(unit,targeting_player) and unit not in fighters and fighters.size()+delays.size()>=capacity

func hold_special(unit) -> bool:
	if unit.iron: return false
	if grace>0: return true
	if not _engaged() or not _local(unit): return false
	return waiting(unit) or encounter.iron_unit.controlling()

func snapshot(units: Array) -> Dictionary:
	var indices := []
	for unit in fighters:
		var index := units.find(unit)
		if index>=0: indices.append(index)
	return {"fighters":indices,"delays":delays.duplicate(),"grace":grace}

static func valid(row: Variant, units: Array) -> bool:
	if not row is Dictionary or not row.get("fighters") is Array or not row.get("delays") is Array: return false
	if row.fighters.size()+row.delays.size()>2: return false
	if not row.get("grace") is float or not (row.grace>=0 and row.grace<=GRACE): return false
	for time in row.delays:
		if not time is float or not (time>0 and time<=REFILL): return false
	for index in row.fighters:
		if not index is int or index<0 or index>=units.size() or row.fighters.count(index)!=1: return false
		if not units[index] is Dictionary or units[index].has("iron"): return false
	return true

func restore(row: Dictionary, units: Array) -> void:
	fighters.clear()
	for index in row.fighters: fighters.append(units[index])
	delays = row.delays.duplicate()
	grace = row.grace
