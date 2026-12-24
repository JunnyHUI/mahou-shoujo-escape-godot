extends "res://tools/touch_input.gd"

const Menu := preload("res://factory/save_menu.gd")
const Build := preload("res://player/talent_build.gd")
const Progress := Build.Progress
const Slots := Menu.Slots
const Report := preload("res://factory/escape_report.gd")
const Loot := preload("res://factory_loot.gd")
const Rules := preload("res://factory/terms_presets.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("Preset: " + label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	check(Progress.select_prefix(["g2_run_24.sav","v0.03_talents.cfg"]) == "user://g2_", "prefer published saves")
	check(Progress.select_prefix(["v0.03_run_5.sav.bak"]) == "user://v0.03_", "revision fallback")
	var prefix := "user://preset_test_%d_%d_" % [OS.get_process_id(),Time.get_ticks_usec()]
	Progress.profile_prefix = prefix
	Build.storage_path = prefix + "talents.cfg"
	Progress.storage_path = prefix + "progress.cfg"
	var personal := Build.new()
	personal.progress.run_id = "personal"
	check(personal.progress.bank(3000),"personal progression")
	personal.points = Vector3i(5,5,5)
	personal.adjust_sensitivity(&"sole",personal.sensitivity_budget())
	check(personal.save(),"personal talents")
	var files := [Progress.storage_path,Build.storage_path]
	var hashes := files.map(func(f): return FileAccess.get_sha256(f))
	var menu := Menu.new()
	root.add_child(menu)
	await process_frame
	check(menu.page==0 and menu.history.is_empty() and menu.occupancy.text=="0 / 24","empty profile starts on the first page")
	menu._show_page(5)
	check(menu.rows[23].visible and menu.rows[23].disabled,"empty slot 24 cannot start a run")
	menu.queue_free()
	var scene: String = ProjectSettings.get_setting_with_override("application/run/play_scene")
	change_scene_to_file(scene)
	await scene_changed
	await physics_frame
	menu = Menu.new()
	menu.saving = true
	menu.stage = current_scene
	root.add_child(menu)
	menu._show_page(5,23)
	await create_timer(.4).timeout
	check(not menu.rows[23].disabled,"slot 24 accepts manual saves")
	menu.rows[23].pressed.emit()
	check(menu.saved_slot==24 and menu.history.has(23) and menu.occupancy.text=="1 / 24","slot 24 saved and counted")
	var digest := FileAccess.get_sha256(Slots.path(24))
	menu.queue_free()
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await create_timer(.4).timeout
	tap(current_scene.get_node("Menu/Profile"))
	await scene_changed
	await create_timer(.4).timeout
	check(Progress.active_preset and current_scene.get_node("Menu/Profile").text.contains("18"),"switch to preset from title")
	current_scene._start([],scene)
	await scene_changed
	await physics_frame
	var actor = current_scene.player
	var progress = actor.build.progress
	check(progress.preset and progress.level==18 and actor.build.remaining()==0 and actor.build.sensitivity_remaining()==0,"18-level ready build")
	check(not current_scene.debug_factory and not current_scene.hardcore and Progress.active_preset,"isolated normal run")
	actor.build.points = Vector3i(9,10,10)
	check(actor.build.save() and Build.new().points == actor.build.points,"preset talent changes persist")
	check(progress.defeat_iron()>0,"isolated boss reward")
	var snapshot := Menu.State.capture(current_scene)
	check(Slots.write(1,snapshot) and Slots.read(1).data.preset,"save as player-chosen slot")
	check(Slots.load_run(self,Slots.read(1).data),"reload preset run")
	await scene_changed
	await physics_frame
	check(current_scene.player.build.progress.preset and current_scene.player.build.progress.level==18,"preset stays isolated")
	progress = current_scene.player.build.progress
	check(progress.defeat_iron()==0,"boss already rewarded")
	var run_id: String = progress.run_id
	var bag := Progress.Inventory.new()
	bag._contents[0] = Loot.tool(4)
	var cargo := Progress.Cargo.new(bag,&"exit")
	cargo.recordings = {&"home":2}
	var old_coins: int = progress.archive.coins
	var old_tapes: int = progress.tapes.home
	var stale := Progress.new()
	var report := Report.new()
	current_scene.add_child(report)
	report.present(progress,cargo,100,12,false)
	var earned := Progress.new()
	check(report.saved and not report.preview and earned.credit==17200 and earned.settled_runs()==[run_id],"settlement persists two XP and history")
	check(not cargo.supplies.is_empty() and earned.archive.stock==cargo.supplies and earned.archive.coins==old_coins+10 and earned.tapes.home==old_tapes+2,"warehouse, coins and recordings")
	check(stale.draw_prizes(1).is_empty() and stale.archive.coins==old_coins,"stale write rejected without charge")
	earned.run_id = run_id
	report.present(earned,cargo,100,12,false)
	check(report.saved and earned.credit==17200 and earned.archive==progress.archive and earned.tapes==progress.tapes,"no repeat payout on replay")
	report._leave(true)
	var packing = report.get_child(-1)
	check(packing.profile.preset and packing.profile.archive.stock==cargo.supplies,"restart opens preset warehouse")
	packing._send()
	await scene_changed
	await physics_frame
	progress = current_scene.player.build.progress
	check(progress.preset and progress.credit==17200 and progress.run_id!=run_id,"restart carries preset progress")
	check(progress.bank(18000),"advance preset to level 19")
	var rules_path := Rules.path()
	check(FileAccess.file_exists(rules_path),"independent preset opening rules")
	check(files.map(func(f): return FileAccess.get_sha256(f)) == hashes,"profile files unchanged")
	check(FileAccess.get_sha256(Slots.path(24))==digest,"preset leaves manual save alone")
	report = Report.new()
	current_scene.add_child(report)
	report._depart([],false)
	await scene_changed
	await create_timer(.4).timeout
	check(current_scene.get_node("Menu/Profile").text.contains("19"),"title shows current profile level")
	tap(current_scene.get_node("Menu/StarPool"))
	var archive = current_scene.get_child(-1)
	archive._pull(1)
	check(archive.profile.preset and Progress.new().archive.draws==1,"title draw uses preset currency")
	archive.stage.end()
	archive._back()
	archive._back()
	await process_frame
	tap(current_scene.get_node("Menu/Profile"))
	await scene_changed
	await create_timer(.4).timeout
	check(not Progress.active_preset and Build.new().points==personal.points and Progress.new().archive.draws==0,"switch back to personal")
	check(Rules.path()!=rules_path and not FileAccess.file_exists(Rules.path()),"personal rules unaffected")
	current_scene._open_saves()
	menu = current_scene.get_node("SaveMenu")
	await create_timer(.4).timeout
	check(menu.history.has(23) and menu.occupancy.text=="2 / 24","all manual slots available in history")
	menu._show_page(0,0)
	await create_timer(.4).timeout
	tap(menu.rows[0])
	await scene_changed
	await physics_frame
	check(current_scene.player.build.progress.preset and FileAccess.get_sha256(Slots.path(24))==digest,"load preset run without changing slot 24")
	check(current_scene.player.build.progress.level==19 and current_scene.player.build.points==Vector3i(9,10,10),"preset continues after leaving")
	check(files.map(func(f): return FileAccess.get_sha256(f)) == hashes,"personal profile still unchanged")
	check(Slots.load_run(self,Slots.read(24).data),"read manual slot 24")
	await scene_changed
	await physics_frame
	check(not current_scene.player.build.progress.preset and current_scene.player.build.progress.level==4,"return to personal growth")
	unload_current_scene()
	for file in files + [Slots.path(1),Slots.path(24),rules_path,Progress.profile_path(Progress.storage_path,true),Progress.profile_path(Build.storage_path,true)]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	await create_timer(.4).timeout
	print("PRESET RUN ",failures," errors")
	quit(int(failures>0))
