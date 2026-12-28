extends "res://tools/verify_dazzle.gd"

const Build := preload("res://player/talent_build.gd")
# Times one box is listed in an extra-drop call; the 0.04 remainder oracle walks the same count.
const DROPS := 400

func run() -> void:
	var prefix := "user://media_%d_" % OS.get_process_id()
	Build.storage_path = prefix + "build.cfg"
	Build.Progress.storage_path = prefix + "progress.cfg"
	check_media_rates()
	var scene = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	set_meta(Loot.Terms.DRAFT_SEED, 183)
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	var data = scene.RunState.capture(scene)
	if not Slots.load_run(self,bytes_to_var(var_to_bytes(data))):
		check(false,"load stock snapshot")
		quit(1)
		return
	await scene_changed
	await physics_frame
	scene = current_scene
	var restored = scene.RunState.capture(scene)
	check(not has_meta(&"load_error"), "restore without error")
	check(data.items.records == restored.items.records, "restore item IDs")
	for i in data.world.boxes.size():
		check(data.world.boxes[i].loot == restored.world.boxes[i].loot, "restore box contents")
	compare_rolls(scene)
	check_empty_room_fallback(scene)
	check_weighted_paper(scene)
	unload_current_scene()
	await process_frame
	print("COMMON MEDIA ",checks," checks ",errors," errors")
	quit(int(errors>0))

func compare_rolls(scene) -> void:
	var both := false
	# Past the last point of the table there are no extra drops.
	var dry: int = Catalog.COMMON_MEDIA.back()[0]
	# Run seeds 0, negative and the largest int roll like any other, at every alert boundary.
	var pairs := []
	for n in 64: pairs.append([n,[0,10,20,40,55,69,70,100][n%8]])
	for n in [0,-1,-9223372036854775807-1,9223372036854775807]:
		for alert in [-1,0,19,20,39,40,69,70,100]: pairs.append([n,alert])
	for pair in pairs:
		var n: int = pair[0]
		var alert: int = pair[1]
		var original := {}
		for box in scene.containers: box.loot.clear()
		seed(n)
		Loot._supplied_stock(scene.containers,scene.card_rooms,false,false,alert,false)
		var next_draw := randi()
		for box in scene.containers: original[box] = box.loot.map(identity)
		for box in scene.containers: box.loot.clear()
		seed(n)
		Loot.populate(scene.containers,scene.card_rooms,false,false,alert,false,n)
		check(next_draw == randi(),"media cannot shift world RNG")
		for box in scene.containers:
			var base: Array = original[box]
			check(box.loot.slice(0,base.size()).map(identity) == base,"original stock intact")
			var added: Array = box.loot.slice(base.size())
			if box.kind == "safe" or scene.card_rooms.has(box.room) or alert >= dry:
				check(added.is_empty(),"excluded box or high alert")
			for item in added:
				check(item.rarity == Loot.Item.Rarity.COMMON and (item.document_id != &"" or item.recording_id in Loot.Skills.COMMON),"common media only")
			check(added.size() <= 2,"at most one of each")
			if added.size() == 2:
				both = true
				check(added[0].document_id != &"" and added[1].recording_id != &"","both bonus categories")
	check(both,"independent rolls can coexist")

func identity(item) -> Array:
	return [item.display_name,item.rarity,item.key_for,item.supply_id,item.document_id,item.recording_id]

# One row of the table as a rate, in the unit catalog.gd uses.
func media_point(step: Array) -> Vector2:
	return Vector2(step[1],step[2])/10000.0

# The table read as its own spec: a row gives its own rate, a straight line joins two rows, the first row
# holds down from alert 0, and nothing drops past the last row. A rate taken from the code, or a joint off
# by one, parts company here.
func media_spec(steps: Array, alert: int) -> Vector2:
	if alert >= steps.back()[0]: return Vector2.ZERO
	if alert <= steps[0][0]: return media_point(steps[0])
	for i in range(1,steps.size()):
		var high: Array = steps[i]
		if alert >= high[0]: continue
		var low: Array = steps[i-1]
		var from := media_point(low)
		return from+(media_point(high)-from)*((alert-low[0])/float(high[0]-low[0]))
	return Vector2.ZERO

# Every alert inside a table worth probing: each row, one either side of a joint, mid-segment, alert 0 and one
# below it. Each alert is probed once, whatever the rows are.
func media_alerts(steps: Array) -> Array:
	var alerts: Array = [-1, 0]
	for step: Array in steps: alerts.append(step[0])
	for i in range(1,steps.size()):
		var low: Array = steps[i-1]
		var high: Array = steps[i]
		alerts.append(high[0]-1)
		if i < steps.size()-1: alerts.append(high[0]+1)
		var middle: int = (low[0]+high[0])/2
		if middle*2 == low[0]+high[0]: alerts.append(middle)
	var unique := {}
	for alert in alerts: unique[alert] = true
	return unique.keys()

# The table is the only place these numbers live. The other three are legal tables of shapes the shipped one
# lacks: a last point at alert 100, the shortest table of two rows, and one column held at zero while the other
# falls. A rate written into the code would not follow them.
func check_media_rates() -> void:
	var kept: Array = Catalog.COMMON_MEDIA
	for steps: Array in [kept,[[0,5000,2500],[30,3000,1500],[100,0,0]],[[0,3000,2000],[60,0,0]],[[0,0,2000],[40,0,500],[80,0,0]]]:
		Catalog.COMMON_MEDIA = steps
		for alert: int in media_alerts(steps):
			check(Catalog.common_media(alert).is_equal_approx(media_spec(steps,alert)),"media odds at alert %d" % alert)
		check(Catalog.common_media(steps.back()[0]+1) == Vector2.ZERO,"media odds past the last point")
		check(Catalog.common_media(100) == Vector2.ZERO,"media odds at alert 100")
	Catalog.COMMON_MEDIA = kept

# A room with no common paper of its own drops one of the two first common forms in items.json. The room is
# taken from the scene and the odds are forced to a certain drop, so only the candidate list decides. Giving
# every room papers is a legal table: then there is no such room and nothing to check.
func check_empty_room_fallback(scene) -> void:
	var kept: Array = Catalog.COMMON_MEDIA
	Catalog.COMMON_MEDIA = [[0,10000,0],[100,0,0]]
	var first: Array = Catalog.ids("paper").filter(func(id): return Catalog.rarity(id) == Loot.Item.Rarity.COMMON).slice(0,2)
	var boxes := {}
	for box in scene.containers:
		if box.kind != "safe" and box.passcode.is_empty() and not scene.card_rooms.has(box.room) and Catalog.local("paper",box.room,Loot.Item.Rarity.COMMON).is_empty():
			boxes[box.room] = box
	for room: String in boxes:
		var box = boxes[room]
		box.loot.clear()
		Loot._add_common_media([box],scene.card_rooms,0,7)
		check(box.loot.size() == 1 and box.loot[0].document_id in first,"a room without papers drops one of the two first common forms: %s got %s" % [room,box.loot.map(func(item): return item.document_id)])
	Catalog.COMMON_MEDIA = kept

# The extra paper follows the candidates' weights, both for a room's own common papers and for the two
# fallback forms. It is picked with the number already rolled for the box, four rolls a box: while the weights
# are equal every box gets what 0.04 gave it. One box is listed many times so that an extra roll would show.
func check_weighted_paper(scene) -> void:
	var odds: Array = Catalog.COMMON_MEDIA
	var lists: Dictionary = Catalog._lists
	Catalog.COMMON_MEDIA = [[0,10000,0],[100,0,0]]
	var common: Array = Catalog.ids("paper").filter(func(id): return Catalog.rarity(id) == Loot.Item.Rarity.COMMON)
	var groups := {}
	for box in scene.containers:
		if box.kind == "safe" or scene.card_rooms.has(box.room): continue
		var own := not Catalog.local("paper",box.room,Loot.Item.Rarity.COMMON).is_empty()
		if not groups.has(own): groups[own] = [box,common.slice(0,3 if own else 2)]
	check(groups.has(true),"a room with common papers of its own")
	# A copy gives one room three common papers, so a share is visible whatever the shipped lists hold.
	if groups.has(true):
		var edited: Dictionary = lists.duplicate(true)
		edited[groups[true][0].room]["paper"] = groups[true][1]
		Catalog._lists = edited
	for own: bool in groups:
		var box = groups[own][0]
		var forms: Array = groups[own][1]
		var rng := RandomNumberGenerator.new()
		rng.seed = 7 ^ 0x4d45444941
		var even: Array = []
		for i in DROPS:
			rng.randf()
			rng.randf()
			even.append(forms[rng.randi()%forms.size()])
			rng.randi_range(0,Loot.Skills.COMMON.size()-1)
		# Any equal value counts as equal, not only the shipped one.
		for weight in [1000,7]:
			check(media_drops(scene,box,forms,forms.map(func(_id): return weight)) == even,"equal weights give 0.04's extra papers, room %s weight %d" % [box.room,weight])
		for heavy in forms.size():
			var tilted: Array = forms.map(func(_id): return 1000)
			tilted[heavy] = 3000
			var share := 3.0/(forms.size()+2)
			var seen := media_drops(scene,box,forms,tilted).count(forms[heavy])
			check(absf(seen-DROPS*share) <= 6.0*sqrt(DROPS*share*(1.0-share)),"extra papers follow the weights, room %s: %s %d/%d, expected %.0f" % [box.room,forms[heavy],seen,DROPS,DROPS*share])
	Catalog._lists = lists
	Catalog.COMMON_MEDIA = odds

# The extra papers of one box listed DROPS times, with these weights on the candidates in an edited copy of the table.
func media_drops(scene, box, forms: Array, weights: Array) -> Array:
	var kept: Dictionary = Catalog._rows
	var edited: Dictionary = kept.duplicate(true)
	for i in forms.size(): edited[forms[i]]["weight"] = weights[i]
	Catalog._rows = edited
	box.loot.clear()
	var boxes: Array = []
	boxes.resize(DROPS)
	boxes.fill(box)
	Loot._add_common_media(boxes,scene.card_rooms,0,7)
	Catalog._rows = kept
	return box.loot.map(func(item): return item.document_id)
