extends RefCounted

const Item = preload("res://items/item.gd")
const Fixture = preload("res://search_fixture.gd")
const Wire = preload("res://items/slender_wire.tres")
const Saw = preload("res://items/rusty_saw.tres")
const Knife = preload("res://items/sharp_knife.tres")
const Oil = preload("res://items/squeeze_oil.tres")
const Card = preload("res://items/exit_keycard.tres")
const Key = preload("res://items/cell_door_key.tres")
const BindingKey = preload("res://items/restraint_key.tres")
const Papers := [preload("res://items/file_silver.svg"), preload("res://items/file_azure.svg"), preload("res://items/file_gold.svg")]
const Tapes := [preload("res://items/tape_silver.svg"), preload("res://items/tape_azure.svg"), preload("res://items/tape_gold.svg")]
const Needle := preload("res://items/needle.tres")
const Capsule = preload("res://items/shock_capsule.tres")
const Remote := preload("res://items/remote.gd")
const RARITY_REVISION := 8
const REMOTE_REVISION := 9
const SKILL_REVISION := 10
const UNCOMMON_REVISION := 11
const RARE_REVISION := 12
const GARTER_REVISION := 13
const ROOM_STOCK_REVISION := 14
const Vaults := preload("res://factory/vaults.gd")
const Skills := preload("res://player/skills.gd")
const RECORDINGS := Skills.NAMES
const LEGACY_RECORDINGS := {&"punch":"近身打", &"kick":"飞踢"}
# Per random slot, in percent. Mandatory credentials and the starting wire are separate.
const VIDEO_END := 12
const MEDIA_END := 35
const TOOL_START := 84
# Percentages for recordings, documents and dedicated tools. The remainder
# uses the shared utility pool (including keys and equipment at uncommon).
const ROOM_STOCK := {
	"档案室": Vector3i(15,70,0), "监控室": Vector3i(40,25,0),
	"旧工具间": Vector3i(5,5,55), "零件库": Vector3i(5,10,50),
	"清洁杂物间": Vector3i(4,6,55), "旧件间": Vector3i(5,20,40),
	"束具加工间": Vector3i(5,20,45), "机体装配间": Vector3i(8,22,35),
	"机体测试间": Vector3i(20,40,5), "整机测试间": Vector3i(20,40,5),
	"试制间": Vector3i(12,35,20), "员工休息室": Vector3i(35,0,10),
	"退件库": Vector3i(5,40,15), "暂存间": Vector3i(5,30,15),
	"包装杂物间": Vector3i(5,35,20), "发货间": Vector3i(5,40,15)
}
const ODDS := [[80,19,1], [55,40,5], [30,55,15]]
const TOOL_ICONS := {
	1:preload("res://items/shears.svg"), 3:preload("res://items/oil_pack.svg"),
	6:preload("res://items/tailor_shears.svg"), 7:preload("res://items/pick_set.svg")}

# Template, name, uses, effect, time, eligible rooms.
const Supplies := preload("res://player/star_pool.gd")
const TOOLS = [
	[Saw,"生锈的锯条",3,.05,1.,["旧工具间","旧件间","退件库"]],
	[Knife,"剪刀",5,.05,1.,["包装杂物间","发货间","员工休息室"]],
	[Wire,"细长的铁丝",1,0.,4.,["旧工具间","旧件间","退件库"]],
	[Oil,"小袋润滑油",1,.1,1.,["零件库","暂存间","清洁杂物间"]],
	[Knife,"锋利的小刀",10,.1,1.,["旧工具间","零件库","机体装配间"]],
	[Oil,"挤压型润滑油",3,.1,1.,["机体装配间","机体测试间","束具加工间"]],
	[Knife,"裁皮剪",8,.15,1.,["束具加工间","试制间"]],
	[Wire,"开锁工具组",3,0.,2.,["试制间","整机测试间"]]]
# Extra matches for tiers without a local tool in the original table.
const EXTRA_TOOL_ROOMS := [
	["机体装配间"], ["束具加工间","监控室","档案室","试制间","暂存间"],
	["零件库","整机测试间","机体测试间"], ["机体装配间"],
	["退件库","旧件间","包装杂物间","发货间","员工休息室","暂存间","监控室","档案室"],
	["试制间","整机测试间","清洁杂物间"],
	["包装杂物间","发货间","暂存间","员工休息室"],
	["旧工具间","零件库","退件库","旧件间","机体测试间","机体装配间","监控室","档案室","清洁杂物间"]]

static func tool_rooms(index:int)->Array:
	return TOOLS[index][5]+EXTRA_TOOL_ROOMS[index]

const VARIANT_MODELS = {
	1: preload("res://pixel_top/models/scissors.glb"),
	3: preload("res://pixel_top/models/oil-pouch.glb"),
	6: preload("res://pixel_top/models/leather-shears.glb"),
	7: preload("res://pixel_top/models/pick-kit.glb")
}
const FILES = [
	[&"packing","装箱单",["包装杂物间","暂存间","发货间"]],
	[&"returns","退件单",["退件库","旧件间"]],
	[&"test","机体测试记录",["机体测试间","整机测试间"]],
	[&"inspection","锁扣检验单",["束具加工间","试制间"]],
	[&"drone","无人机装配图",["机体装配间","档案室"]],
	[&"latch","锁扣设计图",["试制间","档案室"]],
	# Additional forms share the tier and inspection model of the indicated original.
	[&"work_order","生产工单",["机体装配间","束具加工间","试制间","零件库"],0],
	[&"test_order","试机单",["机体测试间","整机测试间"],1],
	[&"shift","交接班记录",["监控室","旧工具间","清洁杂物间"],1],
	[&"ledger","出入库台账",["退件库","暂存间","包装杂物间","发货间","旧件间","零件库"],3],
	[&"service","设备检修记录",["监控室","机体装配间","旧工具间","清洁杂物间"],2],
	[&"shipping","出货计划表",["退件库","暂存间","包装杂物间","发货间"],5],
	[&"overhaul","大修方案",["旧工具间","清洁杂物间","旧件间","零件库","监控室"],4]]
const ORIGINAL_FILES := 6

static func _form(index:int)->int:
	return index if index<ORIGINAL_FILES else FILES[index][3]

static func file_rooms(index:int)->Array:
	var rooms:Array=FILES[index][2]
	match FILES[index][0]:
		&"drone": rooms=rooms+["机体测试间","整机测试间"]
		&"latch": rooms=rooms+["束具加工间"]
	return rooms if "档案室" in rooms else rooms+["档案室"]

static func garter()->Item:
	var item:=Item.new()
	item.is_garter=true
	item.display_name="腿环"
	item.rarity=Item.Rarity.UNCOMMON
	item.tier=2
	item.icon=preload("res://items/garter.svg")
	item.installable=false
	item.reusable=true
	item.inspection_note="大腿根空着时，可用手戴上腿环，增加两格收纳。腿环被替换时，环和物品一起落地。"
	return item

static func tool(index:int)->Item:
	var spec:Array=TOOLS[index]
	var item:Item=spec[0].duplicate()
	if VARIANT_MODELS.has(index):
		item.inspection_note=""
		item.inspect_model=VARIANT_MODELS[index]
		item.pixel_inspection=true
	item.supply_id=Supplies.TOOLS[index]
	item.stock_rooms=tool_rooms(index)
	item.display_name=spec[1]
	item.tier=1 if index<4 else (2 if index<6 else 3)
	item.rarity=item.tier as Item.Rarity
	item.maximum_uses=spec[2]
	item.effect_fraction=spec[3]
	item.use_time_factor=spec[4]
	if TOOL_ICONS.has(index): item.icon=TOOL_ICONS[index]
	return item

static func document(index:int)->Item:
	var item:=Item.new()
	var form:=_form(index)
	item.tier=1+floori(form/2.)
	item.rarity=item.tier as Item.Rarity
	item.stock_rooms=file_rooms(index)
	item.document_id=FILES[index][0]
	item.display_name=FILES[index][1]
	item.icon=Papers[item.rarity-1]
	item.inspect_model=load("res://pixel_top/models/doc-%s.glb" % FILES[form][0])
	item.pixel_inspection=true
	item.installable=false
	return item

static func recording(skill:StringName,level:int)->Item:
	var item:=Item.new()
	item.recording_id=skill
	if RECORDINGS.has(skill): level=Skills.group(skill)+1
	item.tier=level
	item.rarity=level as Item.Rarity
	if RECORDINGS.has(skill):
		item.display_name="%s录像带" % RECORDINGS[skill]
		item.inspection_note="带出这盘录像带可学习或升级「%s」。" % RECORDINGS[skill]
	else:
		item.display_name="%s录像带·%d级" % [LEGACY_RECORDINGS[skill],level]
	item.icon=Tapes[item.rarity-1]
	item.installable=false
	return item

static func place(bins:Array, item:Item, eligible:Array, excluded:Array=[])->Fixture:
	var best:Fixture
	for bin:Fixture in bins:
		if (not eligible.is_empty() and bin.room not in eligible) or bin.room in excluded:continue
		if not best or bin.loot.size()<best.loot.size():best=bin
	assert(best != null)
	best.loot.append(item)
	return best

static func restraint_key()->Item:
	var key:Item=BindingKey.duplicate()
	key.tier=2
	key.supply_id=&"binding_key"
	return key

static func master_key()->Item:
	var key:=restraint_key()
	key.supply_id=&"master_key"
	key.display_name="万能钥匙"
	key.icon=preload("res://items/master_key.svg")
	key.key_for=&""
	key.tier=3
	key.rarity=Item.Rarity.RARE
	key.inspection_note="万能钥匙能开一把普通门锁、保险柜锁或拘束具锁。刷卡门仍需钥匙卡。"
	return key

static func supply(id:StringName)->Item:
	match id:
		&"capsule": return Capsule.duplicate()
		&"binding_key": return restraint_key()
		&"master_key": return master_key()
	if id in Supplies.CARDS:
		var card:=access_card(String(id).trim_prefix("access_"),id)
		card.rarity=Item.Rarity.RARE
		card.icon=preload("res://items/star_archive.svg") if id==&"access_档案室" else preload("res://items/star_monitor.svg")
		return card
	var index:=Supplies.TOOLS.find(id)
	return tool(index) if index>=0 else null

static func stocked(key:String)->Item:
	var item:=supply(key.get_slice("/",0))
	if not item:return null
	item.uses_spent=key.get_slice("/",1).to_int()
	return item if item.uses_spent>=0 and item.remaining_uses>0 else null

static func enemy_key(rng:RandomNumberGenerator)->Item:
	return master_key() if rng.randf()<0.2 else restraint_key()

static func access_card(room:String,code:StringName)->Item:
	var card:Item=Card.duplicate()
	card.tier=3 if room in ["东侧大门","基地大门"] else 2
	card.display_name=room+"钥匙卡"
	card.inspection_note=""
	card.key_for=code
	return card

# Hundredths of a percentage point, taken from the common share.
static func media_bonus(initial_alert:int)->Vector2i:
	return Vector2i(4,2)*clampi(initial_alert,0,100)

static func roll_rarity(box_tier:int, roll:float, lucky:=false, media_alert:=0, hardcore:=false)->Item.Rarity:
	var odds:Array=ODDS[box_tier-1]
	var bonus:=media_bonus(media_alert)
	var multiplier:=2 if hardcore else 1
	var rare:int=(odds[2]*100+bonus.y+(500 if lucky else 0))*multiplier
	var uncommon:int=(odds[1]*100+bonus.x)*multiplier
	# Allocate rare first. Uncommon can only take the remaining share.
	var draw:=roundi(roll*100)
	if draw>=10000-rare: return Item.Rarity.RARE
	if draw>=10000-rare-uncommon: return Item.Rarity.UNCOMMON
	return Item.Rarity.COMMON

# Prefer local stock within the chosen rarity. Never reroll the rarity for an empty local pool.
static func _local_index(room:String, specs:Array, first:int, end:int, themed_tools:=false)->int:
	var local:=[]
	for i in range(first,end):
		var rooms:Array=tool_rooms(i) if themed_tools else specs[i].back()
		if room in rooms: local.append(i)
	return randi_range(first,end-1) if local.is_empty() else local.pick_random()

static func _paperwork(room:String, rarity:Item.Rarity, revision:int)->Item:
	if revision>=ROOM_STOCK_REVISION:
		var forms:=[]
		for i in FILES.size():
			if 1+floori(_form(i)/2.)==rarity and room in file_rooms(i): forms.append(i)
		if not forms.is_empty(): return document(forms.pick_random())
	return document(_local_index(room,FILES,2*rarity-2,2*rarity))

# Map room weights into the existing reward bands before applying the alert bonus.
static func _room_roll(box:Fixture, slot:int, roll:int)->int:
	if box.room=="档案室" and slot==0: return VIDEO_END
	if box.room=="监控室" and box.kind=="safe" and slot==0: return 0
	if not ROOM_STOCK.has(box.room): return roll
	var weights:Vector3i=ROOM_STOCK[box.room]
	if roll<weights.x: return 0
	if roll<weights.x+weights.y: return VIDEO_END
	if roll<weights.x+weights.y+weights.z: return TOOL_START
	return randi_range(MEDIA_END,TOOL_START-1)

static func _reward(room:String, rarity:Item.Rarity, roll:int, revision:int)->Item:
	if roll<VIDEO_END:
		if revision<SKILL_REVISION: return recording(LEGACY_RECORDINGS.keys().pick_random(),rarity)
		if revision>=RARE_REVISION and rarity==Item.Rarity.RARE: return recording(Skills.RARE.pick_random(),rarity)
		if rarity==Item.Rarity.COMMON: return recording(Skills.COMMON.pick_random(),rarity)
		if revision>=UNCOMMON_REVISION and rarity==Item.Rarity.UNCOMMON:
			return recording(Skills.UNCOMMON.pick_random(),rarity)
	if roll<MEDIA_END: return _paperwork(room,rarity,revision)
	if rarity==Item.Rarity.UNCOMMON:
		if roll<57: return Capsule.duplicate()
		if roll<74: return restraint_key()
		if revision>=GARTER_REVISION and roll<TOOL_START: return garter()
	var start:int=[0,4,6][rarity-1]
	var end:int=[4,6,8][rarity-1]
	return tool(_local_index(room,TOOLS,start,end,revision>=ROOM_STOCK_REVISION))

static func populate(bins:Array, gates:Dictionary, revision:=Vaults.REVISION, debug_card:=false, lucky:=false, initial_alert:=0, hardcore:=false)->Fixture:
	if revision<RARITY_REVISION:
		return _legacy_stock(bins,gates,revision<4,debug_card)
	var ordinary:=bins.filter(func(box):return box.passcode.is_empty())
	var stock:=_fill_boxes(ordinary,gates,revision,debug_card,lucky,initial_alert,hardcore)
	var shuffled:Array=stock.bins
	if revision>=REMOTE_REVISION:
		# Keep the legacy draw sequence for indexed saves.
		if revision<Vaults.REVISION and not stock.has_rare:
			var box:=_weighted_box(shuffled,Item.Rarity.RARE)
			if (revision<SKILL_REVISION or revision>=RARE_REVISION) and randi()%2:
				var options:Array=Skills.RARE if revision>=RARE_REVISION else LEGACY_RECORDINGS.keys()
				box.loot.append(recording(options.pick_random(),3))
			else:
				box.loot.append(_paperwork(box.room,Item.Rarity.RARE,revision))
		var candidates:=shuffled.duplicate()
		for i in 4:
			var remote:=Remote.new(i==0)
			if candidates.is_empty(): candidates=shuffled.duplicate()
			var box:=_weighted_box(candidates,remote.rarity)
			box.loot.append(remote)
			candidates.erase(box)
	for box:Fixture in bins:
		if box.passcode.is_empty():continue
		for i in (2 if initial_alert>=90 else 1):
			var roll:=_room_roll(box,i,randi_range(0,99))
			box.loot.append(_reward(box.room,Item.Rarity.RARE,roll,revision))
	return stock.exit_safe

static func _fill_boxes(bins:Array,gates:Dictionary,revision:int,debug_card:bool,lucky:=false,initial_alert:=0,hardcore:=false)->Dictionary:
	var has_rare:=false
	var exit_safe:Fixture
	var shuffled:=bins.duplicate()
	shuffled.shuffle()
	for box:Fixture in shuffled:
		if box.room=="监控室" and box.kind=="safe": exit_safe=box
		var count:=2 if randf()<0.6 else 1
		for i in count:
			# Keep the original draw order and integer rolls for old saves.
			var roll:=randi_range(0,9999)/100.0 if initial_alert>0 else float(randi_range(0,99))
			var category:=randi_range(0,99)
			if revision>=ROOM_STOCK_REVISION: category=_room_roll(box,i,category)
			var rarity:=roll_rarity(box.tier,roll,lucky and revision>=RARE_REVISION,initial_alert if category<MEDIA_END else 0,hardcore)
			has_rare=has_rare or rarity==Item.Rarity.RARE
			box.loot.append(_reward(box.room,rarity,category,revision))
	# Preserve the key chain independently of slot rolls, even in a run with no rares.
	var blocked:=gates.keys()+["员工休息室"]
	for room:String in gates:
		if room=="基地大门":
			if not debug_card: exit_safe.loot.push_front(access_card(room,gates[room]))
		else:
			place(shuffled,access_card(room,gates[room]),[],blocked)
	place_keys(shuffled,gates)
	return {"has_rare":has_rare,"bins":shuffled,"exit_safe":exit_safe}

static func _weighted_box(bins:Array,rarity:Item.Rarity)->Fixture:
	var total:=0
	for box:Fixture in bins: total+=ODDS[box.tier-1][rarity-1]
	var roll:=randi_range(0,total-1)
	for box:Fixture in bins:
		roll-=ODDS[box.tier-1][rarity-1]
		if roll<0: return box
	return bins.back()

# Saves before revision 8 index their items, springs and hooks by the old random sequence.
static func _legacy_stock(bins:Array, gates:Dictionary, legacy:bool, debug_card:bool)->Fixture:
	var exit_safe:Fixture
	var shuffled:=bins.duplicate()
	shuffled.shuffle()
	var premium_files:=[4,5]
	premium_files.shuffle()
	for bin:Fixture in shuffled:
		if bin.room=="监控室" and bin.kind=="safe":
			exit_safe=bin
		if bin.tier==3:
			bin.loot.append(document(premium_files.pop_back()) if not premium_files.is_empty() else tool(7))
	for index:int in premium_files:place(shuffled,document(index),FILES[index][2])
	for index in [0,0,1,1,2,3]:place(shuffled,document(index),FILES[index][2])
	var blocked:=gates.keys()
	blocked.append("员工休息室")
	for room:String in gates:
		var excluded:=blocked.duplicate()
		# Older saves index their item records by the original seeded placement.
		if not legacy and debug_card and room in ["东侧大门","基地大门"]:continue
		for copy in (randi_range(1,2) if legacy else 1):
			var card:=access_card(room,gates[room])
			if room in ["东侧大门","基地大门"] and exit_safe:
				exit_safe.loot.push_front(card)
			else:
				excluded.append(place(shuffled,card,[],excluded).room)
	for i in randi_range(2,3):
		place(shuffled,restraint_key(),["束具加工间","试制间","退件库"])
	for i in [6,7]:place(shuffled,tool(i),TOOLS[i][5])
	var count:=0
	for bin:Fixture in shuffled:count+=bin.loot.size()
	var budget:=roundi(bins.size()*1.6)
	while count<budget or shuffled.any(func(bin):return bin.loot.is_empty()):
		var best:Fixture=shuffled[0]
		for bin:Fixture in shuffled:
			if bin.loot.size()<best.loot.size():best=bin
		var choices:Array=[]
		for i in 6:
			if best.room in TOOLS[i][5]:choices.append(i)
		if choices.is_empty():
			# Local paperwork also fills archive and laboratory shelves.
			var local:Array=[]
			for i in ORIGINAL_FILES:
				if best.room in FILES[i][2]:local.append(i)
			if local.is_empty():best.loot.append(tool(2))
			else:best.loot.append(document(local.pick_random()))
		else:best.loot.append(tool(choices.pick_random()))
		count+=1
	place_keys(shuffled,gates)
	var drops := bins.duplicate()
	drops.shuffle()
	for bin:Fixture in drops.slice(0,randi_range(3,5)):
		bin.loot.append(preload("res://items/shock_capsule.tres").duplicate())
	return exit_safe

static func _restock_weight(item:Item, room:String)->float:
	if item.recording_id:
		var weights:Vector3i=ROOM_STOCK.get(room,Vector3i(12,23,0))
		return weights.x/12.0
	if item.stock_rooms.is_empty():return 1.0
	return 12.0 if room in item.stock_rooms else 0.25

# Reserve real copies before distributing the rest. Never duplicate protected stacks.
static func _reserve_media(bins:Array, items:Array, keep:Dictionary)->Dictionary:
	var reserved:={}
	for box:Fixture in bins:
		var archive:=box.room=="档案室"
		if not archive and not (box.room=="监控室" and box.kind=="safe"):continue
		var best:Item
		for item:Item in items:
			if keep.has(item) or reserved.has(item):continue
			if not (item.document_id if archive else item.recording_id):continue
			if not best or absi(item.rarity-box.tier)<absi(best.rarity-box.tier):best=item
		if best:reserved[best]=box
	return reserved

# Room credentials stay where they were left. Each other item has one owner,
# even when a stack member belongs to both the initial stock and a carried stack.
static func redistribute(stock:Dictionary, loose:Array, retained:Array, rng:RandomNumberGenerator)->void:
	var keep:Dictionary={}
	for item:Item in retained:
		if not item:continue
		keep[item]=true
		for file in item.stack_members:keep[file]=true
	var bins:=stock.keys().filter(func(box):return box.passcode.is_empty())
	var pool:Dictionary={}
	for box:Fixture in stock:
		# Only the original stock is replenished.
		for item:Item in stock[box]:
			if not keep.has(item):item.uses_spent=0
		for item:Item in stock[box]+box.loot:
			if not item.is_room_key():pool[item]=true
		box.loot=box.loot.filter(func(item):return item.is_room_key())
	for item:Item in loose:
		if not item.is_room_key():pool[item]=true
	var items:=pool.keys()
	# Reserve the vault stock before rolling ordinary bins. Protected copies stay with their owner.
	var reserved:={}
	for box:Fixture in stock:
		if box.passcode.is_empty():continue
		for original:Item in stock[box]:
			if not keep.has(original):reserved[original]=box
	for box:Fixture in stock:
		if box.passcode.is_empty():continue
		for original:Item in stock[box]:
			if not keep.has(original):continue
			for other:Item in items:
				if other.rarity==Item.Rarity.RARE and not keep.has(other) and not reserved.has(other):
					reserved[other]=box
					break
	reserved.merge(_reserve_media(bins,items,keep.merged(reserved)))
	var starter:=false
	for i in range(items.size()-1,-1,-1):
		var j:=rng.randi_range(0,i)
		var item:Item=items[j]
		items[j]=items[i]
		if keep.has(item):continue
		item.stack_members.clear()
		item.quantity=1
		item.height=Item.Height.LOW
		if reserved.has(item):
			reserved[item].loot.append(item)
			continue
		# Keep an escape tool accessible after the cell is locked again.
		var wire:=not starter and item.use_method==Item.Binding.Method.PICK and item.maximum_uses==1
		var safe_key:=String(item.key_for).begins_with("safe_")
		var chosen:Fixture
		var total:=0.0
		for box:Fixture in bins:
			if wire and (box.room!="旧工具间" or box.kind=="safe"):continue
			if safe_key and box.kind=="safe":continue
			var affinity:float=[8.0,2.0,1.0][absi(box.tier-item.rarity)]
			var weight:=_restock_weight(item,box.room)*affinity/pow(1.0+box.loot.size(),2)
			total+=weight
			if rng.randf()*total<weight:chosen=box
		chosen.loot.append(item)
		starter=starter or wire

static func room_lock_id(room:String)->StringName:
	return StringName("room_"+room)

static func key_for(label:String,lock_id:StringName)->Item:
	var key:Item=Key.duplicate()
	key.display_name=label+"钥匙"
	key.key_for=lock_id
	key.inspection_note=""
	return key

static func place_keys(bins:Array,gates:Dictionary)->void:
	const START:="旧工具间"
	var open_bins:Array=[]
	var next_rooms:Array[String]=[]
	var accessible:Array[String]=[START]
	for bin:Fixture in bins:
		if bin.kind!="safe":
			open_bins.append(bin)
		if bin.room!=START and not gates.has(bin.room) and bin.room not in next_rooms:
			next_rooms.append(bin.room)
	next_rooms.shuffle()
	for bin:Fixture in open_bins:
		if bin.room==START:
			bin.loot.push_front(tool(2))
			break
	for room:String in next_rooms:
		place(open_bins,key_for(room,room_lock_id(room)),accessible)
		accessible.append(room)
	place(open_bins,key_for(START,room_lock_id(START)),accessible,[START])
	for bin:Fixture in bins:
		if bin.kind=="safe":
			place(open_bins,key_for(bin.title(),bin.door.lock_kind),accessible,[bin.room])
