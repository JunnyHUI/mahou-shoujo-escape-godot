extends "res://tools/verify_skills.gd"

const Terms := preload("res://factory/terms.gd")

const AlertRules := preload("res://factory/alert_rules.gd")

func talents() -> Menu:
	for node in current_scene.get_children():
		if node is Menu: return node
	return null

func equipment(body) -> Dictionary:
	var result:={}
	for slot in body._worn:
		var item=body.binding_at(slot)
		result[slot]=[item.kind,item.level,item.locked_at(slot),item.display_name]
	return result

func stock() -> Array:
	var result := []
	for box in current_scene.containers:
		result.append(box.loot.map(func(item): return [item.display_name,item.rarity]))
	return result

func run() -> void:
	var prefix := "user://alert_start_%d_" % OS.get_process_id()
	Progress.storage_path = prefix+"progress.cfg"
	Build.storage_path = prefix+"talents.cfg"
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await create_timer(0.5).timeout
	var title = current_scene
	var slider: SpinBox = title.initial
	var number: SpinBox = title.initial
	check(title.find_children("*","HSlider",true,false).is_empty(),"no initial alert slider")
	for value in range(0,101,10):
		slider.value = value
		check(number.value==value and AlertRules.initial==value,"alert: all eleven steps")
	number.value = 73
	check(slider.value==70 and number.step==10,"alert: number snaps to ten")
	slider.value = 76
	check(slider.value==80 and number.value==80,"alert: slider snaps to ten")
	var hint: Label = title.get_node("Menu/MediaBonus")
	check(hint.text.contains("+3.2%") and hint.text.contains("+1.6%"),"title bonus")
	click(title.start_button)
	await process_frame
	var page := talents()
	check(page != null and page.launch_after_save and not page.save_button.disabled,"valid build opens before starting")
	if not page:
		quit(1)
		return
	menu_key(KEY_ESCAPE)
	await process_frame
	check(talents()==null and title.start_button.has_focus() and slider.value==80,"cancel restores start")
	click(title.abilities)
	await process_frame
	page = talents()
	check(page != null and not page.launch_after_save,"standalone talents")
	click(page.allocation_button)
	click(page.save_button)
	await process_frame
	check(current_scene==title and title.abilities.has_focus(),"save without launch")
	click(title.start_button)
	await process_frame
	page = talents()
	click(page.skill_panel.next_button)
	click(page.save_button)
	await process_frame
	await process_frame
	var terms = title.get_node("TermsMenu")
	check(terms.alert==slider.value,"terms inherit alert")
	terms.set_alert(10)
	terms.page(7)
	click(terms.options.mask.more)
	click(terms.options.harness.more)
	click(terms.options.sleeve.more)
	check(terms.options.shackles.more.disabled,"cuffs possible even at low alert")
	terms.set_alert(40)
	check(not terms.selected.has("harness") and terms.options.harness.more.disabled,"automatic removal at medium")
	terms.set_alert(70)
	check(not terms.selected.has("mask") and not terms.selected.has("sleeve"),"automatic removal at high")
	click(terms.options.sleeve.more)
	check(terms.selected.get("sleeve")==2,"skip unavailable regular sleeve")
	terms.set_alert(90)
	check(terms.selected.is_empty(),"reinforced sleeve removed")
	terms.set_alert(80)
	terms.page(0)
	click(terms.options.capacity.more)
	check(not terms.options.rest.more.disabled,"stamina rules can coexist")
	click(terms.options.rest.more)
	terms.toggle("tough",1)
	terms.toggle("drones",1)
	terms.toggle("traps",2)
	terms.toggle("dark",1)
	for key in Terms.RULES:
		if Terms.RULES[key][0]<7 and not terms.selected.has(key): terms.toggle(key,1)
	var original_selection: Dictionary = terms.selected.duplicate()
	for key in Terms.RULES:
		if original_selection.has(key) and original_selection[key]!=Terms.RULES[key][3].size(): terms.toggle(key,Terms.RULES[key][3].size())
	check(terms.summary.capped and terms.summary.total==133+Terms.alert_points(80),"max preview caps all pools")
	for key in original_selection:
		if terms.selected[key]!=original_selection[key]: terms.toggle(key,original_selection[key])
	terms.toggle("heels",1)
	terms.toggle("sleeve",2)
	terms.toggle("early",2)
	terms.toggle("weak_start",2)
	terms.toggle("empty_mana",1)
	terms.toggle("no_cargo",1)
	terms.page(-2)
	var expected:=equipment(terms.preview_area.model)
	var total := Terms.points(terms.selected)
	check(terms.selected.size()==49 and total>20,"all rules selected")
	check(terms.summary.gains[1].text=="+%.1f%%"%(Terms.bonus(total+Terms.alert_points(80)).y*.01),"preview uses full danger")
	click(terms.start)
	await scene_changed
	await physics_frame
	var patrol = current_scene.get_node("PatrolEncounter")
	check(expected==equipment(current_scene.player.body),"exact preview loadout")
	check(current_scene.player.mana<1 and absf(current_scene.player.stamina/current_scene.player.stamina_limit-.2)<.01,"reduced starting resources")
	check(absf(patrol._inspection_left-30)<1,"first inspection")
	check(current_scene.initial_alert==80 and patrol.alert.value==80,"initial alert snapshot")
	check(current_scene.Terms.rank("capacity")==1 and current_scene.Terms.danger==total,"selected terms installed")
	check(current_scene.traps.plates.size()==75,"extra plates at high alert")
	check(patrol.units.size()>=patrol.Routes.BASE.size()+1,"extra drone")
	var plates = current_scene.traps
	var favoured := 0
	for cell in plates.plates:
		if Vector2(cell)*plates.GRID in plates.preferred: favoured+=1
	check(favoured>0,"priority pressure plate sites")
	var reset_cell = plates.plates.keys()[0]
	plates.spent[reset_cell]=true
	plates.rearm[reset_cell]=82.5
	var before := stock()
	patrol.alert.change(5)
	AlertRules.initial = 0
	var data := State.capture(current_scene)
	check(data.initial_alert==80 and Slots._can_restore(data),"save original alert")
	data.world.rearm[reset_cell]=-1.0
	check(not Slots._can_restore(data),"reject invalid rearm timer")
	data.world.rearm[reset_cell]=82.5
	data.term_progress={"buildup":4}
	check(not Slots._can_restore(data),"reject excessive counter")
	data.term_progress={}
	data.terms["rest"]=6
	check(not Slots._can_restore(data),"reject unknown clause level")
	data.terms["rest"]=1
	for invalid in [-1,101,"50"]:
		data.initial_alert = invalid
		check(not Slots._can_restore(data),"invalid initial alert")
	data.initial_alert = 80
	check(Slots.load_run(self,bytes_to_var(var_to_bytes(data))),"load start snapshot")
	await scene_changed
	await physics_frame
	check(not has_meta(&"load_error") and current_scene.initial_alert==80 and current_scene.get_node("PatrolEncounter").alert.value==85,"independent live alert")
	check(current_scene.Terms.rank("tough")==1 and Terms.danger==total and Terms.active.size()==49,"terms retained on restore")
	check(current_scene.traps.rearm.get(reset_cell,0)>81 and current_scene.traps.spent.has(reset_cell),"plate timer restored")
	check(before==stock(),"same box contents on load")
	await test_abandon_and_hardcore()
	unload_current_scene()
	await create_timer(0.5).timeout
	for path in [Build.storage_path,Progress.storage_path]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("ALERT START ",checks," checks ",errors," errors")
	quit(int(errors>0))

func test_abandon_and_hardcore() -> void:
	var menu = current_scene.get_node("Overlay/Location/PauseMenu")
	check(menu.open_menu() and not menu.save_button.disabled, "normal run can save")
	await process_frame
	click(menu.term_button)
	await process_frame
	var view=menu.get_node("TermsMenu")
	check(view.viewing and view.selected==current_scene.Terms.active,"pause shows clauses")
	view.toggle("capacity",2)
	check(view.selected.capacity==1,"pause clauses are read only")
	click(view.start)
	await process_frame
	await process_frame
	click(menu.abandon)
	await process_frame
	check(menu.confirmation.visible and menu.cancel_abandon.has_focus(), "abandon defaults to cancel")
	menu_key(KEY_ESCAPE)
	await process_frame
	check(menu.home.visible and menu.abandon.has_focus() and paused, "back cancels abandonment")
	click(menu.abandon)
	await process_frame
	click(menu.confirm_abandon)
	await scene_changed
	await create_timer(0.5).timeout
	check(not paused and not FileAccess.file_exists(Progress.storage_path), "return without settlement")
	var title = current_scene
	var slider: SpinBox = title.initial
	check(not title.hardcore.visible and not slider.is_visible_in_tree(),"title: alert details start folded")
	click(title.alert_button)
	check(title.hardcore.visible and slider.is_visible_in_tree(),"title: open alert controls")
	var toggle: CheckButton = title.hardcore
	check(toggle.disabled and not toggle.button_pressed, "hardcore off at start")
	slider.value = 40
	click(toggle)
	check(toggle.button_pressed, "hardcore at medium threshold")
	slider.value = 30
	check(toggle.disabled and not toggle.button_pressed, "lowering alert clears mode")
	slider.value = 70
	check(not toggle.disabled and not toggle.button_pressed, "high alert still opt-in")
	click(toggle)
	slider.value = 40
	check(toggle.button_pressed, "keep selection at medium")
	check(toggle.get_global_rect().position.y >= title.start_button.get_global_rect().end.y, "toggle clears actions")
	click(title.start_button)
	await process_frame
	var page := talents()
	click(page.skill_panel.next_button)
	click(page.save_button)
	await process_frame
	await process_frame
	var terms = title.get_node("TermsMenu")
	check(terms.alert==slider.value,"terms inherit alert")
	check(terms.hardcore and terms.selected.is_empty(),"fresh hardcore run starts without terms")
	terms.toggle("elite",1)
	terms.set_alert(30)
	check(not terms.hardcore and terms.selected.is_empty(),"lower alert removes elite repair and hardcore")
	terms.set_alert(40)
	click(terms.panel.get_node("Hard"))
	terms.toggle("chase",3)
	check(terms.summary.total==60 and terms.summary.gains[1].text=="+24.0%","hardcore doubles before step")
	check(terms.summary.rates[2].text=="25.8%","hardcore media preview")
	click(terms.start)
	await scene_changed
	await physics_frame
	check(current_scene.hardcore and current_scene.initial_alert == 40, "hardcore launched from talents")
	current_scene.get_node("PatrolEncounter").change_alert(-5)
	check(not State.blocked(current_scene).is_empty() and State.capture(current_scene).is_empty(), "no snapshot after alert falls")
	menu = current_scene.get_node("Overlay/Location/PauseMenu")
	check(menu.open_menu() and menu.save_button.disabled and not menu.load_button.disabled, "hardcore disables save only")
	menu._open_saves(true)
	check(menu.panel.visible, "direct save menu blocked")
	await process_frame
	click(menu.abandon)
	await process_frame
	click(menu.cancel_abandon)
	await process_frame
	check(menu.home.visible and menu.save_button.disabled, "cancel keeps hardcore")
	click(menu.abandon)
	await process_frame
	click(menu.confirm_abandon)
	await scene_changed
	check(not paused and not AlertRules.hardcore_requested and not FileAccess.file_exists(Progress.storage_path), "abandon clears mode without settlement")
