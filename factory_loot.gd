extends RefCounted

const Terms := preload("res://factory/terms.gd")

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
const GARTER_QUOTA_REVISION := 16
const SUPPLY_REVISION := 17
const RANDOM_SUPPLY_REVISION := 18
const RELIC_REVISION := 19
const SPRING_REVISION := 21
const COMMON_MEDIA_REVISION := 23
const BINS_PER_EXTRA_SUPPLY := 2
const Vaults := preload("res://factory/vaults.gd")
const Skills := preload("res://player/skills.gd")
static var RECORDINGS := _recording_names()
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
# Fixed placements retain their original box preferences.
const PLACEMENT_WEIGHTS := [[80,19,1], [57,40,3], [35,55,10]]
const ODDS := [[69,30,1], [57,40,3], [35,55,10]]
const TOOL_ICONS := {
	1:preload("res://items/shears.svg"), 3:preload("res://items/oil_pack.svg"),
	6:preload("res://items/tailor_shears.svg"), 7:preload("res://items/pick_set.svg"),
	8:preload("res://items/straight_spring.svg")}

# Template, name, uses, effect, time, eligible rooms.
const Supplies := preload("res://player/star_pool.gd")
const TOOLS = [
	[Saw,"生锈的锯条",3,.05,1.,["旧工具间","旧件间","退件库"]],
	[Knife,"剪刀",5,.05,1.,["包装杂物间","发货间","员工休息室"]],
	[Wire,"细长的铁丝",2,0.,4.,["旧工具间","旧件间","退件库"]],
	[Oil,"小袋润滑油",1,.1,1.,["零件库","暂存间","清洁杂物间"]],
	[Knife,"锋利的小刀",6,.1,1.,["旧工具间","零件库","机体装配间"]],
	[Oil,"挤压型润滑油",3,.1,1.,["机体装配间","机体测试间","束具加工间"]],
	[Knife,"裁皮剪",6,.15,1.,["束具加工间","试制间"]],
	[Wire,"开锁工具组",6,0.,2.,["试制间","整机测试间"]],
	[Wire,"掰直的弹簧",4,0.,3.,["旧工具间","零件库","旧件间","机体装配间","退件库","束具加工间"]]]
# Extra matches for tiers without a local tool in the original table.
const EXTRA_TOOL_ROOMS := [
	["机体装配间"], ["束具加工间","监控室","档案室","试制间","暂存间"],
	["零件库","整机测试间","机体测试间"], ["机体装配间"],
	["退件库","旧件间","包装杂物间","发货间","员工休息室","暂存间","监控室","档案室"],
	["试制间","整机测试间","清洁杂物间"],
	["包装杂物间","发货间","暂存间","员工休息室"],
	["旧工具间","零件库","退件库","旧件间","机体测试间","机体装配间","监控室","档案室","清洁杂物间"],
	["试制间","清洁杂物间"]]

static func tool_rooms(index:int)->Array:
	return TOOLS[index][5]+EXTRA_TOOL_ROOMS[index]

const VARIANT_MODELS = {
	1: preload("res://items/models/gear/scissors.glb"),
	3: preload("res://items/models/gear/oil_pouch.glb"),
	6: preload("res://items/models/gear/leather_shears.glb"),
	7: preload("res://items/models/gear/pick_kit.glb"),
	8: preload("res://items/models/gear/straight_spring.glb")
}
const FILES = [
	[&"packing","装箱单",["包装杂物间","暂存间","发货间"]],
	[&"returns","退件单",["退件库","旧件间"]],
	[&"test","机体测试记录",["机体测试间","整机测试间"]],
	[&"inspection","锁扣检验单",["束具加工间","试制间"]],
	[&"drone","无人机装配图",["机体装配间","档案室"]],
	[&"latch","锁扣设计图",["试制间","档案室"]],
	# Additional forms share the tier of the indicated original.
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

static func relic(kind:Item.Relic)->Item:
	var item:=Item.new()
	item.relic=kind
	item.rarity=Item.Rarity.RARE
	item.tier=3
	item.reusable=true
	item.installable=false
	if kind==Item.Relic.ORB:
		item.display_name="林肯法球"
		item.icon=preload("res://items/lincoln_orb.svg")
		item.inspect_model=preload("res://items/models/gear/lincoln_orb.glb")
		item.inspection_note="每 5 秒恢复 1 点魔力，每 12 秒获得 1 次闪避。最多保留 1 次，优先消耗。放入空间背包后失效。"
	else:
		item.display_name="闪烁匕首"
		item.icon=preload("res://items/blink_dagger.svg")
		item.inspect_model=preload("res://items/models/gear/blink_dagger.glb")
		item.inspection_note="闪现冷却缩短至 15 秒。就绪时受伤或被戴上拘束具，闪现禁用 3 秒，重复触发会刷新。放入空间背包后失效。"
	return item

static func garter()->Item:
	var item:=Item.new()
	item.is_garter=true
	item.inspect_model=preload("res://items/models/gear/garter.glb")
	item.display_name="腿环"
	item.rarity=Item.Rarity.UNCOMMON
	item.tier=2
	item.icon=preload("res://items/garter.svg")
	item.installable=false
	item.reusable=true
	item.inspection_note="大腿根空着时可戴上腿环，增加 2 格收纳。"
	return item

static func tool(index:int)->Item:
	var spec:Array=TOOLS[index]
	var item:Item=spec[0].duplicate()
	if VARIANT_MODELS.has(index):
		item.inspection_note=""
		item.inspect_model=VARIANT_MODELS[index]
	item.supply_id=Supplies.TOOLS[index]
	item.stock_rooms=tool_rooms(index)
	item.display_name=spec[1]
	item.tier=1 if item.supply_id in Supplies.COMMON else (2 if item.supply_id in Supplies.UNCOMMON else 3)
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
	item.inspect_model=load("res://items/models/gear/doc_%s.glb" % item.document_id)
	item.installable=false
	return item

static func _recording_names() -> Dictionary:
	var names := {}
	for id in Skills.COMMON + Skills.UNCOMMON + Skills.RARE:
		names[id] = Skills.NAMES[id]
	return names

static func recording(skill:StringName,level:int)->Item:
	var item:=Item.new()
	item.recording_id=skill
	if RECORDINGS.has(skill): level=Skills.group(skill)+1
	item.tier=level
	item.rarity=level as Item.Rarity
	if RECORDINGS.has(skill):
		item.display_name="%s录像带" % RECORDINGS[skill]
	else:
		item.display_name="%s录像带·%d级" % [LEGACY_RECORDINGS[skill],level]
	item.icon=Tapes[item.rarity-1]
	if RECORDINGS.has(skill): item.inspect_model=load("res://items/models/gear/video_%s.glb" % skill)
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
	key.inspect_model=preload("res://items/models/gear/master_key.glb")
	key.display_name="万能钥匙"
	key.icon=preload("res://items/master_key.svg")
	key.key_for=&""
	key.tier=3
	key.rarity=Item.Rarity.RARE
	key.inspection_note="可开一次门锁、保险柜锁或拘束具锁。刷卡门除外。"
	return key

static func prepared_needle()->Item:
	var item:Item=Needle.duplicate()
	item.reusable=false
	item.maximum_uses=1
	return item

static func prepared_supplies(rank:int,run_seed:int)->Array[Item]:
	var items:Array[Item]=[]
	var rng:=RandomNumberGenerator.new()
	rng.seed=run_seed ^ 0x50524550
	for pool in [Supplies.COMMON,Supplies.UNCOMMON].slice(0,mini(rank,2)):
		items.append(supply(pool[rng.randi_range(0,pool.size()-1)]))
	if rank>=3:items.append(prepared_needle())
	return items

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

# Preserve a usable final charge on tools whose base limit was reduced.
const OLD_LIMITS := {&"knife":10,&"shears":8,&"wire":3,&"picks":8}

static func restore_wear(item:Item, spent:int, dexterity:int, last_pick:bool)->void:
	var old_limit:int=OLD_LIMITS.get(item.supply_id,0)
	var index:=Supplies.TOOLS.find(item.supply_id)
	if last_pick and old_limit and spent==old_limit and index>=0:
		spent=TOOLS[index][2]
	item.uses_spent=spent
	item.apply_pick_limit(dexterity,last_pick)
	if spent>=item.maximum_uses and spent<old_limit:
		item.uses_spent=item.maximum_uses-1

static func stocked(key:String, dexterity:=0)->Item:
	var item:=supply(key.get_slice("/",0))
	if not item:return null
	restore_wear(item,key.get_slice("/",1).to_int(),dexterity,key.get_slice("/",2)=="last")
	return item if item.uses_spent>=0 and item.remaining_uses>0 else null

static func shard(rarity:Item.Rarity)->Item:
	var rare:=rarity==Item.Rarity.RARE
	var item:Item=Knife.duplicate()
	item.is_shard=true
	item.rarity=rarity
	item.tier=rarity
	item.display_name="锋利的铁片" if rare else "尖锐的铁片"
	item.icon=preload("res://items/sharp_shard.svg") if rare else preload("res://items/pointed_shard.svg")
	item.inspect_model=preload("res://items/models/gear/sharp_shard.glb") if rare else preload("res://items/models/gear/pointed_shard.glb")
	item.maximum_uses=1
	item.effect_fraction=0.40 if rare else 0.25
	item.inspection_note="基础切割效果 %d%%，每次消耗 1 片。" % roundi(item.effect_fraction*100)
	if rare: item.inspection_note+="可刺破Ⅱ型拘束衣的手部。"
	return item

static func enemy_key(rng:RandomNumberGenerator)->Item:
	return master_key() if rng.randf()<0.2 else restraint_key()

static func access_card(room:String,code:StringName)->Item:
	var card:Item=Card.duplicate()
	card.tier=3 if room in ["东侧大门","基地大门"] else 2
	card.display_name=room+"钥匙卡"
	card.inspection_note=""
	card.key_for=code
	match code:
		&"access_监控室": card.inspect_model=preload("res://items/models/gear/access_monitor.glb")
		&"access_档案室": card.inspect_model=preload("res://items/models/gear/access_archive.glb")
	return card

# Hundredths of a percentage point, taken from the common share.
static func media_bonus(initial_alert:int)->Vector2i:
	return Vector2i(4,2)*clampi(initial_alert,0,100)

static func roll_rarity(box_tier:int, roll:float, lucky:=false, media_alert:=0, hardcore:=false, danger:=0)->Item.Rarity:
	var result := rates(box_tier,lucky,media_alert,hardcore,danger)
	var rare := result.y
	var uncommon := result.x
	var draw:=roundi(roll*100)
	if draw>=10000-rare: return Item.Rarity.RARE
	if draw>=10000-rare-uncommon: return Item.Rarity.UNCOMMON
	return Item.Rarity.COMMON

static func rates(box_tier:int,lucky:bool,media_alert:int,hardcore:bool,danger:int)->Vector2i:
	var odds:Array=ODDS[box_tier-1]
	var bonus:=media_bonus(media_alert)
	var extra := Terms.bonus(Terms.effective(danger,hardcore))
	var rare := mini(5000,odds[2]*100+bonus.y+(500 if lucky else 0)+extra.y)
	var uncommon := clampi(odds[1]*100+bonus.x+extra.x,3000,8000-rare)
	return Vector2i(uncommon,rare)

# Prefer local stock within the chosen rarity. Never reroll the rarity for an empty local pool.
static func _local_index(room:String, specs:Array, choices:Array, themed_tools:=false)->int:
	var local:=[]
	for i in choices:
		var rooms:Array=tool_rooms(i) if themed_tools else specs[i].back()
		if room in rooms: local.append(i)
	return choices[randi_range(0,choices.size()-1)] if local.is_empty() else local.pick_random()

static func _local_forms(room:String, rarity:Item.Rarity)->Array:
	var forms:=[]
	for i in FILES.size():
		if 1+floori(_form(i)/2.)==rarity and room in file_rooms(i): forms.append(i)
	return forms

static func _paperwork(room:String, rarity:Item.Rarity, revision:int)->Item:
	if revision>=ROOM_STOCK_REVISION:
		var forms:=_local_forms(room,rarity)
		if not forms.is_empty(): return document(forms.pick_random())
	return document(_local_index(room,FILES,range(2*rarity-2,2*rarity)))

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
		if GARTER_REVISION<=revision and revision<GARTER_QUOTA_REVISION and roll<TOOL_START: return garter()
	# Existing saves rebuild their original item IDs from the old draw order.
	var choices:Array=[[0,1,2,3],[4,5],[6,7]][rarity-1]
	if rarity==Item.Rarity.UNCOMMON and revision>=SPRING_REVISION: choices.append(8)
	return tool(_local_index(room,TOOLS,choices,revision>=ROOM_STOCK_REVISION))

# Roll the ordinary tool first so the original seeded stock stays reproducible.
static func _box_reward(room:String, rarity:Item.Rarity, roll:int, revision:int, found:Dictionary)->Item:
	var item:=_reward(room,rarity,roll,revision)
	if revision<RELIC_REVISION or rarity!=Item.Rarity.RARE or roll<MEDIA_END or roll>=MEDIA_END+24:
		return item
	var kind:=Item.Relic.ORB if roll<MEDIA_END+12 else Item.Relic.DAGGER
	if found.has(kind): return item
	found[kind]=true
	return relic(kind)

# Independent chances for a common document and a common recording, respectively.
static func common_media_rates(alert:int)->Vector2:
	if alert<20: return Vector2(0.10,0.15).lerp(Vector2(0.08,0.12),maxi(0,alert)/20.0)
	if alert<40: return Vector2(0.08,0.12).lerp(Vector2(0.05,0.08),(alert-20)/20.0)
	return Vector2(0.05,0.08)*maxi(0,70-alert)/30.0

static func _add_common_media(bins:Array,gates:Dictionary,alert:int,run_seed:int)->void:
	var chances:=common_media_rates(alert)
	if chances==Vector2.ZERO: return
	# Keep the world RNG untouched and the rolls aligned across alert levels.
	var rng:=RandomNumberGenerator.new()
	rng.seed=run_seed ^ 0x4d45444941
	for box:Fixture in bins:
		if box.kind=="safe" or gates.has(box.room): continue
		var paper:=rng.randf()<chances.x
		var tape:=rng.randf()<chances.y
		var form_index:=rng.randi()
		var skill_index:=rng.randi_range(0,Skills.COMMON.size()-1)
		if paper:
			var forms:=_local_forms(box.room,Item.Rarity.COMMON)
			box.loot.append(document(form_index%2 if forms.is_empty() else forms[form_index%forms.size()]))
		if tape:
			box.loot.append(recording(Skills.COMMON[skill_index],Item.Rarity.COMMON))

static func populate(bins:Array, gates:Dictionary, revision:=COMMON_MEDIA_REVISION, debug_card:=false, lucky:=false, initial_alert:=0, hardcore:=false, run_seed:=0)->Fixture:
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
			box.loot.append(_box_reward(box.room,Item.Rarity.RARE,roll,revision,stock.relics))
	if revision>=GARTER_QUOTA_REVISION and not shuffled.is_empty():
		# Separate rolls keep the quota independent of rarity and preserve progression items.
		var available:=shuffled.duplicate()
		for i in mini(available.size(),randi_range(1,2)):
			var target:=_weighted_box(available,Item.Rarity.UNCOMMON)
			target.loot.append(garter())
			available.erase(target)
	if revision>=SUPPLY_REVISION:
		# Indexed saves need the original bin order and RNG sequence.
		var available:=shuffled.duplicate() if revision<RANDOM_SUPPLY_REVISION else []
		for i in floori(shuffled.size()/float(BINS_PER_EXTRA_SUPPLY)):
			var target:Fixture
			if revision>=RANDOM_SUPPLY_REVISION:
				target=shuffled.pick_random()
			else:
				target=available[0]
				for box:Fixture in available:
					if box.loot.size()<target.loot.size(): target=box
				available.erase(target)
			var rarity:=roll_rarity(target.tier,randi_range(0,9999)/100.0,lucky,0,hardcore,Terms.danger+Terms.alert_points(initial_alert))
			target.loot.append(_reward(target.room,rarity,randi_range(MEDIA_END,99),revision))
	if revision>=COMMON_MEDIA_REVISION:
		_add_common_media(ordinary,gates,initial_alert,run_seed)
	return stock.exit_safe

static func _fill_boxes(bins:Array,gates:Dictionary,revision:int,debug_card:bool,lucky:=false,initial_alert:=0,hardcore:=false)->Dictionary:
	var has_rare:=false
	var relics:={}
	var exit_safe:Fixture
	var shuffled:=bins.duplicate()
	shuffled.shuffle()
	for box:Fixture in shuffled:
		if box.room=="监控室" and box.kind=="safe": exit_safe=box
		var count:=2 if randf()<0.6 else 1
		for i in count:
			# Keep the original draw order and integer rolls for old saves.
			var roll:=randi_range(0,9999)/100.0 if initial_alert>0 or Terms.danger>0 else float(randi_range(0,99))
			var category:=randi_range(0,99)
			if revision>=ROOM_STOCK_REVISION: category=_room_roll(box,i,category)
			var rarity:=roll_rarity(box.tier,roll,lucky and revision>=RARE_REVISION,initial_alert if category<MEDIA_END else 0,hardcore,Terms.danger+Terms.alert_points(initial_alert))
			has_rare=has_rare or rarity==Item.Rarity.RARE
			box.loot.append(_box_reward(box.room,rarity,category,revision,relics))
	# Preserve the key chain independently of slot rolls, even in a run with no rares.
	var blocked:=gates.keys()+["员工休息室"]
	for room:String in gates:
		if room=="基地大门":
			if not debug_card: exit_safe.loot.push_front(access_card(room,gates[room]))
		else:
			place(shuffled,access_card(room,gates[room]),[],blocked)
	place_keys(shuffled,gates)
	return {"relics":relics,"has_rare":has_rare,"bins":shuffled,"exit_safe":exit_safe}

static func _weighted_box(bins:Array,rarity:Item.Rarity)->Fixture:
	var total:=0
	for box:Fixture in bins: total+=PLACEMENT_WEIGHTS[box.tier-1][rarity-1]
	var roll:=randi_range(0,total-1)
	for box:Fixture in bins:
		roll-=PLACEMENT_WEIGHTS[box.tier-1][rarity-1]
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
	# Enemy drops inside a key stack may have no original stock entry.
	for item:Item in pool.keys():
		if item.use_method==Item.Binding.Method.KEY:
			for key in item.stack_members:pool[key]=true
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
		var wire:=not starter and item.supply_id==&"wire"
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
	if String(lock_id).begins_with("safe_"):
		key.inspect_model=preload("res://items/models/gear/safe_key.glb")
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
