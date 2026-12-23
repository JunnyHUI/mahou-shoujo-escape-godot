extends "res://tools/touch_input.gd"

const Menu := preload("res://factory/save_menu.gd")
const Build := preload("res://player/talent_build.gd")
const Progress := Build.Progress
const Slots := Menu.Slots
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
	check(menu.rows[23].visible and not menu.rows[23].disabled and menu.history.is_empty(),"empty profile shows preset outside history")
	tap(menu.rows[23])
	check(has_meta(Slots.PRESET),"24 starts a preset")
	menu.queue_free()
	if not has_meta(Slots.PRESET):
		quit(1)
		return
	await scene_changed
	await physics_frame
	var actor = current_scene.player
	var progress = actor.build.progress
	check(progress.preset and progress.level==18 and actor.build.remaining()==0 and actor.build.sensitivity_remaining()==0,"18-level ready build")
	check(not current_scene.debug_factory and not current_scene.hardcore and not actor.build.save(),"isolated normal run")
	check(progress.defeat_iron()>0 and progress.bank(progress.credit+150),"isolated rewards")
	var snapshot := Menu.State.capture(current_scene)
	check(Slots.write(1,snapshot) and Slots.read(1).data.preset,"save as player-chosen slot")
	check(Slots.load_run(self,Slots.read(1).data),"reload preset run")
	await scene_changed
	await physics_frame
	check(current_scene.player.build.progress.preset and current_scene.player.build.progress.level==18,"preset stays isolated")
	check(files.map(func(f): return FileAccess.get_sha256(f)) == hashes,"profile files unchanged")
	check(not FileAccess.file_exists(Slots.path(24)),"preset leaves slot file alone")
	var proper := snapshot.duplicate(true)
	proper.erase("preset")
	check(Slots.write(24,proper),"prior occupied slot")
	var digest := FileAccess.get_sha256(Slots.path(24))
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	current_scene._open_saves()
	menu = current_scene.get_node("SaveMenu")
	await create_timer(.4).timeout
	check(menu.preset_button.visible and menu.history.has(23),"existing save and preset coexist")
	tap(menu.preset_button)
	check(has_meta(Slots.PRESET),"shortcut starts preset")
	if not has_meta(Slots.PRESET):
		quit(1)
		return
	await scene_changed
	await physics_frame
	check(current_scene.player.build.progress.preset and FileAccess.get_sha256(Slots.path(24))==digest,"preset shortcut preserves legacy save")
	check(Slots.load_run(self,Slots.read(24).data),"read original slot")
	await scene_changed
	await physics_frame
	check(not current_scene.player.build.progress.preset and current_scene.player.build.progress.level==4,"return to personal growth")
	unload_current_scene()
	for file in files + [Slots.path(1),Slots.path(24)]:
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	await create_timer(.4).timeout
	print("PRESET RUN ",failures," errors")
	quit(int(failures>0))
