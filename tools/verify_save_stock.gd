extends SceneTree

# Runs carry their own stock and scene seed. Tuning odds must never change a saved run.
const Catalog := preload("res://items/catalog.gd")
const Skills := preload("res://player/skills.gd")
const OldSaves := preload("res://factory/old_saves.gd")
const Vaults := preload("res://factory/vaults.gd")
const Remote := preload("res://items/remote.gd")
const Slots := preload("res://factory/save_slots.gd")
const State := preload("res://factory/run_state.gd")
const Loot := preload("res://factory_loot.gd")
const Item := Loot.Item
# Written by 0.03-fix4 (6eeab20) through State.capture and Slots.write: seed 1493757781, alert 45.
# Pockets, a wall crevice, the ground and two patrols hold items. Deflated, then base64.
const LEGACY := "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"
const LEGACY_BYTES := 74148
var checks := 0
var errors := 0
var faults := Faults.new()

# A script error ends its function early and reads as a refusal, so count them.
class Faults extends Logger:
	var count := 0
	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT: count += 1

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if ok: return
	errors += 1
	push_error("Save stock: " + label)

func describe(item: Item) -> String:
	if item == null: return "-"
	var parts := PackedStringArray([item.get_script().resource_path])
	for field in item.get_property_list():
		if not field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or field.name == "stack_members": continue
		var value: Variant = item.get(field.name)
		parts.append("%s=%s" % [field.name, value.resource_path if value is Resource else str(value)])
	return " ".join(parts) + str(item.stack_members.map(describe))

# Everything a reload must keep: item owners and the seeded scenery.
func world(stage) -> Dictionary:
	var bag = stage.player.inventory
	return {
		"boxes": stage.containers.map(func(box): return [box.position, box.kind, box.searched, box.loot.map(describe)]),
		"stock": stage.containers.map(func(box): return stage._initial_stock[box].map(describe)),
		"hands": bag._contents.map(describe), "pockets": bag.pockets.map(describe),
		"ground": stage.get_node("GroundItems").get_children().filter(func(drop): return not drop.is_queued_for_deletion()).map(func(drop): return [drop.global_position, describe(drop.item)]),
		"cargo": stage.get_node("PatrolEncounter").units.map(func(unit): return unit.cargo.map(describe)),
		"crevices": stage.crevices.map(func(site): return [site.position, site.inward, site.height, describe(site.item)]),
		"hooks": stage.player.hook_sources.map(func(hook): return [hook.position, hook.inward, hook.mount_height, hook.quality]),
		"springs": stage.mana_springs.map(func(spring): return [spring.position, spring.rolled_position, spring.grade, spring.remaining]),
		"ducts": stage.ducts.map(func(vent): return [vent.position, vent.normal, vent.other.position]),
		"locks": stage.openables.map(func(door): return door.has_lock)}

func same(before: Dictionary, after: Dictionary, label: String) -> void:
	for part in before: check(before[part] == after[part], "%s: %s changed" % [label, part])

func start(run_seed: int, points := Vector3i.ZERO):
	seed(run_seed)
	set_meta(preload("res://factory/terms.gd").DRAFT_SEED, run_seed)
	unload_current_scene()
	await process_frame
	var stage = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	stage.get_node("Player").build.points = points
	root.add_child(stage)
	current_scene = stage
	return stage

# Read the slot as the save menu does.
func reload(label: String):
	var record := Slots.read(1)
	check(record.has("data"), "%s: read, got %s" % [label, record.get("error", "")])
	if not record.has("data") or not Slots.load_run(self, record.data): return null
	await scene_changed
	# A refused run returns to the title screen, which clears its own error.
	await process_frame
	var loaded: bool = current_scene != null and "containers" in current_scene
	check(loaded, label + ": run refused while loading")
	return current_scene if loaded else null

func grab(stage, wanted: Callable) -> Item:
	for box in stage.containers:
		for item in box.loot:
			if not wanted.call(item): continue
			box.loot.erase(item)
			return item
	check(false, "no item to move")
	return null

func spread(stage) -> void:
	var bag = stage.player.inventory
	bag.pockets[0] = grab(stage, func(item): return item.document_id != &"")
	bag._contents[bag.Slot.LEFT_HAND] = grab(stage, func(item): return item.is_room_key())
	stage.crevices[-1].item = grab(stage, func(item): return item.supply_id in Catalog.ids("tool") and item.maximum_uses > 1)
	stage.crevices[-1].item.uses_spent = 1
	stage.get_node("PatrolEncounter").units[0].cargo.append(grab(stage, func(item): return item is Remote))
	stage._drop_item(grab(stage, func(item): return item.recording_id != &""), true)

# Every room now stocks recordings only, and in a different number of random draws.
func tilt() -> Dictionary:
	var kept := Loot.ROOM_STOCK
	var tilted := {}
	for room in kept: tilted[room] = Vector3i(100, 0, 0)
	Loot.ROOM_STOCK = tilted
	return kept

func check_weights() -> void:
	var stage = await start(893)
	var fresh := world(stage)
	spread(stage)
	var before := world(stage)
	check(Slots.write(1, State.capture(stage)), "weights: write")
	var kept := tilt()
	var tilted := world(await start(893))
	check(tilted.stock != fresh.stock, "weights: the edit must reach new runs")
	for part in ["crevices", "hooks", "springs", "ducts"]: check(tilted[part] == fresh[part], "weights: stock must not move the %s" % part)
	stage = await reload("weights")
	if stage:
		same(before, world(stage), "weights")
		check(Slots.write(1, State.capture(stage)), "weights: write again")
		stage = await reload("weights, second save")
		if stage: same(before, world(stage), "weights, second save")
	Loot.ROOM_STOCK = kept

# One of everything a box can hold.
func kinds(stage) -> Array:
	var made := Catalog.ids("tool").map(Catalog.make) + Catalog.ids("paper").map(Catalog.make)
	made += Catalog.RECORDINGS.keys().map(func(skill): return Catalog.recording(skill, 1))
	made += [Catalog.template(&"capsule").duplicate(), Remote.new(false), Remote.new(true), Catalog.make(&"garter"),
		Catalog.make(&"orb"), Catalog.make(&"dagger"), Catalog.make(&"binding_key"), Catalog.make(&"master_key"),
		Catalog.make(&"pointed_shard"), Catalog.make(&"sharp_shard"), Catalog.make(&"needle"), Catalog.prepared_needle()]
	made += stage.card_rooms.keys().map(func(room): return Catalog.access_card(room, stage.card_rooms[room]))
	made += Vaults.ROOMS.map(func(room): return Vaults.card(room, stage.vault_seed))
	for door in stage.openables:
		if String(door.lock_kind).begins_with("room_") or String(door.lock_kind).begins_with("safe_"): made.append(Catalog.key_for("门", door.lock_kind))
	return made

# A reload builds every stocked item from its record. Nothing about it may change.
func check_kinds(dexterity: int) -> void:
	var stage = await start(11, Vector3i(0, dexterity, 0))
	var fresh := kinds(stage)
	var used := kinds(stage)
	for item in fresh + used: item.apply_pick_limit(dexterity)
	for item in used:
		item.use_once()
		if item is Remote: item.ready_at = 60.0
	var made := fresh + used
	for i in made.size():
		var box = stage.containers[i % stage.containers.size()]
		box.loot.append(made[i])
		stage._initial_stock[box].append(made[i])
	var before := world(stage)
	check(Slots.write(1, State.capture(stage)), "kinds: write")
	stage = await reload("kinds")
	if not stage: return
	var after := world(stage)
	for i in before.stock.size():
		check(before.stock[i].size() == after.stock[i].size() and before.boxes[i][3].size() == after.boxes[i][3].size(), "kinds: box %d count" % i)
		for j in mini(before.stock[i].size(), after.stock[i].size()):
			check(before.stock[i][j] == after.stock[i][j], "kinds: dexterity %d\n %s\n %s" % [dexterity, before.stock[i][j], after.stock[i][j]])
	same(before, after, "kinds")

func arrest(stage) -> Dictionary:
	stage.reset_after_custody()
	var result := world(stage)
	result.drops = stage.drop_rng.state
	return result

# Saving before an arrest must not change what is restocked, where, or what drops next.
func check_custody() -> void:
	var stage = await start(6)
	# Advance the drop stream first. A reload seeds it afresh before restoring it.
	arrest(stage)
	spread(stage)
	stage.player.conjure_knife(2)
	stage.crevices[-2].item = stage.player.magic_knives[0]
	# A tool used up is gone, but the arrest refills the box it came from.
	var spent := grab(stage, func(item): return item.supply_id in Loot.OLD_LIMITS)
	while spent.remaining_uses > 0: spent.uses_spent += 1
	check(Slots.write(1, State.capture(stage)), "custody: write")
	var direct := [arrest(stage), arrest(stage)]
	stage = await reload("custody")
	if not stage: return
	same(direct[0], arrest(stage), "custody")
	same(direct[1], arrest(stage), "second custody")

func write_legacy() -> void:
	var file := FileAccess.open(Slots.path(1), FileAccess.WRITE)
	file.store_buffer(Marshalls.base64_to_raw(LEGACY).decompress(LEGACY_BYTES, FileAccess.COMPRESSION_DEFLATE))
	file.close()

# A fix3 or fix4 save cannot be replayed once the tables moved: refused, and its file stays as it was.
func check_refused(label: String) -> void:
	write_legacy()
	var hash := FileAccess.get_sha256(Slots.path(1))
	var record := Slots.read(1)
	check(record.get("error") == "存档版本不兼容" and record.get("incompatible", false), "%s: old save must be refused, got %s" % [label, record.get("error", "data")])
	check(FileAccess.get_sha256(Slots.path(1)) == hash, label + ": refusing must not touch the file")

func check_legacy() -> void:
	if not OldSaves.readable(): return check_refused("legacy")
	write_legacy()
	var data: Dictionary = Slots.read(1).get("data", {})
	var stage = await reload("legacy")
	if not stage: return
	# The save lists every item, so it can vouch for the replayed stock.
	var book := State.Items.new(stage)
	check(book.pool.size() > 1 and book.pool.size() <= data.items.records.size() + 1, "legacy: stock size")
	for i in range(1, book.pool.size()):
		var row: Array = data.items.records[i - 1]
		var item := book.pool[i]
		# Ids, not names: renaming an item must stay green.
		var tool: StringName = item.supply_id if item.supply_id in Catalog.ids("tool") else &""
		var saved_tool: StringName = row[10].get("tool", &"") if row.size() > 10 else &""
		check([item.uses_spent, item.quantity, item.key_for, item.tier, item.document_id, item.recording_id, tool] == [row[0], row[1], row[4], row[5], row[8], row[9], saved_tool], "legacy: item %d is %s, saved as %s" % [i, item.display_name, row[6]])
	check(stage.mana_springs.map(func(spring): return spring.rolled_position) == data.world.springs.map(func(row): return row[0]), "legacy: springs")
	check(stage.get_node("PatrolEncounter").units[0].cargo.size() == 2 and stage.player.inventory.pockets[0] != null, "legacy: carried items")
	var before := world(stage)
	check(Slots.write(1, State.capture(stage)), "legacy: write")
	var kept := tilt()
	stage = await reload("legacy, saved again")
	if stage: same(before, world(stage), "legacy, saved again")
	Loot.ROOM_STOCK = kept

# Swap one weight in the loaded table, as an edited items.json would, then put the table and the answer back.
func check_changed_tables() -> void:
	# The replay picks tapes from these lists, so their names and order are part of the fingerprint.
	for names in [Skills.COMMON, Skills.UNCOMMON, Skills.RARE]: check(str(names) in OldSaves._tables(), "changed tables: recording list %s must be fingerprinted" % str(names))
	var kept_rows: Dictionary = Catalog._rows
	var kept_answer: Variant = OldSaves._readable
	var tilted: Dictionary = kept_rows.duplicate(true)
	tilted[&"saw"]["weight"] = Catalog.DEFAULT_WEIGHT + 1
	Catalog._rows = tilted
	OldSaves._readable = null
	check_refused("changed tables")
	# A damaged old save is still reported as damaged.
	var damaged := State.capture(await start(11))
	damaged.erase("scene_seed")
	damaged.items.erase("initial")
	damaged.world.boxes[0] = 1
	Slots._write_temp(Slots.path(2), damaged)
	check(Slots.read(2).get("error") == "存档数据异常", "changed tables: damaged old save")
	# Saves that list their own stock are not affected.
	var stage = await start(11)
	var before := world(stage)
	check(Slots.write(1, State.capture(stage)), "changed tables: write")
	stage = await reload("changed tables, new format")
	if stage: same(before, world(stage), "changed tables, new format")
	Catalog._rows = kept_rows
	OldSaves._readable = kept_answer

func check_layout() -> void:
	var data := State.capture(await start(11))
	for revision in [data.layout_revision, data.layout_revision - 1, data.layout_revision + 1, 1, str(data.layout_revision), null]:
		var saved := data.duplicate(true)
		if revision == null: saved.erase("layout_revision")
		else: saved.layout_revision = revision
		Slots._write_temp(Slots.path(1), saved)
		var hash := FileAccess.get_sha256(Slots.path(1))
		var record := Slots.read(1)
		if is_same(revision, data.layout_revision): check(record.has("data"), "layout: current revision")
		else: check(record.get("error") == "存档版本不兼容" and record.get("incompatible", false), "layout: %s must be refused, got %s" % [revision, record.get("error", "data")])
		check(FileAccess.get_sha256(Slots.path(1)) == hash, "layout: reading must not touch the file")

func check_damage() -> void:
	var data := State.capture(await start(11))
	# Slot 1 keeps a backup, which would stand in for a damaged save.
	var edits := {
		"no list": func(saved): saved.items.erase("initial"),
		"no scene seed": func(saved): saved.erase("scene_seed"),
		"scene seed type": func(saved): saved.scene_seed = "1",
		"list type": func(saved): saved.items.initial = {},
		"a box short": func(saved): saved.items.initial.pop_back(),
		"row type": func(saved): saved.items.initial[0] = 1,
		"item type": func(saved): saved.items.initial[0].append("1"),
		"item zero": func(saved): saved.items.initial[0].append(0),
		"item past the end": func(saved): saved.items.initial[0].append(saved.items.records.size() + 1),
		"box type": func(saved): saved.world.boxes[0] = 1,
		"box holds an unknown item": func(saved): saved.world.boxes[0].loot.append(saved.items.records.size() + 1),
		"item listed twice": func(saved): saved.items.initial[0].append(saved.items.initial[1][0]),
		"magic knife in the stock": func(saved): saved.items.knives = [saved.items.initial[0][0]],
		"ground holds an unknown item": func(saved): saved.items.ground[0][0] = saved.items.records.size() + 1,
		"crevice holds an unknown item": func(saved): saved.items.sites[0][0] = saved.items.records.size() + 1,
		"no turret list": func(saved): saved.shift.erase("turrets"); saved.shift.erase("mount_indices"),
		"turret list type": func(saved): saved.shift.turrets = {}; saved.shift.erase("mount_indices"),
		"unknown recording": func(saved): saved.items.records.filter(func(row): return row[9] != &"")[0][9] = &"no_such_skill",
		"stack holds an unknown item": func(saved): saved.items.records[0][3] = [saved.items.records.size() + 1],
		"paper id type": func(saved): saved.items.records.filter(func(row): return row[8] != &"")[0][8] = 1}
	check(Slots._can_restore(data), "damage: intact save")
	if not data.has("scene_seed") or not data.items.has("initial"): return check(false, "damage: save lacks the stock list")
	# A paper id may also be plain text or empty.
	var legal := data.duplicate(true)
	var papers: Array = legal.items.records.filter(func(row): return row[8] != &"")
	if papers.is_empty(): return check(false, "damage: save holds no paper")
	papers[0][8] = String(papers[0][8])
	legal.items.records.filter(func(row): return row[8] == &"")[0][8] = null
	check(Slots._can_restore(legal), "damage: paper id as text or empty")
	for label in edits:
		var saved := data.duplicate(true)
		edits[label].call(saved)
		Slots._write_temp(Slots.path(2), saved)
		check(Slots.read(2).get("error") == "存档数据异常", "damage: " + label)

func run() -> void:
	OS.add_logger(faults)
	await check_weights()
	for dexterity in [0, 10]: await check_kinds(dexterity)
	await check_custody()
	await check_legacy()
	await check_changed_tables()
	await check_layout()
	await check_damage()
	unload_current_scene()
	await create_timer(0.5).timeout
	OS.remove_logger(faults)
	check(faults.count == 0, "%d script errors" % faults.count)
	print("SAVE STOCK %d checks %d errors, legacy saves %s" % [checks, errors, "readable" if OldSaves.readable() else "refused"])
	quit(int(errors > 0))
