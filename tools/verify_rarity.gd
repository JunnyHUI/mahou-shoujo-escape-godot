extends SceneTree

const Loot := preload("res://factory_loot.gd")
const Item := Loot.Item
const Style := preload("res://factory/interface_finish.gd")
const Progress := preload("res://player/escape_progress.gd")
const Inventory := Progress.Inventory
const Slots := preload("res://factory/save_slots.gd")
const Catalog := preload("res://factory/guide_catalog.gd")
const State := preload("res://factory/run_state.gd")
var failures := 0
var costs := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, label:String) -> void:
	if ok: return
	failures += 1
	if failures<8: push_error("Loot: "+label)

func key_stacks() -> void:
	var bag := Inventory.new()
	var left := Inventory.Slot.LEFT_HAND
	var right := Inventory.Slot.RIGHT_HAND
	var low := Item.Height.LOW
	var rooms := Loot.key_for("A",&"room_A")
	check(bag.receive(rooms,left,low) and bag.receive(Loot.key_for("B",&"room_B"),left,low),"stack distinct room keys")
	check(rooms.opens_lock(&"room_A") and rooms.opens_lock(&"room_B") and not rooms.opens_lock(&"room_C"),"match individual room codes")
	bag.use_held(left)
	check(rooms.quantity==2 and rooms.stack_name()=="房间钥匙" and rooms.stack_summary()=="A钥匙、B钥匙","reusable key list")
	var safe := Loot.key_for("S",&"safe_S")
	check(not Inventory.can_stack(rooms,safe) and not Inventory.can_stack(rooms,Loot.restraint_key()),"separate key groups")
	var cards := Inventory.new()
	var pin := Loot.Vaults.card("监控室", 34)
	var access := Loot.access_card("A",&"access_A")
	var other := Loot.Vaults.card("档案室", 34)
	var exit := Loot.access_card("B",&"access_B")
	for card in [pin, access, other, exit]:
		check(cards.receive(card,left,low),"mixed card pickup")
	check(pin.quantity==4 and not cards.receive(Loot.access_card("C",&"access_C"),left,low),"card cap")
	check(not Inventory.can_stack(rooms,access) and not pin.opens_lock(other.key_for),"no card/key merge or PIN bypass")
	check(pin.stack_summary().contains(other.inspection_note) and pin.stack_summary().contains(pin.inspection_note),"both PINs visible")
	check(Progress.Cargo.new(cards,exit.key_for).held_card,"exit card behind PIN")
	var returned := cards.recall_vault_cards()
	check(returned.get(pin.key_for)==pin and returned.get(other.key_for)==other and pin.quantity==1,"recall original PINs")
	check(cards.item_at(left)==access and access.quantity==2 and access.opens_lock(exit.key_for),"remaining access cards")
	check(bag.receive(safe,right,low) and bag.receive(Loot.key_for("T",&"safe_T"),right,low) and safe.opens_lock(&"safe_T"),"safe key stack")
	for master in [false,true]:
		bag = Inventory.new()
		var create := Loot.master_key if master else Loot.restraint_key
		for i in 6:
			check(bag.receive(create.call(),left,low),"receive key %d" % i)
		var stack := bag.item_at(left)
		var extra: Item = create.call()
		check(stack.quantity==6 and not bag.receive(extra,left,low) and bag.receive(extra,right,low),"seventh key requires another slot")
		check(not Inventory.can_stack(extra,Loot.restraint_key() if master else Loot.master_key()),"master key separate")
		for remaining in range(5,0,-1):
			bag.use_held(left)
			check(stack.quantity==remaining and stack.stack_members.size()==remaining-1 and stack.usable(),"consume one key")
		bag.use_held(left)
		check(not bag.item_at(left) and bag.item_at(right)==extra,"remove spent key stack only")
	bag = Inventory.new()
	var drop := Loot.restraint_key()
	check(bag.receive(drop,left,low) and bag.receive(Loot.restraint_key(),left,low),"dropped pair")
	var box := Loot.Fixture.new()
	Loot.redistribute({box:[]},[drop],[],RandomNumberGenerator.new())
	check(box.loot.size()==2 and drop.quantity==1,"custody preserves both enemy drops")
	box.free()

func inventory() -> void:
	var bag := Inventory.new()
	var slot := Inventory.Slot.LEFT_HAND
	var low := Item.Height.LOW
	var tape := Loot.recording(&"kick",2)
	check(bag.receive(tape,slot,low),"receive recording")
	check(bag.receive(Loot.recording(&"punch",2),slot,low),"same rarity, different skill")
	check(not bag.receive(Loot.recording(&"kick",1),slot,low),"other level")
	check(not bag.receive(Loot.document(2),slot,low),"document in recording stack")
	check(tape.quantity==2 and tape.stack_members.size()==1 and tape.documents().is_empty(),"recording identity")
	check(tape.stack_name()=="录像带" and tape.stack_summary().split("\n").size()==2,"mixed recording label")
	var pair := Loot.recording(&"punch",2)
	bag._merge_stack(pair,Loot.recording(&"kick",2))
	check(not bag.receive(pair,slot,low) and tape.quantity==2 and pair.quantity==2,"two pairs cannot merge")
	bag.move_pocket_item(slot,Inventory.Slot.size(),low)
	bag.pocket_used.connect(func():costs+=1)
	bag.can_access_pocket = func(cost): return cost==0
	check(bag.receive(Loot.recording(&"kick",2),slot,low,low,5) and costs==0 and tape.quantity==2,"no mana fallback")
	check(bag.receive(Loot.recording(&"kick",2),slot,low) and costs==1 and tape.quantity==3,"pocket stacking")
	check(tape.stack_summary().contains("×2") and tape.stack_members.size()==2,"repeated skill count")
	check(bag.receive(pair,slot,low) and costs==1 and bag.item_at(slot).quantity==3,"full pocket skipped")
	check(not bag.receive(Loot.recording(&"kick",2),slot,low) and costs==1,"fourth tape rejected")
	for tier in range(1,4):
		var trial := Inventory.new()
		var ids: Array = [Loot.Skills.COMMON,Loot.Skills.UNCOMMON,Loot.Skills.RARE][tier-1]
		for i in 3: check(trial.receive(Loot.recording(ids[i],tier),slot,low),"mixed tapes at grade %d" % tier)
		var fourth := Loot.recording(ids[0],tier)
		check(not trial.receive(fourth,slot,low) and trial.receive(fourth,Inventory.Slot.RIGHT_HAND,low),"fourth tape needs a free slot")
		var rewards := Progress.Cargo.new(trial,&"exit")
		check(rewards.recordings=={ids[0]:2,ids[1]:1,ids[2]:1} and rewards.score==0,"individual recording rewards")
	var other := Inventory.Slot.RIGHT_HAND
	for i in [0,2,4]:
		check(bag.receive(Loot.document(i),other,low),"mixed documents")
	var cargo := Progress.Cargo.new(bag,&"access_基地大门")
	check(cargo.tiers==[1,1,1] and cargo.score==6 and cargo.count==3,"only files pay")
	var categories := {}
	for row in Catalog.entries(Catalog.Page.ITEMS):
		categories[row.item.category()] = true
		check(row.facts.has("稀有度"),"rarity in guide")
	check(categories.size()==4,"catalog categories")
	for tier in range(1,4):
		var counts := [0,0,0]
		for roll in 100: counts[Loot.roll_rarity(tier,roll)-1]+=1
		check(counts==Loot.ODDS[tier-1],"odds boundaries")
		var lucky := [0,0,0]
		for roll in 100: lucky[Loot.roll_rarity(tier,roll,true)-1]+=1
		check(lucky==[counts[0]-5,counts[1],counts[2]+5],"lucky odds boundaries")

		for alert in [0,1,25,40,50,100]:
			for luck in [false,true]:
				var outcomes := [0,0,0]
				for roll in 10000:
					outcomes[Loot.roll_rarity(tier,roll/100.0,luck,alert)-1]+=1
				var base := lucky if luck else counts
				check(outcomes==[100*base[0]-6*alert,100*base[1]+4*alert,100*base[2]+2*alert],"media odds per initial alert")
				var hard_outcomes := [0,0,0]
				for roll in 10000:
					hard_outcomes[Loot.roll_rarity(tier,roll/100.0,luck,alert,true)-1]+=1
				var rare := int(outcomes[2])+1400
				var uncommon := mini(8000-rare,int(outcomes[1])+2400)
				check(hard_outcomes==[10000-rare-uncommon,uncommon,rare],"hardcore adds eight steps before reserves")

func check_stock(box) -> void:
	check(Loot.ROOM_STOCK.has(box.room),"missing room profile "+box.room)
	if box.room=="档案室":
		check(box.loot.any(func(it):return it.document_id!=&""),"archive without paperwork")
	if box.room=="监控室" and box.kind=="safe":
		check(box.loot.any(func(it):return it.recording_id!=&""),"monitor safe without a tape")

func presentation() -> void:
	var seen := {}
	var list := ItemList.new()
	for grade in range(1,4):
		var skill = [Loot.Skills.COMMON,Loot.Skills.UNCOMMON,Loot.Skills.RARE][grade-1][0]
		var tape := Loot.recording(skill,1)
		var file := Loot.document(2*(grade-1))
		for item: Item in [tape,file]:
			check(item.rarity==grade and item.icon and not seen.has(item.icon),"distinct document and recording art per grade")
			seen[item.icon]=true
			var row := list.add_item(item.display_name,item.icon)
			Style.quality_list(list,row,grade)
			check(list.get_item_custom_fg_color(row)==Style.QualityInk[grade],"item list ink")
			for compact in [true,false]:
				var line := preload("res://container_contents.gd").item_row(item.display_name,item.icon,grade,compact)
				check(line.get_child(1).get_theme_color("font_color")==Style.QualityInk[grade],"matching box and survey colors")
				line.free()
	list.free()
	for pair in [[1,6],[2,7],[3,5]]:
		check(Loot.tool(pair[0]).icon!=Loot.tool(pair[1]).icon,"distinct tool variants")
	var stack := Loot.document(0)
	var rare := Loot.document(4)
	stack.stack_members.append(rare)
	check(Style.stack_face(stack)==rare and stack.rarity==Item.Rarity.COMMON,"show top grade without changing score")
	stack.stack_members.clear()
	check(Style.stack_face(stack)==stack,"restore ordinary cover after split")

func themes() -> void:
	var spring := Loot.supply(&"spring")
	check(spring.rarity==Item.Rarity.UNCOMMON and spring.use_method==Item.Binding.Method.PICK and spring.maximum_uses==4 and spring.use_time_factor==3.0,"uncommon lockpick spring")
	check(spring.icon!=Loot.Wire.icon and spring.inspect_model!=Loot.Wire.inspect_model,"spring has unique art")
	var found := false
	seed(177)
	for roll in 100:
		var old := Loot._reward("零件库",Item.Rarity.UNCOMMON,99,Loot.SPRING_REVISION-1)
		check(old.supply_id!=&"spring","legacy stock excludes springs")
		var now := Loot._reward("零件库",Item.Rarity.UNCOMMON,99,Loot.SPRING_REVISION)
		found = found or now.supply_id==&"spring"
	check(found,"spring in parts store")
	for i in Loot.FILES.size():
		var paper := Loot.document(i)
		check(paper.inspect_model!=null and "档案室" in paper.stock_rooms,"file catalog "+paper.display_name)
	for room in Loot.ROOM_STOCK:
		for tier in [1,2,3]:
			if Loot.ROOM_STOCK[room].y:
				var paper := Loot._reward(room,tier,12,Loot.ROOM_STOCK_REVISION)
				check(paper.tier==tier and room in paper.stock_rooms,"local document "+room+str(tier))
			var tool := Loot._reward(room,tier,99,Loot.ROOM_STOCK_REVISION)
			check(tool.tier==tier and room in tool.stock_rooms,"local tool "+room+str(tier))
	var box := Loot.Fixture.new()
	box.room="档案室"
	var first := Loot.document(0)
	var second := Loot.document(2)
	first.stack_members.append(second)
	first.quantity=2
	Loot.redistribute({box:[first,second]},[],[first],RandomNumberGenerator.new())
	check(box.loot.is_empty() and first.quantity==2 and first.stack_members==[second],"no duplicate archive stack on reset")
	box.room="旧工具间"
	box.kind="toolbox"
	var safe := Loot.Fixture.new()
	safe.room=box.room
	safe.kind="safe"
	var wire := Loot.supply(&"wire")
	var picks := Loot.supply(&"picks")
	var rng := RandomNumberGenerator.new()
	rng.seed=37
	for i in 12:
		wire.use_once()
		Loot.redistribute({box:[wire],safe:[picks]},[],[],rng)
		check(box.loot.has(wire) and wire.remaining_uses==2,"custody restores starter wire outside safe")
	safe.free()
	box.free()

func sweep(stage, revision: int) -> void:
	var expected := {}
	for id in Loot.Skills.COMMON: expected[id] = Item.Rarity.COMMON
	if revision >= Loot.UNCOMMON_REVISION:
		for id in Loot.Skills.UNCOMMON: expected[id] = Item.Rarity.UNCOMMON
	if revision >= Loot.RARE_REVISION:
		for id in Loot.Skills.RARE: expected[id] = Item.Rarity.RARE
		check(expected.size()==Loot.RECORDINGS.size() and expected.has_all(Loot.RECORDINGS.keys()),"all skills assigned a recording rarity")
	var totals := [[0,0,0],[0,0,0],[0,0,0]]
	var no_rare := 0
	var empty_archives := 0
	var videos := {}
	var required := {}
	for gate in stage.new_doors:
		required[gate.access_code if "access_code" in gate else gate.lock_kind] = true
	for box in stage.containers:
		if box.kind=="safe": required[box.door.lock_kind] = true
	for i in 500:
		seed(i)
		for box in stage.containers: box.loot.clear()
		# Replay the same rolls before the four fixed devices and optional bonus.
		Loot._fill_boxes(stage.containers,stage.card_rooms,revision,false)
		var lengths := {}
		var rolled_rare := false
		for box in stage.containers:
			lengths[box]=box.loot.size()
			if revision>=Loot.ROOM_STOCK_REVISION:check_stock(box)
			for item in box.loot:
				if item.rarity==Item.Rarity.RARE: rolled_rare=true
			box.loot.clear()
		seed(i)
		var safe := Loot.populate(stage.containers,stage.card_rooms,revision)
		if not stage.containers.any(func(box):return box.room=="档案室" and box.loot.any(func(it):return it.document_id!=&"")):
			empty_archives+=1
		var devices := [0,0,0]
		var bonus := 0
		for box in stage.containers:
			var seen := false
			for extra in box.loot.slice(lengths[box]):
				if extra is Loot.Remote:
					check(not seen,"remote boxes must differ")
					seen=true
					devices[extra.rarity-1]+=1
				else:
					check(extra.rarity==Item.Rarity.RARE and (extra.document_id != &"" or (revision>=Loot.RARE_REVISION and extra.recording_id in Loot.Skills.RARE)),"bonus type")
					bonus+=1
			box.loot.resize(lengths[box])
		check(devices==[3,0,1],"remote count")
		check(bonus==int(not rolled_rare),"guarantee only on dry rolls")
		var keys := {}
		var rare := false
		# A random wire is identical to the guaranteed one. Only discount a leading
		# wire from a box with at least one other reward, preferring a three-item box.
		var start: Item
		var largest := 1
		for box in stage.containers:
			if box.room!="旧工具间" or box.kind=="safe": continue
			var head: Item = box.loot.front()
			if head.supply_id!=&"wire": continue
			var size: int = box.loot.filter(func(it): return not required.has(it.key_for)).size()
			if size>largest:
				start = head
				largest = size
		for box in stage.containers:
			var rewards := 0
			for item: Item in box.loot:
				if item.rarity==Item.Rarity.RARE: rare=true
				if item.is_room_key() or String(item.key_for).begins_with("safe_"):
					check(not keys.has(item.key_for),"duplicate credential")
					keys[item.key_for] = true
					check(item.key_for!=Loot.room_lock_id(box.room) and item.key_for!=stage.card_rooms.get(box.room),"self key")
					if item.key_for==stage.exit_gate.access_code: check(box==safe,"exit safe")
					elif String(item.key_for).begins_with("safe_"):
						check(box.kind!="safe" and not String(item.key_for).begins_with("safe_"+box.room+"_"),"safe loop")
					continue
				if item==start: continue
				rewards += 1
				totals[box.tier-1][item.rarity-1] += 1
				if item.recording_id:
					check(expected.get(item.recording_id)==item.rarity,"recording ID and rarity for layout %d" % revision)
					videos[item.recording_id] = true
			check(rewards in [1,2],"random slots %s %d roll %d" % [box.room,rewards,i])
		check(start and keys.size()==required.size() and keys.has_all(required.keys()),"required items")
		if not rare: no_rare+=1
	check(no_rare>0 and no_rare<500,"both guarantee branches")
	check(videos.has_all(expected.keys()),"all recordings for layout %d" % revision)
	for i in 3:
		var count:int=totals[i][0]+totals[i][1]+totals[i][2]
		if count==0: continue
		for j in 3:
			var p:float=Loot.ODDS[i][j]/100.0
			check(absf(totals[i][j]-count*p)<6*sqrt(count*p*(1-p)),"sample distribution")
	print("Layout ",revision,": 500 rolls on ",stage.containers.size()," containers: ",totals," bonus runs: ",no_rare," empty archives: ",empty_archives)

func run() -> void:
	key_stacks()
	inventory()
	presentation()
	themes()
	var play: String = ProjectSettings.get_setting_with_override("application/run/play_scene")
	for revision in [7,Loot.RARITY_REVISION,Loot.REMOTE_REVISION,Loot.SKILL_REVISION,Loot.UNCOMMON_REVISION,Loot.RARE_REVISION,Loot.GARTER_REVISION,Loot.ROOM_STOCK_REVISION]:
		var stage = load(play).instantiate()
		stage.layout_revision = revision
		if revision==Loot.ROOM_STOCK_REVISION: stage.get_node("Player").build.points=Vector3i(4,3,5)
		seed(893)
		root.add_child(stage)
		current_scene = stage
		await physics_frame
		var bag = stage.player.inventory
		var tape := Loot.recording(&"kick",2)
		bag.pockets[0] = tape
		bag._merge_stack(tape,Loot.recording(&"kick",2))
		bag._merge_stack(tape,Loot.recording(&"punch",2))
		var sensed = stage.perception._summarize([tape,Loot.recording(&"kick",3)])
		check(sensed.items.size()==3 and sensed.items[0].count==2,"sensed recording groups")
		var row = preload("res://container_contents.gd").item_row(tape.inventory_label(),tape.icon,tape.rarity)
		check(row.get_child(-1).text=="罕见","recording badge")
		row.free()
		var codes := []
		if revision==Loot.ROOM_STOCK_REVISION:
			for box in stage.containers:
				for key in box.loot.duplicate():
					if not String(key.key_for).begins_with("room_") or codes.size()>=6: continue
					check(bag.receive(key,Inventory.Slot.LEFT_HAND,Item.Height.LOW),"pick up room key")
					codes.append(key.key_for)
					box.loot.erase(key)
			check(codes.size()>=2,"multiple room keys in layout")
			bag.move_pocket_item(Inventory.Slot.LEFT_HAND,Inventory.Slot.size()+1,Item.Height.LOW)
		var fingerprint := []
		for box in stage.containers: fingerprint.append(box.loot.map(func(item):return item.display_name))
		var data := State.capture(stage)
		data.erase("initial_alert") # Older runs have no bonus.
		check(Slots.load_run(self,bytes_to_var(var_to_bytes(data))),"load")
		await scene_changed
		await physics_frame
		stage = current_scene
		check(not has_meta(&"load_error") and stage.layout_revision==revision,"layout version")
		var copy: Item = stage.player.inventory.pockets[0]
		check(copy.icon==Loot.Tapes[1],"tape cover after load")
		check(copy.recording_id==&"kick" and copy.tier==2 and copy.quantity==3 and copy.stack_members[0].recording_id==copy.recording_id and copy.stack_members[1].recording_id==&"punch","tape load")
		for i in stage.containers.size():
			check(fingerprint[i]==stage.containers[i].loot.map(func(item):return item.display_name),"stock replay")
		stage.reset_after_custody()
		if not codes.is_empty():
			var keys: Item = stage.player.inventory.pockets[1]
			check(keys and keys.quantity==codes.size() and codes.all(keys.opens_lock),"room keys after load and custody")
		check(copy.quantity==3 and stage.player.inventory.pockets[0]==copy,"custody retains recording stack")
		for box in stage.containers:
			if revision>=Loot.ROOM_STOCK_REVISION: check_stock(box)
			check(not box.loot.has(copy) and not copy.stack_members.any(func(member):return box.loot.has(member)),"no duplicated recording")
		if revision>=Loot.SKILL_REVISION: sweep(stage,revision)
		unload_current_scene()
		await process_frame
	await create_timer(0.6).timeout
	print("RARITY failures ",failures)
	quit(int(failures>0))
