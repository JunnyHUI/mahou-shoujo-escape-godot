extends "res://tools/verify_touch.gd"

const Keys := preload("res://factory/key_bindings.gd")
const Options := Keys.Options
const Help := preload("res://factory/guide_help.gd")

func key_event(code: Key, down := true) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	return event

func press_key(code: Key) -> void:
	for down in [true,false]:
		Input.parse_input_event(key_event(code,down))
		Input.flush_buffered_events()

func run() -> void:
	var file := "user://test_keys_%d.cfg" % OS.get_process_id()
	Options.settings_path = file
	var manager := root.get_node("KeyboardBindings") as Keys
	manager.reload_keys()
	check(Keys.valid(Keys.defaults), "defaults valid")
	var invalid := Keys.defaults.duplicate()
	invalid[&"interact"] = KEY_W
	check(not manager.save_layout(invalid) and Keys.bindings == Keys.defaults, "reject conflicting layout")
	check(Keys.conflict(Keys.defaults, &"pick_hit", KEY_P) == &"trial_pause", "trial conflict")
	check(Keys.conflict(Keys.defaults, &"pick_hit", KEY_E) == &"", "field and trial can share")
	check(Keys.key_name(KEY_COMMA) == "," and Keys.key_name(KEY_SPACE) == "空格", "short labels")
	check(Options.store_option("map", "pixel_actor", false), "unrelated preference")
	for action in ProjectSettings.get_property_list():
		var path := String(action.name)
		if not path.begins_with("input/") or path.begins_with("input/ui_"): continue
		var events: Array = ProjectSettings.get_setting(path).events
		if not events.is_empty() and events[0] is InputEventKey:
			check(Keys.defaults.has(path.trim_prefix("input/")), "configurable "+path)
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await process_frame
	tap(current_scene.get_node("Menu/Audio"))
	await process_frame
	var menu = current_scene.get_node("AudioMenu")
	tap(menu.keys_tab)
	await process_frame
	await process_frame
	var kb = menu.keyboard
	check(kb.is_visible_in_tree() and not menu.audio_page.visible, "keyboard tab")
	check(kb.reset.disabled, "reset disabled at defaults")
	tap(kb.buttons[&"move_north"])
	press_key(KEY_UP)
	check(kb.listening == &"move_north" and not kb.confirm.visible, "arrow reserved")
	press_key(KEY_ESCAPE)
	check(kb.listening == &"" and kb.is_visible_in_tree(), "escape cancels capture")
	tap(kb.buttons[&"move_north"])
	press_key(KEY_S)
	await process_frame
	await process_frame
	check(kb.caps[&"move_north"].text == "W → S", "preview exchange")
	check(kb.confirm.visible and Keys.label(&"move_north") == "W", "conflicting key needs confirmation")
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("keys.png"))
	tap(kb.confirm)
	check(Keys.label(&"move_north") == "S" and Keys.label(&"move_south") == "W", "swap")
	check(Keys.fall_code(key_event(KEY_S)) == KEY_W and Keys.fall_label(KEY_W) == "S", "balance uses directions")
	check(key_event(KEY_UP).is_action("move_north"), "arrow preserved")
	for action in Keys.defaults:
		if not InputMap.has_action(action): continue
		var original: Array = ProjectSettings.get_setting("input/"+action).events
		for i in range(1,original.size()):
			check(InputMap.action_has_event(action, original[i]), "secondary retained "+action)
	tap(kb.tabs["交互"])
	await process_frame
	await process_frame
	tap(kb.buttons[&"interact"])
	press_key(KEY_X)
	check(key_event(KEY_X).is_action("interact") and not key_event(KEY_E).is_action("interact"), "new interaction replaces old")
	check("按住 X" in str(Help.topics(false)), "help uses new key")
	tap(kb.buttons[&"map"])
	press_key(KEY_N)
	tap(kb.tabs["法术栏"])
	await process_frame
	await process_frame
	tap(kb.buttons[&"spell_1"])
	press_key(KEY_O)
	check(Keys.spell_codes[0] == KEY_O, "spell slot key")
	press_key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(not current_scene.has_node("AudioMenu"), "escape returns to title")
	var cfg := ConfigFile.new()
	check(cfg.load(file) == OK and not cfg.get_value("map","pixel_actor",true), "preserve unrelated preferences")
	Options.settings_path = file + ".empty"
	manager.reload_keys()
	check(Keys.bindings == Keys.defaults, "fresh preferences use defaults")
	Options.settings_path = file
	manager.reload_keys()
	check(Keys.label(&"interact") == "X" and Keys.spell_codes[0] == KEY_O, "persisted layout reloaded")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	await process_frame
	press_key(KEY_M)
	check(not current_scene.overview.visible, "old key no longer opens map")
	press_key(KEY_N)
	check(current_scene.overview.visible and paused, "new key opens map")
	press_key(KEY_N)
	await process_frame
	check(not current_scene.overview.visible and not paused, "new key closes map")
	var pause = current_scene.get_node("Overlay/Location/PauseMenu")
	check(pause.open_menu(), "pause")
	await process_frame
	await process_frame
	tap(pause.home.get_node("Audio"))
	await process_frame
	menu = pause.get_node("AudioMenu")
	tap(menu.keys_tab)
	await process_frame
	await process_frame
	kb = menu.keyboard
	check(kb.caps[&"move_north"].text == "S", "pause displays saved change")
	tap(kb.buttons[&"move_north"])
	press_key(KEY_I)
	check(Keys.label(&"move_north") == "I" and paused, "capture in pause")
	tap(kb.buttons[&"posture_crouch"])
	press_key(KEY_F8)
	check(key_event(KEY_F8).is_action_pressed("posture_crouch") and not key_event(KEY_F4).is_action_pressed("posture_crouch"), "replace function key")
	await process_frame
	tap(kb.reset)
	press_key(KEY_ESCAPE)
	check(Keys.label(&"move_north") == "I" and kb.is_visible_in_tree(), "cancel reset")
	await process_frame
	await process_frame
	tap(kb.reset)
	await process_frame
	await process_frame
	tap(kb.confirm)
	manager.reload_keys()
	check(Keys.bindings == Keys.defaults and key_event(KEY_E).is_action("interact"), "reset saved")
	press_key(KEY_ESCAPE)
	await process_frame
	await process_frame
	check(paused and pause.panel.visible, "back stays paused")
	pause._resume()
	press_key(KEY_M)
	check(current_scene.overview.visible, "map reset without restart")
	if current_scene.overview.visible: press_key(KEY_M)
	unload_current_scene()
	await create_timer(0.6).timeout
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("KEYS ",checks," checks ",errors," errors")
	quit(int(errors>0))
