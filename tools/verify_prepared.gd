extends "res://tools/verify_touch.gd"

const Catalog := preload("res://items/catalog.gd")
const Build := preload("res://player/talent_build.gd")
const Progress := Build.Progress
const Slots := preload("res://factory/save_slots.gd")
const Loot := preload("res://factory_loot.gd")
# 星辉池名单的次序参与抽取，固定种子下的预备物资逐件钉住；换次序即红。
const GOLDEN_POOL := {0: "0f199e5240379c6c774cdda20610fb89058ad2ff5d7b4cb9c0ff17392098c2cc",
	7: "8cfef1cdab53fe713fc337cc1010893b9cfc382ba9c26e57337daf5f1633edfd"}

func nearby(stage) -> Array:
	return stage.get_node("GroundItems").get_children().filter(func(g):
		return g.item and not g.item.is_room_key() and not g.is_queued_for_deletion() and g.global_position.distance_to(stage.player.global_position) <= 21.0)

func run() -> void:
	for sd in GOLDEN_POOL:
		var drops := Loot.prepared_supplies(3, sd)
		var keys := ",".join(drops.map(func(it): return "%s,%d,%d" % [it.display_name, it.rarity, it.maximum_uses]))
		check(keys.sha256_text() == GOLDEN_POOL[sd], "种子 %d 的星辉池预备物资变了" % sd)
	var prefix := "user://prepared_test_%d_" % OS.get_process_id()
	Progress.storage_path = prefix + "progress.cfg"
	Build.storage_path = prefix + "talents.cfg"
	var progress := Progress.new()
	check(progress.bank(0,{&"reserve":13}), "unlock all three ranks")
	var seen := [{},{}]
	for n in 64:
		var drops := Loot.prepared_supplies(3,n)
		for i in 2:
			seen[i][drops[i].display_name] = true
			check(drops[i].rarity == i+1 and not drops[i].reusable, "consumable grade")
			check(drops[i].display_name == Loot.prepared_supplies(i+1,n)[i].display_name, "same seed retains earlier drops")
	check(seen[0].size()>1 and seen[1].size()>1,"both pools vary")
	for rank in 4:
		var build := Build.new()
		if rank:
			check(build.choose_rank(&"reserve",rank) and (build.skill(&"reserve")==rank or build.set_skill(&"reserve",true)),"select rank")
		check(build.save(), "save rank")
		change_scene_to_file(Slots.DEBUG_MAP)
		await scene_changed
		for i in ceili(Engine.physics_ticks_per_second*0.75): await physics_frame
		var drops := nearby(current_scene)
		check(current_scene.player.build.skill(&"reserve")==rank,"equipped rank")
		check(drops.size()==rank,"rank %d yields %d drops, got %d" % [rank,rank,drops.size()])
		var positions := []
		for g in drops:
			check(g.settled and not positions.has(g.global_position),"separate landings")
			positions.append(g.global_position)
	var data := State.capture(current_scene)
	if Slots.load_run(self,data):
		await scene_changed
		await physics_frame
		var drops := nearby(current_scene)
		check(drops.size()==3,"reload without extra drops")
		var needles := drops.filter(func(g): return g.item.is_needle)
		check(needles.size()==1,"one prepared needle")
		if needles.size()==1:
			var needle = needles[0].item
			check(needle.wear_label()=="1/1" and needle.usable(),"one puncture")
			var actor = current_scene.player
			actor.body.equip_binding(&"suit",State.Binding.Kind.LATEX_SUIT_II)
			actor.mana = actor.mana_limit
			await physics_frame
			check(actor.escape.telekinesis.use(needles[0],needle,&"palm"),"apply the prepared needle")
			actor.escape.advance(10.0)
			check(actor.body.binding_at(&"suit").leaking and not needle.usable(),"single puncture")
			await physics_frame
			check(nearby(current_scene).size()==2 and Catalog.template(&"needle").reusable,"remove only the used needle")
	else:
		check(false,"restore run")
	if Slots.load_run(self,data):
		await scene_changed
		await physics_frame
		current_scene.reset_after_custody()
		await physics_frame
		check(nearby(current_scene).is_empty(),"no new drops after custody")
		var count := 0
		for box in current_scene.containers:
			for item in box.loot:
				if item.is_needle and item.wear_label()=="1/1": count += 1
		check(count==1,"confiscation keeps the one-use needle separate")
	else:
		check(false,"restore before custody")
	for path in [Progress.storage_path,Build.storage_path]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PREPARED %d checks %d errors" % [checks, errors])
	quit(int(errors>0))
