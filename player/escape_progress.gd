extends RefCounted

const Skills := preload("res://player/skills.gd")
const Inventory := preload("res://player/inventory.gd")
const Pool := preload("res://player/star_pool.gd")
const INITIAL := 12
const ATTRIBUTE_CAP := 10
const MAXIMUM := 3 * ATTRIBUTE_CAP + Skills.MAX_EXTRA
const ESCAPE_XP := 1
# Store hundredths, so even a single low-tier file keeps its full alert bonus.
const PER_LEVEL := 1000
# Count only permanent purchases. Exchanged points can be refunded.
const MAX_LEVEL := 1 + MAXIMUM - INITIAL
const LIMIT := (MAX_LEVEL - 1) * PER_LEVEL
# Shared by permanent progress, talents and run slots. Keep across compatible releases.
const PROFILE_PREFIX := "user://g2_"
static var storage_path := PROFILE_PREFIX + "escape_progress.cfg"
var credit := 0
var run_id := ""
var _awards := {}
var tapes := {}
var _tape_awards := {}
var archive := Pool.initial()
var readable := true

func skill_level(id: StringName) -> int:
	return Skills.level(tapes.get(id,0),id)

func gains(carried: Dictionary) -> Dictionary:
	var prior: Dictionary = _tape_awards.get(run_id,{})
	var result := {}
	for id in carried:
		var count: int = carried[id] - prior.get(id,0)
		if count > 0: result[id] = count
	return result

# All slots from one run share the highest payout already credited.
func unclaimed(amount: int) -> int:
	return maxi(0, amount - _awards.get(run_id, 0))

var level: int:
	get: return level_at(credit)
var budget: int:
	get: return capacity(credit)

class Cargo:
	var recordings := {}
	var supplies := {}
	var tiers := [0, 0, 0]
	var count := 0
	var score := 0
	var held_card := false
	var stored_card := false
	var thigh_card := false

	func _init(inventory: Inventory, exit_code: StringName) -> void:
		var hands := Inventory.Slot.size()
		for i in hands + inventory.pockets.size() + inventory.thighs.size():
			var item := inventory.drag_item(i)
			if not item: continue
			if item.key_for == exit_code:
				if i < hands: held_card = true
				elif Inventory.is_thigh(i): thigh_card = true
				else: stored_card = true
			if item.supply_id and item.remaining_uses > 0:
				var key := Pool.stock_key(item.supply_id,item.uses_spent)
				supplies[key] = supplies.get(key,0) + 1
			if item.recording_id:
				for tape in item.stack_items():
					if Skills.NAMES.has(tape.recording_id):
						recordings[tape.recording_id] = recordings.get(tape.recording_id,0) + 1
			for file in item.documents():
				tiers[file.tier - 1] += 1
				count += 1
				score += file.tier

	func earned(alert: int) -> int:
		return (ESCAPE_XP + score) * (100 + clampi(alert, 0, 100))

static func level_at(amount: int) -> int:
	return 1 + floori(float(clampi(amount, 0, LIMIT)) / PER_LEVEL)

static func capacity(amount: int) -> int:
	return INITIAL + level_at(amount) - 1

static func xp_label(amount: int) -> String:
	if level_at(amount) == MAX_LEVEL: return "已满级"
	return "%s / %s" % [format_credit(amount % PER_LEVEL), format_credit(PER_LEVEL)]

static func format_credit(amount: int) -> String:
	return String.num(amount / 100.0, 2).trim_suffix(".0")

func _init() -> void:
	var amount := _read()
	readable = amount >= 0
	if readable: credit = amount

func _read() -> int:
	var config := ConfigFile.new()
	var error := config.load(storage_path)
	if error == ERR_FILE_NOT_FOUND: return 0
	if error != OK: return -1
	var awards = config.get_value("escape", "awards", {})
	if not awards is Dictionary: return -1
	var totals = config.get_value("escape","tapes",{})
	var history = config.get_value("escape","tape_awards",{})
	if not totals is Dictionary or not history is Dictionary: return -1
	for id in totals:
		if not totals[id] is int or totals[id] < 0: return -1
	for row in history.values():
		if not row is Dictionary: return -1
		for amount in row.values():
			if not amount is int or amount < 0: return -1
	var stored = config.get_value("escape","archive",Pool.initial())
	# Earlier profiles only tracked rare vouchers.
	if stored is Dictionary and not stored.has("common_vouchers"):
		stored.common_vouchers = 0
	if not Pool.valid(stored): return -1
	archive = stored
	tapes = totals
	_tape_awards = history
	_awards = awards
	var amount = config.get_value("escape", "credit", -1)
	return amount if amount is int and amount >= 0 and amount <= LIMIT else -1

# Use the escape bonus first, then whole files from lowest to highest grade.
func conversion(cargo: Cargo, alert: int) -> Array:
	if not new_cargo(): return [0,0,0]
	var rate := 100 + clampi(alert,0,100)
	var need := maxi(0,LIMIT - credit - ESCAPE_XP * rate)
	var spare := cargo.tiers.duplicate()
	for i in 3:
		var unit := (i+1) * rate
		var used := mini(spare[i],ceili(float(need)/unit))
		spare[i] -= used
		need = maxi(0,need-used*unit)
	return spare

func coin_reward(cargo: Cargo, alert: int) -> Dictionary:
	var spare := conversion(cargo,alert)
	var bonus := floori(clampi(alert,0,100)/10.0) if new_cargo() else 0
	var total := bonus
	for i in 3: total += spare[i] * Pool.RATES[i]
	return {"spare":spare,"alert":bonus,"total":total}

# One physical shipment per run across all its save slots.
func new_cargo() -> bool:
	return not _awards.has(run_id)

func bank(target: int, carried := {}, cargo: Cargo = null, alert := 0) -> bool:
	if target < credit or target > LIMIT: return false
	var added := gains(carried)
	var first := cargo != null and new_cargo()
	if target == credit and added.is_empty() and not first: return true
	var next := archive.duplicate(true)
	var awards := _awards.duplicate()
	if not run_id.is_empty():
		awards[run_id] = awards.get(run_id,0) + target - credit
	if first:
		next.coins += coin_reward(cargo,alert).total
		for key in cargo.supplies:
			next.stock[key] = next.stock.get(key,0) + cargo.supplies[key]
	var totals := tapes.duplicate()
	var history := _tape_awards.duplicate()
	var row: Dictionary = history.get(run_id,{}).duplicate()
	for id in added:
		if not Skills.NAMES.has(id): return false
		Pool.add_tape(next,totals,id,added[id])
		row[id] = carried[id]
	if not row.is_empty(): history[run_id] = row
	return _commit(next,totals,target,awards,history)

func draw_prizes(count: int) -> Array:
	if count not in [1,10] or archive.coins < count: return []
	var next := archive.duplicate(true)
	var totals := tapes.duplicate()
	next.coins -= count
	var results := []
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in count:
		var prize := Pool.roll(next,rng)
		Pool.grant(next,totals,prize)
		results.append(prize.duplicate())
	return results if _commit(next,totals) else []

func choose(id: StringName, voucher: bool) -> bool:
	if not Skills.NAMES.has(id) or skill_level(id) == 3: return false
	var group := Skills.group(id)
	var next := archive.duplicate(true)
	if voucher:
		if not Pool.VOUCHER_KEYS.has(group): return false
		var key: String = Pool.VOUCHER_KEYS[group]
		if next[key] < 1: return false
		next[key] -= 1
	else:
		if next.shards[group] < 2: return false
		next.shards[group] -= 2
	var totals := tapes.duplicate()
	Pool.add_tape(next,totals,id,1)
	return _commit(next,totals)

func withdraw(keys: Array) -> bool:
	if keys.is_empty() or keys.size() > 2: return false
	var next := archive.duplicate(true)
	for key in keys:
		if keys.count(key) > Pool.pack_limit(archive.stock,key): return false
		next.stock[key] -= 1
		if next.stock[key] == 0: next.stock.erase(key)
	return _commit(next,tapes)

# Commit pity, rewards, and costs in a single replacement. An older window
# or a failed write must not rewind another successful transaction.
func _commit(next: Dictionary, totals: Dictionary, target := credit, awards := _awards, history := _tape_awards) -> bool:
	var disk = get_script().new()
	if not readable or not disk.readable or disk.credit != credit or disk.archive.revision != archive.revision: return false
	next.revision += 1
	var config := ConfigFile.new()
	config.set_value("escape","credit",target)
	config.set_value("escape","awards",awards)
	config.set_value("escape","tapes",totals)
	config.set_value("escape","tape_awards",history)
	config.set_value("escape","archive",next)
	var temp := storage_path + ".%d.tmp" % OS.get_process_id()
	if config.save(temp) != OK: return false
	var written := ConfigFile.new()
	if written.load(temp) != OK or written.get_value("escape","archive",{}) != next:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(storage_path)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	archive = next
	_awards = awards
	tapes = totals
	_tape_awards = history
	credit = target
	return true
