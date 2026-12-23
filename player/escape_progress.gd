extends RefCounted

const Bonus := preload("res://player/escape_bonus.gd")
const Skills := preload("res://player/skills.gd")
const Remote := preload("res://items/remote.gd")
const Inventory := preload("res://player/inventory.gd")
const Pool := preload("res://player/star_pool.gd")
const INITIAL := 12
const ATTRIBUTE_CAP := 10
const EXTRA_SPELL_CAP := 3
const SPELL_SLOT_PRICE := 2
const MAXIMUM := 3 * ATTRIBUTE_CAP + Skills.MAX_EXTRA + EXTRA_SPELL_CAP * SPELL_SLOT_PRICE
const ESCAPE_XP := 1
# Store hundredths, so even a single low-tier file keeps its full alert bonus.
const PER_LEVEL := 1000
# Count only permanent purchases. Exchanged points can be refunded.
const MAX_LEVEL := 1 + MAXIMUM - INITIAL
const LIMIT := (MAX_LEVEL - 1) * PER_LEVEL
# 0.03 shipped with g2_. Some local revision builds used v0.03_ instead.
static func select_prefix(files: PackedStringArray) -> String:
	var revision := false
	for file in files:
		if not (file.ends_with(".cfg") or file.ends_with(".sav") or file.ends_with(".sav.bak")): continue
		if file.begins_with("g2_"): return "user://g2_"
		if file.begins_with("v0.03_"): revision = true
	return "user://v0.03_" if revision else "user://g2_"

static var profile_prefix := select_prefix(DirAccess.get_files_at("user://"))
static var storage_path := profile_prefix + "escape_progress.cfg"
var preset := false
var credit := 0
var run_id := ""
var _awards := {}
var _settlements := {}

func settled_runs() -> Array:
	var ids := _awards.keys()
	# ConfigFile serializes dictionary keys in lexical order.
	ids.sort_custom(func(a,b): return _sequence(a) > _sequence(b))
	return ids

func _sequence(id: String) -> int:
	var row = _settlements.get(id)
	return row.order if row is Dictionary and row.get("order") is int else 0

func settlement(id: String) -> Dictionary:
	var data = _settlements.get(id)
	var row: Dictionary = data.duplicate(true) if data is Dictionary else {}
	row["xp"] = _awards.get(id,0)
	row["tapes"] = _tape_awards.get(id,{}).duplicate()
	return row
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
	var bonus: Bonus
	var custody_count := 0
	var recordings := {}
	var supplies := {}
	var supply_samples := {}
	var relics := []
	var tiers := [0, 0, 0]
	var count := 0
	var score := 0
	var held_card := false
	var stored_card := false
	var thigh_card := false

	func _init(inventory: Inventory, exit_code: StringName) -> void:
		var hands := Inventory.Slot.size()
		for i in Inventory.THIGH_START + inventory.thighs.size():
			var item := inventory.drag_item(i)
			if not item: continue
			if item.has_key(exit_code):
				if i < hands: held_card = true
				elif Inventory.is_thigh(i): thigh_card = true
				else: stored_card = true
			if item.relic != Inventory.Item.Relic.NONE or (item is Remote and item.rarity == Inventory.Item.Rarity.RARE):
				relics.append(item)
			elif item.supply_id and item.remaining_uses > 0:
				var key := Pool.stock_key(item.supply_id,item.uses_spent,item.last_pick_use)
				supply_samples[key] = item
				supplies[key] = supplies.get(key,0) + item.quantity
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

func _init(is_preset := false) -> void:
	preset = is_preset
	if preset:
		_starter()
		return
	var amount := _read()
	readable = amount >= 0
	if readable: credit = amount

func _starter() -> void:
	for id in Skills.COMMON: tapes[id] = Skills.thresholds(id)[1]
	for id in Skills.UNCOMMON: tapes[id] = Skills.thresholds(id)[0]
	archive.vouchers = 3
	archive.coins = 80
	credit = 17 * PER_LEVEL

func _read() -> int:
	var config := ConfigFile.new()
	var error := config.load(storage_path)
	if error == ERR_FILE_NOT_FOUND:
		# Revision players could save a build or run before their first settlement.
		if storage_path == "user://v0.03_escape_progress.cfg": _starter()
		return credit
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
	if stored is Dictionary:
		if not stored.has("common_vouchers"): stored.common_vouchers = 0
		if not stored.has("santa_hat"): stored.santa_hat = Pool.Hat.UNCLAIMED
	if not Pool.valid(stored): return -1
	archive = stored
	tapes = totals
	_tape_awards = history
	_awards = awards
	var saved = config.get_value("escape","settlements",{})
	if saved is Dictionary: _settlements = saved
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

static func custody_percent(count: int) -> int:
	return 100 + mini(count,5) * 10

func coin_reward(cargo: Cargo, alert: int) -> Dictionary:
	var spare := conversion(cargo,alert)
	var bonus := floori(clampi(alert,0,100)/10.0) if new_cargo() else 0
	var total := bonus + (cargo.relics.size() * Pool.RATES[2] if new_cargo() else 0)
	for i in 3: total += spare[i] * Pool.RATES[i]
	var extra := cargo.bonus.coins if cargo.bonus and new_cargo() else 0
	total += extra
	# Apply once to the shipment. Rounding each source separately loses coins.
	var rate := custody_percent(cargo.custody_count)
	var payout := floori(total * rate / 100.0)
	return {"spare":spare,"alert":bonus,"total":payout,"bound":extra,"custody_bonus":payout-total}

# One physical shipment per run across all its save slots.
func new_cargo() -> bool:
	return not _awards.has(run_id)

func bank(target: int, carried := {}, cargo: Cargo = null, alert := 0, summary := {}) -> bool:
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
	var records := _settlements.duplicate()
	if not run_id.is_empty() and not summary.is_empty():
		if first:
			var snapshot := summary.duplicate(true)
			snapshot["order"] = awards.size()
			records[run_id] = snapshot
		elif records.has(run_id) and records[run_id] is Dictionary:
			# Replays credit only the difference. Preserve the original shipment and level.
			var record: Dictionary = records[run_id].duplicate()
			var extras: Array = record.get("extras",[]).duplicate()
			extras.append([summary.date,target-credit,added])
			record["extras"] = extras
			records[run_id] = record
	return _commit(next,totals,target,awards,history,records)

# Award the boss separately from the evacuation shipment. All saves share run_id.
func defeat_iron() -> int:
	if run_id.is_empty(): return -1
	var history := _tape_awards.duplicate(true)
	var row: Dictionary = history.get(run_id,{})
	if row.has(&"miracle"): return 0
	var rank := skill_level(&"miracle")
	var count: int = Skills.RARE_THRESHOLDS[rank] - tapes.get(&"miracle",0) if rank < 3 else 1
	var next := archive.duplicate(true)
	var totals := tapes.duplicate()
	Pool.add_tape(next,totals,&"miracle",count)
	next.coins += 15
	row[&"miracle"] = count
	history[run_id] = row
	if not _commit(next,totals,credit,_awards,history): return -1
	return rank+1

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

var wears_santa_hat: bool:
	get: return archive.santa_hat == Pool.Hat.ON

func toggle_santa_hat() -> bool:
	if archive.draws < Pool.HAT_DRAWS: return false
	var next := archive.duplicate(true)
	next.santa_hat = Pool.Hat.OFF if archive.santa_hat == Pool.Hat.ON else Pool.Hat.ON
	return _commit(next,tapes)

func choose(id: StringName, voucher: bool) -> bool:
	if id == &"miracle": return false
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

func withdraw(keys: Array, magic: int) -> bool:
	if keys.is_empty() or keys.size() > Inventory.pocket_capacity(magic): return false
	var next := archive.duplicate(true)
	for key in keys:
		if keys.count(key) > Pool.pack_limit(archive.stock,key): return false
		next.stock[key] -= 1
		if next.stock[key] == 0: next.stock.erase(key)
	return _commit(next,tapes)

# Commit pity, rewards, and costs in a single replacement. An older window
# or a failed write must not rewind another successful transaction.
func _commit(next: Dictionary, totals: Dictionary, target := credit, awards := _awards, history := _tape_awards, records := _settlements) -> bool:
	if not preset and not _persist(next,totals,target,awards,history,records): return false
	archive = next
	_settlements = records
	_awards = awards
	tapes = totals
	_tape_awards = history
	credit = target
	return true

func _persist(next: Dictionary, totals: Dictionary, target: int, awards: Dictionary, history: Dictionary, records: Dictionary) -> bool:
	var disk = get_script().new()
	if not readable or not disk.readable or disk.credit != credit or disk.archive.revision != archive.revision: return false
	next.revision += 1
	var config := ConfigFile.new()
	config.set_value("escape","credit",target)
	config.set_value("escape","awards",awards)
	config.set_value("escape","tapes",totals)
	config.set_value("escape","tape_awards",history)
	config.set_value("escape","archive",next)
	config.set_value("escape","settlements",records)
	var temp := storage_path + ".%d.tmp" % OS.get_process_id()
	if config.save(temp) != OK: return false
	var written := ConfigFile.new()
	if written.load(temp) != OK or written.get_value("escape","archive",{}) != next or written.get_value("escape","settlements",{}) != records:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(storage_path)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	return true
