extends "res://tools/verify_touch.gd"

const Settings := preload("res://factory/display_options.gd")
const Title := "res://factory/title_screen.tscn"

func switch_style(foundry: bool) -> void:
	change_scene_to_file(Title)
	await scene_changed
	await process_frame
	var button := current_scene.get_node("Menu/SceneStyle") as Button
	check(Settings.foundry != foundry, "previous scene style")
	tap(button)
	await process_frame
	check(Settings.foundry == foundry, "switch scene by touch")
	check(button.text.begins_with("优化场景测试版" if foundry else "原版场景"), "active scene caption")
	Settings.settings_path = Settings.settings_path
	check(Settings.foundry == foundry and not Settings.pixel_enabled(), "persist scene independently of marker")

func check_style(foundry: bool) -> void:
	var stage = current_scene
	var floor_node = stage.get_node("Floor")
	check((floor_node.lamps != null) == foundry and (floor_node.material != null) == foundry, "lighting")
	check(floor_node.patches.front().sheet.resource_path.contains("/foundry/") == foundry, "floor texture")
	check(stage.stools.front().picture.resource_path.contains("/foundry/") == foundry, "stool texture")
	var info = stage.describe_fixture(stage.stools.front())
	check(info[4].ends_with("/stool.glb") and info[4].contains("/classic/") != foundry and load(info[4]) is PackedScene, "stool exhibit")
	check(stage.get_node("Doors").get_child(0).visual_panel.resource_path.contains("/foundry/") == foundry, "door texture")
	for box in stage.containers:
		if box.passcode:
			check(box.picture.resource_path.ends_with("electronic-safe.svg" if foundry else "classic-safe.svg"), "vault lid")

func run() -> void:
	Settings.settings_path = "user://scene-test-%d.cfg" % Time.get_ticks_usec()
	check(not Settings.foundry, "default original")
	check(Settings.store_option("map","pixel_actor",false), "existing preference")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	check_style(false)
	var snapshot := State.capture(current_scene)
	for foundry in [true,false]:
		await switch_style(foundry)
		if not State.Slots.load_run(self,bytes_to_var(var_to_bytes(snapshot))):
			check(false,"load into new style")
			break
		await scene_changed
		await physics_frame
		check_style(foundry)
		check(current_scene.vault_seed == snapshot.vault_seed, "same vault seed")
		snapshot = State.capture(current_scene)
	await switch_style(true)
	change_scene_to_file("res://pixel_top/debug_factory.tscn")
	await scene_changed
	await physics_frame
	check_style(true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.settings_path))
	print("SCENE STYLE ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
