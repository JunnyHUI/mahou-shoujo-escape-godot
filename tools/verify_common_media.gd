extends "res://tools/verify_dazzle.gd"

const Build := preload("res://player/talent_build.gd")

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
	unload_current_scene()
	await process_frame
	print("COMMON MEDIA ",checks," checks ",errors," errors")
	quit(int(errors>0))

func compare_rolls(scene) -> void:
	var both := false
	# Past the last point of the table there are no extra drops.
	var dry: int = Catalog.COMMON_MEDIA.back()[0]
	for n in 64:
		var alert: int = [0,10,20,40,55,69,70,100][n%8]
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

# The table is the only place these numbers live: a point gives its own row, the middle of a segment the
# average of its two ends, and past the last point both are zero. The second table is a legal one of a
# different shape, so a rate written into the code instead of read from the table would show.
func check_media_rates() -> void:
	var kept: Array = Catalog.COMMON_MEDIA
	for steps: Array in [kept,[[0,5000,2500],[30,3000,1500],[100,0,0]]]:
		Catalog.COMMON_MEDIA = steps
		for step: Array in steps:
			var own := Vector2(step[1],step[2])/10000.0
			check(Catalog.common_media(step[0]).is_equal_approx(own),"media odds at alert %d" % step[0])
		for i in range(1,steps.size()):
			var low: Array = steps[i-1]
			var high: Array = steps[i]
			var middle: int = (low[0]+high[0])/2
			if middle*2 != low[0]+high[0]: continue
			var between := (Vector2(low[1],low[2])+Vector2(high[1],high[2]))/20000.0
			check(Catalog.common_media(middle).is_equal_approx(between),"media odds inside a segment, alert %d" % middle)
		var last: int = steps.back()[0]
		check(Catalog.common_media(last+1) == Vector2.ZERO,"media odds past the last point")
		check(Catalog.common_media(100) == Vector2.ZERO,"media odds at alert 100")
	Catalog.COMMON_MEDIA = kept
