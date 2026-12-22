extends SceneTree

const Menu := preload("res://factory/archive_menu.gd")
const Build := preload("res://player/talent_build.gd")
const State := preload("res://factory/run_state.gd")
const Slots := preload("res://factory/save_slots.gd")
const Report := preload("res://factory/escape_report.gd")
const Progress := Menu.Profile
const Pool := Menu.Pool
const Loot := Menu.Loot
var failures := 0
var checks := 0

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		push_error("Archive: "+label)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func rates() -> void:
	check(Pool.rarity(72,0,60)==4 and Pool.rarity(73,0,659)==5 and Pool.rarity(73,0,660)==4,"gold ramp")
	check(Pool.rarity(0,7,570)==3 and Pool.rarity(0,8,5669)==4 and Pool.rarity(0,9,9999)==4,"purple ramp")
	check(Pool.rarity(89,9,9999)==5,"gold takes precedence")
	var rng := RandomNumberGenerator.new()
	rng.seed = 129678
	var a := Pool.initial()
	a.five = 89
	a.four = 9
	a.tape_due = true
	a.choice_due = true
	check(Pool.roll(a,rng).id == Pool.CHOICE and a.four==10 and not a.choice_due,"gold guarantee")
	var deferred := Pool.roll(a,rng)
	check(deferred.stars==4 and (deferred.id in Menu.Skills.UNCOMMON or deferred.id==Pool.COMMON_CHOICE) and a.four==0 and not a.tape_due,"deferred purple")
	var counts := [0,0,0]
	var longest := 0
	var since := 0
	var violations := 0
	var seen := {}
	var nonfeatured := 0
	var cards := [0,0]
	var purple := [[0,0,0],[0,0,0]]
	for i in 300000:
		var due: bool = a.choice_due
		var tape: bool = a.tape_due
		var r := Pool.roll(a,rng)
		seen[r.id] = true
		if r.stars==5 and r.id!=Pool.CHOICE:
			nonfeatured += 1
			if not a.choice_due: violations += 1
			if r.id in Pool.CARDS: cards[Pool.CARDS.find(r.id)] += 1
		elif r.id in Pool.CARDS: violations += 1
		if r.stars == 4:
			var kind := 0 if r.id == Pool.COMMON_CHOICE else (1 if r.id in Menu.Skills.UNCOMMON else 2)
			purple[int(tape)][kind] += 1
			if a.tape_due != (kind == 2) or (kind == 2 and r.id not in Pool.UNCOMMON): violations += 1
		elif r.id == Pool.COMMON_CHOICE or a.tape_due != tape: violations += 1
		counts[r.stars-3] += 1
		since = since+1 if r.stars==3 else 0
		longest = maxi(longest,a.five)
		if since>=10 or (due and r.stars==5 and r.id!=Pool.CHOICE) or (tape and r.stars==4 and r.id not in Menu.Skills.UNCOMMON and r.id!=Pool.COMMON_CHOICE): violations+=1
	check(longest<90 and not violations,"hard pity and guarantee transitions")
	check(seen.has_all(Pool.COMMON+Pool.UNCOMMON+Menu.Skills.UNCOMMON+Menu.Skills.RARE+Pool.CARDS+[Pool.CHOICE,Pool.COMMON_CHOICE]),"all prizes reachable")
	for i in 2:
		var total: float = purple[i][0]+purple[i][1]+purple[i][2]
		for j in 2:
			check(absf(purple[i][j]/total - (0.5 if i else 0.25)) < 0.02,"four-star tape split %d/%d" % [i,j])
	check(purple[1][2] == 0,"no supply on a tape guarantee")
	print("Four-star common choice, uncommon tape, supply (normal/guaranteed): ",purple)
	check(counts[1] in range(36500,41600) and counts[2] in range(4500,5100),"aggregate rates")
	for n in cards:
		check(absf(float(n)/nonfeatured-.25)<.035,"each room card takes a quarter of nonfeatured gold")
	print("300k pulls: ",counts," max gap ",longest+1," cards ",cards," out of ",nonfeatured)

func economy() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("escape","credit",Progress.LIMIT-200)
	cfg.set_value("escape","tapes",{&"home":12,&"luck":6})
	cfg.save(Progress.storage_path)
	var p := Progress.new()
	p.run_id = "edge"
	var bag := Progress.Inventory.new()
	var knife := Loot.tool(4)
	knife.uses_spent = 4
	bag.pockets.assign([knife,Loot.Capsule.duplicate()])
	bag.thighs[0] = Loot.master_key()
	bag.thighs[1] = Loot.restraint_key()
	bag._contents[0] = Loot.document(0)
	bag._contents[1] = Loot.document(2)
	bag._contents[2] = Loot.document(4)
	bag._contents[3] = Loot.access_card("test",&"exit")
	var cargo := Progress.Cargo.new(bag,&"exit")
	check(cargo.tiers==[1,1,1] and cargo.supplies.size()==4 and not cargo.supplies.has("exit/0"),"all inventory locations; no access cards")
	check(p.conversion(cargo,0)==[0,1,1] and p.conversion(cargo,100)==[1,1,1],"cap crossover")
	cargo.recordings = {&"home":3,&"wave":11,&"luck":2}
	var report := Report.new()
	root.add_child(report)
	report.present(p,cargo,0,0,true)
	check(p.archive.stock.is_empty() and p.archive.coins==0,"preview")
	report.present(p,cargo,0,0,false)
	check(report.saved and p.archive.coins==13 and p.archive.shards==[2,2,2],"settlement and overflow")
	check(p.archive.stock.has("knife/4") and p.archive.stock.has("capsule/0"),"wear and capsule")
	report.free()
	var copy := Progress.new()
	copy.run_id = p.run_id
	check(copy.readable and copy.archive==p.archive and copy.bank(Progress.LIMIT,cargo.recordings,cargo),"reload settlement")
	check(copy.archive.coins==13 and copy.archive.stock["knife/4"]==1 and copy.archive.shards==[2,2,2],"one shipment across slots")
	check(not copy.choose(&"luck",false) and not copy.choose(&"toes",true),"prevent maxed and unowned redemptions")
	check(copy.choose(&"toes",false) and copy.choose(&"home",false)==false and copy.choose(&"eye",false) and copy.choose(&"current",false),"per-quality exchange")
	check(copy.archive.shards==[0,0,0] and copy.skill_level(&"toes")==1,"consume exactly two")
	check(p.draw_prizes(1).is_empty() and p.archive.coins==13,"stale writers cannot charge")
	check(not copy.withdraw(["knife/4","knife/4"]) and not copy.withdraw(["unknown/0"]),"reject excess")
	check(copy.draw_prizes(2).is_empty(),"no invalid count")
	var old := copy.archive.duplicate(true)
	old.version += 1
	check(not Pool.valid(old),"reject future archive")
	old = copy.archive.duplicate(true)
	old.shards = [-1,0,0]
	check(not Pool.valid(old),"reject negative balance")
	copy.archive.five = 89
	copy.archive.choice_due = true
	var menu := Menu.new()
	menu.profile = copy
	menu.view = Menu.View.BANNER
	root.add_child(menu)
	menu._pull(10)
	var disk := Progress.new()
	check(menu.view==Menu.View.REVEAL and disk.archive.coins==3 and disk.archive.vouchers>=1 and disk.archive.history[0].id==Pool.CHOICE and disk.archive.history.size()==10,"committed before reveal")
	check(menu.stage.grade==5 and menu.stage.awards.size()==10 and menu.stage.highlights.front().label=="自选券" and not disk.archive.history[0].has("icon"),"stage follows saved order without polluting draw history")
	menu._pull(1)
	menu.stage._process(2.16)
	menu._back()
	menu.stage.end()
	check(menu.view==Menu.View.RESULT and copy.archive.coins==3 and copy.archive.draws==10,"skip or double tap cannot charge")
	var tickets: int = copy.archive.vouchers
	check(not copy.choose(&"current",true) and copy.choose(&"lucid",true) and copy.archive.vouchers==tickets-1,"single-use rare choice")
	menu._pull(1)
	check(menu.stage.awards.size()==1 and menu.stage.impact==2.0,"single pull resets the reel")
	menu.stage._process(4.5)
	check(menu.view==Menu.View.RESULT and not menu.stage.sky_plane.visible,"normal finish restores result view")
	check(copy.archive.coins==2 and copy.archive.draws==11 and copy.draw_prizes(10).is_empty(),"single and insufficient funds")
	projector(menu)
	menu.free()
	var prev := Progress.storage_path
	Progress.storage_path = prev+"/bad"
	var bad := Progress.new()
	bad.archive.coins = 1
	check(bad.draw_prizes(1).is_empty() and bad.archive.coins==1 and bad.archive.draws==0,"write failure rollback")
	Progress.storage_path = prev

func projector(menu: Menu) -> void:
	var before := menu.profile.archive.duplicate(true)
	var stage := menu.stage
	for id in Pool.COMMON:
		menu._reveal([{"id":id,"stars":3}])
		check(stage.grade==3 and stage.awards[0].icon is AtlasTexture,"projector tool %s"%id)
		stage._process(2.4)
		check(menu.view==Menu.View.REVEAL and stage.next_chime==0,"skip missed beats past single impact")
		stage._process(.61)
		check(menu.view==Menu.View.RESULT,"common finish")
	var ten := []
	for i in 10: ten.append({"id":&"wire","stars":3})
	ten[5] = {"id":&"knife","stars":4}
	menu._reveal(ten)
	stage._process(1.6)
	check(stage.grade==4 and stage.feature==5 and stage.next_chime==1,"first beat and four-star rewind target")
	stage._process(1.82)
	check(stage.next_chime==10 and stage.highlights.is_empty(),"catch up without replaying earlier sounds")
	stage._process(1.59)
	check(menu.view==Menu.View.RESULT,"four-star finish")
	ten[2] = {"id":Pool.CARDS[1],"stars":5}
	ten[9] = {"id":Pool.CHOICE,"stars":5}
	menu._reveal(ten)
	stage._process(4.1)
	check(stage.feature==2 and stage.spotlight==0 and stage.highlights.size()==2 and stage.highlights[0].card,"card spotlight first")
	stage._process(2.4)
	check(stage.spotlight==1 and not stage.highlights[1].card and menu.view==Menu.View.REVEAL,"second spotlight")
	stage._process(2.4)
	check(menu.view==Menu.View.RESULT and not stage.grade and menu.profile.archive==before,"projection has no economic effects")

func alert_rewards() -> void:
	var p := Progress.new()
	var cargo := Progress.Cargo.new(Progress.Inventory.new(),&"exit")
	var report := Report.new()
	root.add_child(report)
	var balance := 0
	var expected := {0:0,9:0,10:1,19:1,89:8,90:9,99:9,100:10}
	for value in expected:
		p.run_id = "alert_%d" % value
		var award: int = expected[value]
		report.present(p,cargo,value,0,true)
		check(report.coins==award and p.archive.coins==balance,"preview at %d"%value)
		report.present(p,cargo,value,0,false)
		balance += award
		check(report.saved and report.coins==award and p.archive.coins==balance,"alert before level cap at %d"%value)
		p = Progress.new()
		p.run_id = "alert_%d" % value
		report.present(p,cargo,100,0,false)
		check(report.coins==0 and p.archive.coins==balance,"loaded run cannot pay alert twice")
	p.run_id = "level_cap"
	check(p.bank(Progress.LIMIT),"reach cap")
	p.run_id = "files_and_alert"
	cargo.tiers = [1,1,1]
	report.present(p,cargo,89,0,false)
	check(report.saved and report.alert_bonus==8 and report.coins==22 and Progress.new().archive.coins==balance+22,"stack alert coins and files")
	report.free()

func press(b: Button) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = b.get_global_rect().get_center()
	for down in [true,false]:
		event.pressed = down
		root.push_input(event,true)

func common_choice() -> void:
	var cfg := ConfigFile.new()
	var old := Pool.initial()
	old.erase("common_vouchers")
	old.vouchers = 1
	old.tape_due = true
	old.four = 9
	cfg.set_value("escape","credit",0)
	cfg.set_value("escape","archive",old)
	cfg.save(Progress.storage_path)
	var p := Progress.new()
	check(p.readable and p.archive.common_vouchers == 0 and p.archive.vouchers == 1 and p.archive.tape_due and p.archive.four == 9,"legacy voucher and pity migration")
	check(not p.choose(&"power",true),"rare voucher cannot pay for common tape")
	var data := p.archive.duplicate(true)
	var rng := RandomNumberGenerator.new()
	var prize := {}
	for n in 100:
		rng.seed = n
		data = p.archive.duplicate(true)
		prize = Pool.roll(data,rng)
		if prize.id == Pool.COMMON_CHOICE: break
	check(prize.id == Pool.COMMON_CHOICE and prize.stars == 4 and not data.tape_due,"guaranteed common choice resets pity")
	Pool.grant(data,p.tapes,prize)
	check(p._commit(data,p.tapes) and Progress.new().archive == data and data.common_vouchers == 1 and data.stock.is_empty(),"common choice saved separately")
	var bad := data.duplicate(true)
	bad.common_vouchers = -1
	check(not Pool.valid(bad),"reject negative common tickets")
	bad = data.duplicate(true)
	bad.history[0].stars = 5
	check(not Pool.valid(bad),"reject five-star common choice")
	var menu := Menu.new()
	root.add_child(menu)
	menu._reveal([prize])
	menu.stage.end()
	await process_frame
	check(menu.view==Menu.View.RESULT and menu._name(prize)=="普通录像带自选" and menu.stage.awards[0].icon==Loot.Tapes[0],"common choice result")
	for button in menu.sheet.get_children():
		if button is Button and button.text.begins_with("普通自选"):
			press(button)
			break
	await process_frame
	check(menu.view==Menu.View.EXCHANGE and menu.group==0 and menu.voucher,"common choice shortcut")
	var available := 0
	for button in menu.sheet.find_children("*","Button",true,false):
		if button.accessibility_name in Menu.Skills.NAMES.values(): available += 1
		if button.accessibility_name == Menu.Skills.NAMES[&"power"]: press(button)
	await process_frame
	check(available == Menu.Skills.COMMON.size() and menu.selected == &"power","common selection grid")
	for button in menu.sheet.get_children():
		if button is Button and button.text == "确认兑换":
			press(button)
			break
	var saved := Progress.new()
	check(saved.skill_level(&"power")==1 and saved.archive.vouchers==1 and saved.archive.common_vouchers==0 and not saved.choose(&"swift",true),"single common redemption leaves rare ticket")
	menu.free()

func expedition() -> void:
	var build := Build.new()
	build.points.z = 4
	check(not Menu.prepare(null,build,Callable(),Callable()),"no backpack below five")
	build.points.z = 5
	build.sensitivity[&"sole"] = 2
	check(build.save(),"loadout")
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await create_timer(.5).timeout
	var title := current_scene
	press(title.get_node("Menu/Warehouse"))
	await process_frame
	var depot = title.get_child(-1)
	check(depot is Menu and depot.view==Menu.View.DEPOT,"title warehouse")
	if not depot is Menu: return
	depot._back()
	await process_frame
	press(title.get_node("Menu/StarPool"))
	await process_frame
	var pool = title.get_child(-1)
	check(pool is Menu and pool.view==Menu.View.BANNER,"title pool")
	if not pool is Menu: return
	pool._back()
	await process_frame
	press(title.start_button)
	await process_frame
	var talent = title.get_child(-1)
	talent._save()
	await process_frame
	var menu = title.get_child(-1)
	check(menu is Menu and menu.view==Menu.View.PACK,"departure screen")
	if not menu is Menu: return
	menu._toggle_item("knife/4",-1)
	menu._toggle_item("capsule/0",-1)
	menu._toggle_item("",1)
	menu._back()
	await process_frame
	check(Progress.new().archive.stock.has("knife/4") and not has_meta(Pool.PENDING),"cancel leaves stock untouched")
	press(title.start_button)
	await process_frame
	title.get_child(-1)._save()
	await process_frame
	menu = title.get_child(-1)
	menu._toggle_item("knife/4",-1)
	menu._toggle_item("capsule/0",-1)
	menu._send()
	await scene_changed
	await physics_frame
	var stage = current_scene
	var items = stage.player.inventory.pockets
	check(items[0]!=null and items[1]!=null and items[0].remaining_uses==6 and items[1].supply_id==&"capsule","real backpack")
	check(not has_meta(Pool.PENDING) and not Progress.new().archive.stock.has("knife/4"),"remove once at launch")
	var snapshot := State.capture(stage)
	var broken := snapshot.duplicate(true)
	broken.items.records[broken.items.pockets[0]-1][10].tool = &"missing"
	check(not Slots._can_restore(broken),"reject unknown supply")
	var tmp := Progress.storage_path+".run"
	check(Slots._write_temp(tmp,snapshot) and Slots._read(tmp).has("data"),"disk save validation")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	check(Slots.load_run(self,bytes_to_var(var_to_bytes(snapshot))),"load run")
	await scene_changed
	await physics_frame
	stage = current_scene
	items = stage.player.inventory.pockets
	check(items[0].supply_id==&"knife" and items[0].remaining_uses==6 and items[1].supply_id==&"capsule","saved tool identity")
	stage.reset_after_custody()
	check(items[0].remaining_uses==6 and stage.player.inventory.pockets[0]==items[0],"protected during custody")
	var cargo := Progress.Cargo.new(stage.player.inventory,stage.exit_gate.access_code)
	stage.report.present(stage.player.build.progress,cargo,20,0,false)
	check(stage.report.saved and Progress.new().archive.stock.get("knife/4")==1,"unused items return to storage")
	stage.report._leave(true)
	check(stage.report.get_child(-1) is Menu and not stage.report.page.visible,"restart packing")
	stage.report.get_child(-1)._toggle_item("knife/4",-1)
	stage.report.get_child(-1)._send()
	await scene_changed
	await physics_frame
	check(current_scene.player.inventory.pockets[0].remaining_uses==6 and not Progress.new().archive.stock.has("knife/4"),"equipment on restart")
	unload_current_scene()
	await process_frame

func cards_in_boxes(stage) -> int:
	var count := 0
	for box in stage.containers:
		for item in box.loot:
			if item.key_for in Pool.CARDS: count += 1
	return count

func swipe_twice(stage, i: int) -> void:
	var actor = stage.player
	var pocket := Progress.Inventory.Slot.size()+i
	var mouth := Progress.Inventory.Slot.MOUTH
	var card = actor.inventory.pockets[i]
	var gate = stage._door_by_room[String(card.key_for).trim_prefix("access_")]
	var side := -int(gate.room_side)
	var reader = gate.front if side>0 else gate.back
	var origin = actor.global_position
	var heading = actor.marker.global_rotation
	check(actor.move_pocket(pocket,mouth),"take room card from backpack")
	for attempt in 2:
		actor.marker.global_rotation = reader.global_rotation
		actor.global_position = reader.to_global(Vector2(0,10))
		for tick in 240: gate.advance(1.0/60,actor)
		check(gate.opened and reader.granted and actor.inventory.item_at(mouth)==card,"reusable room scan "+str(card.key_for))
		actor.global_position = gate.to_global(Vector2(0,-48*side))
		for tick in 100: gate.advance(1.0/60,actor)
		check(is_zero_approx(gate.slide),"reader relocks after crossing")
	actor.global_position = origin
	actor.marker.global_rotation = heading
	check(actor.move_pocket(mouth,pocket),"return room card to backpack")

func keycards() -> void:
	var p := Progress.new()
	var data := p.archive.duplicate(true)
	var keys := []
	for id in Pool.CARDS:
		for i in 2: Pool.grant(data,p.tapes,{"stars":5,"id":id})
		keys.append(Pool.stock_key(id))
	check(p._commit(data,p.tapes) and Progress.new().archive==data,"star card history and stock reload")
	var invalid := data.duplicate(true)
	invalid.stock[Pool.stock_key(Pool.CARDS[0],1)]=1
	check(not Pool.valid(invalid),"room cards cannot have wear")
	check(not p.withdraw([keys[0],keys[0]]) and Progress.new().archive==data,"cannot pay for duplicate access")
	var menu := Menu.new()
	menu.view = Menu.View.PACK
	root.add_child(menu)
	for key in keys:
		menu._toggle_item(key,-1)
		menu._toggle_item(key,-1)
	check(menu.selection==keys,"one card per room in departure menu")
	menu.packed.connect(func(loadout): set_meta(Pool.PENDING,loadout))
	menu._send()
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	var stage = current_scene
	var bag = stage.player.inventory
	var stock: Dictionary = Progress.new().archive.stock
	check(stock.get(keys[0])==1 and stock.get(keys[1])==1 and cards_in_boxes(stage)==0,"move both seeded cards into pockets once")
	if bag.pockets.has(null): return
	# Isolate the two reader scans from the random starting restraints.
	for slot in stage.player.body._worn.keys(): stage.player.body._remove_binding(slot)
	stage.player.mana = stage.player.POCKET_COST*4
	for i in keys.size():
		var card = bag.pockets[i]
		var code: StringName = Pool.CARDS[i]
		swipe_twice(stage,i)
		check(card.key_for==code and card.reusable and card.opens_lock(code) and not card.opens_lock(Pool.CARDS[1-i]) and not card.opens_lock(&"pin_test"),"door key scope")
	var snapshot := State.capture(stage)
	check(Slots.load_run(self,bytes_to_var(var_to_bytes(snapshot))),"reload with both room cards")
	await scene_changed
	await physics_frame
	stage = current_scene
	stage.reset_after_custody()
	bag = stage.player.inventory
	check(cards_in_boxes(stage)==0 and not bag.pockets.has(null) and bag.pockets[0].key_for==Pool.CARDS[0] and bag.pockets[1].key_for==Pool.CARDS[1],"custody keeps one of each room card")
	var cargo := Progress.Cargo.new(bag,stage.exit_gate.access_code)
	stage.report.present(stage.player.build.progress,cargo,20,0,false)
	check(stage.report.saved and cargo.supplies.is_empty() and Progress.new().archive.stock==stock,"no second charge or extraction refund")
	unload_current_scene()
	await process_frame

func run() -> void:
	var base := "user://archive_test_%d" % Time.get_ticks_usec()
	Build.storage_path = base+"_build.cfg"
	rates()
	Progress.storage_path = base+"_common.cfg"
	await common_choice()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.storage_path))
	Progress.storage_path = base+"_alert.cfg"
	alert_rewards()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.storage_path))
	Progress.storage_path = base+".cfg"
	economy()
	await expedition()
	var archive := Progress.storage_path
	Progress.storage_path = base+"_cards.cfg"
	await keycards()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(archive))
	for file in [Progress.storage_path,Build.storage_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	await create_timer(.5).timeout
	print("ARCHIVE ",checks," checks ",failures," errors")
	quit(int(failures>0))
