extends "res://tools/verify_dazzle.gd"

const Build := preload("res://player/talent_build.gd")
const FloorPlan := preload("res://search_floor.gd")

func run() -> void:
	var prefix := "user://media_%d_" % OS.get_process_id()
	Build.storage_path = prefix + "build.cfg"
	Build.Progress.storage_path = prefix + "progress.cfg"
	for point in [[0,10,15],[10,9,13.5],[20,8,12],[30,6.5,10],[40,5,8],[55,2.5,4],[70,0,0],[100,0,0]]:
		check(Loot.common_media_rates(point[0]).is_equal_approx(Vector2(point[1],point[2])/100.0),"media odds at alert %d" % point[0])
	for revision in [FloorPlan.CREVICE_REVISION,Loot.COMMON_MEDIA_REVISION]:
		var scene = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
		if revision == FloorPlan.CREVICE_REVISION: scene.layout_revision = revision
		set_meta(Loot.Terms.DRAFT_SEED, 183)
		root.add_child(scene)
		current_scene = scene
		await physics_frame
		var data = scene.RunState.capture(scene)
		check(data.layout_revision == revision, "new and legacy layout versions")
		if not Slots.load_run(self,bytes_to_var(var_to_bytes(data))):
			check(false,"load stock snapshot")
			quit(1)
			return
		await scene_changed
		await physics_frame
		scene = current_scene
		var restored = scene.RunState.capture(scene)
		check(not has_meta(&"load_error") and scene.layout_revision == revision, "restore layout version")
		check(data.items.records == restored.items.records, "restore item IDs")
		for i in data.world.boxes.size():
			check(data.world.boxes[i].loot == restored.world.boxes[i].loot, "restore box contents")
		if revision == Loot.COMMON_MEDIA_REVISION: compare_rolls(scene)
		unload_current_scene()
		await process_frame
	print("COMMON MEDIA ",checks," checks ",errors," errors")
	quit(int(errors>0))

func compare_rolls(scene) -> void:
	var both := false
	for n in 64:
		var alert: int = [0,10,20,40,55,69,70,100][n%8]
		var original := {}
		var next_draw := 0
		for revision in [FloorPlan.CREVICE_REVISION,Loot.COMMON_MEDIA_REVISION]:
			for box in scene.containers: box.loot.clear()
			seed(n)
			Loot.populate(scene.containers,scene.card_rooms,revision,false,false,alert,false,n)
			if revision == FloorPlan.CREVICE_REVISION:
				next_draw = randi()
				for box in scene.containers: original[box] = box.loot.map(identity)
				continue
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
