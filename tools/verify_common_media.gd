extends "res://tools/verify_dazzle.gd"

const Build := preload("res://player/talent_build.gd")

func run() -> void:
	var prefix := "user://media_%d_" % OS.get_process_id()
	Build.storage_path = prefix + "build.cfg"
	Build.Progress.storage_path = prefix + "progress.cfg"
	# Boundary alerts: -1 (clamped to 0), 19 and 39 (last points before the next lerp segment), 69 (last point before the zero at 70).
	for point in [[-1,10,15],[0,10,15],[10,9,13.5],[19,8.1,12.15],[20,8,12],[30,6.5,10],[39,5.15,8.2],[40,5,8],[55,2.5,4],[69,0.16667,0.26667],[70,0,0],[100,0,0]]:
		check(Loot.common_media_rates(point[0]).is_equal_approx(Vector2(point[1],point[2])/100.0),"media odds at alert %d" % point[0])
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
			if box.kind == "safe" or scene.card_rooms.has(box.room) or alert >= 70:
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
