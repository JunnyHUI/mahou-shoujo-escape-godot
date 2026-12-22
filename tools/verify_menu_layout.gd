extends "res://tools/verify_touch.gd"

const Language := preload("res://factory/game_language.gd")

func _settle() -> void:
	for frame in 4: await process_frame

func _check_controls(panel: Control) -> void:
	var bounds := root.get_visible_rect().grow(.5)
	var visible: Array[Control] = []
	for node: BaseButton in panel.find_children("*","BaseButton",true,false):
		if not node.is_visible_in_tree(): continue
		var rect := node.get_global_rect()
		check(bounds.encloses(rect), "menu within viewport " + str(node.name))
		for earlier in visible:
			check(not rect.intersects(earlier.get_global_rect()), "overlapping menu actions %s/%s" % [node.name,earlier.name])
		visible.append(node)

func _check_slots(menu: Control) -> void:
	check(menu.rows.size() == 24 and menu.tabs.size() == 6, "24 save slots on six pages")
	for i in menu.tabs.size():
		tap(menu.tabs[i])
		await _settle()
		check(menu.page == i and menu.tabs[i].button_pressed, "select save page %d" % i)
		for j in menu.rows.size():
			var row: Button = menu.rows[j]
			check(row.is_visible_in_tree() == (j / 4 == i), "save page %d shows correct slot range" % i)
			if row.visible: check(row.size.y >= 52, "save slot touch target")
		_check_controls(menu)

func run() -> void:
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	var title = current_scene
	for extent in [Vector2i(1024,640),Vector2i(1280,720),Vector2i(1280,960)]:
		root.size = extent
		for locale in Language.Codes:
			Language.apply(locale)
			await _settle()
			_check_controls(title.get_node("Menu"))
			var button: Button = title.start_button
			var text := button.get_theme_font("font").get_string_size(tr(button.text),HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size"))
			check(text.x + button.get_theme_stylebox("normal").content_margin_left <= button.get_node("Arrow").position.x, "start clears arrow " + locale)
	Language.apply("zh_CN")
	tap(title.get_node("Menu/Help"))
	await _settle()
	var guide = title.get_node("FieldGuide")
	check(guide.back.is_visible_in_tree() and guide.page == Guide.Page.HELP, "help opens directly")
	tap(guide.tabs[Guide.Page.BINDINGS])
	await _settle()
	check(guide.index.get_item_icon(0) != null and guide.active.has("variants"), "guide uses gear marks")
	tap(guide.back)
	await _settle()
	tap(title.get_node("Menu/Load"))
	await _settle()
	var load_menu = title.get_node("SaveMenu")
	for extent in [Vector2i(1024,640),Vector2i(1280,720),Vector2i(1280,960)]:
		root.size = extent
		await _settle()
		await _check_slots(load_menu)
	tap(load_menu.back)
	await _settle()
	check(title.get_node("Menu/Load").has_focus(), "restore load focus")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	await _settle()
	var hud = current_scene.get_node("Overlay/Location")
	var menu = hud.get_node("PauseMenu")
	tap(hud.console.pause_button)
	await _settle()
	check(paused and menu.spread.visible, "pause by touch")
	_check_controls(menu.spread)
	check(menu.commands.get_global_rect().end.x < menu.home.global_position.x, "separate action and options columns")
	check(menu.current_room.text == hud.console.location.text and menu.elapsed.text == hud.console.run_clock.text, "pause reflects HUD")
	var stamp: float = current_scene.run_seconds
	for action in [menu.save_button,menu.load_button]:
		tap(action)
		await _settle()
		var slots = menu.get_node("SaveMenu")
		check(slots.saving == (action == menu.save_button) and not menu.panel.visible, "open slots from pause")
		await _check_slots(slots)
		tap(slots.back)
		await _settle()
		check(paused and current_scene.run_seconds == stamp and action.has_focus(), "return to pause without advancing time")
	tap(menu.resume)
	await _settle()
	check(not paused and not menu.visible, "resume")
	print("MENU LAYOUT ",checks," checks ",errors," errors")
	quit(int(errors > 0))
