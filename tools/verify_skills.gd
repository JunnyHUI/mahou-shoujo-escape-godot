extends "res://tools/verify_touch.gd"

const Build := preload("res://player/talent_build.gd")
const Skills := Build.Skills
const Progress := Build.Progress
const Slots := preload("res://factory/save_slots.gd")
const Loot := preload("res://factory_loot.gd")
const Report := preload("res://factory/escape_report.gd")
const Menu := preload("res://factory/talent_menu.gd")
const Spell := preload("res://player/spell.gd")

func click(button: Button) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = button.get_global_rect().get_center()
	for down in [true,false]:
		ev.pressed = down
		root.push_input(ev,true)

func profile() -> void:
	var p := Progress.new()
	p.run_id = "test"
	var bag := Progress.Inventory.new()
	for i in 3:
		check(bag.receive(Loot.recording(&"home",1),bag.Slot.LEFT_HAND,1),"tape stack")
	bag.move_pocket_item(bag.Slot.LEFT_HAND,bag.Slot.size(),1)
	for id in [&"home",&"swift",&"home"]:
		check(bag.receive(Loot.recording(id,1),bag.Slot.RIGHT_HAND,1),"mixed tape stack")
	var cargo := Progress.Cargo.new(bag,&"exit")
	check(cargo.recordings=={&"home":5,&"swift":1} and cargo.score==0,"inventory and backpack")
	var report := Report.new()
	root.add_child(report)
	report.present(p,cargo,0,0,true)
	check(p.tapes.is_empty(),"preview")
	report.present(p,cargo,0,0,false)
	check(report.saved and p.skill_level(&"home")==2 and p.skill_level(&"swift")==1,"successful settlement")
	var again := Progress.new()
	again.run_id = "test"
	check(again.bank(again.credit,cargo.recordings) and again.tapes[&"home"]==5,"no double credit")
	check(again.bank(again.credit,{&"home":6}) and again.tapes[&"home"]==6,"replay only pays difference")
	check(again.bank(18000), "save former level cap")
	again = Progress.new()
	check(again.level == 19 and again.budget == 30 and Progress.xp_label(again.credit) != "已满级", "former cap continues to earn XP")
	again.run_id = "next"
	check(again.bank(19000) and again.level == 20 and again.budget == 31, "advance past former cap")
	again.run_id = "more"
	var all := {}
	for id in Skills.NAMES: all[id]=13
	check(again.bank(Progress.LIMIT,all),"credit to cap")
	check(Progress.LIMIT == 30000 and Progress.level_at(29999) == 30 and again.level == 31 and again.budget == 42, "last level threshold")
	check(not again.bank(30001) and Progress.new().credit == 30000, "reject credit above cap")
	again.run_id = "max"
	check(again.bank(Progress.LIMIT,{&"home":3}) and again.gains({&"home":3}).is_empty(),"tapes at xp cap")
	for i in 15:
		check(Skills.level(i)==(0 if i==0 else (1 if i<5 else (2 if i<13 else 3))),"thresholds")
	for i in 11:
		check(Skills.level(i,&"wave")==int(i>=1)+int(i>=4)+int(i>=9),"uncommon thresholds")
	check(again.tapes[&"wave"]==9 and Skills.progress(3,&"wave")=="2 / 3" and Skills.progress(4,&"wave")=="0 / 5","uncommon progress and cap")
	for i in 8:
		check(Skills.level(i,&"toes")==int(i>=1)+int(i>=3)+int(i>=6),"rare thresholds")
	check(again.tapes[&"toes"]==6 and Skills.progress(3,&"toes")=="0 / 3","rare progress and cap")
	cargo.recordings = all
	report.present(p,cargo,0,0,true)
	for i in 4: await process_frame
	check(report.tapes.get_child_count()==all.size() and report.tapes.size.y>report.tape_scroll.size.y,"large tape report wraps")
	report.tape_scroll.scroll_vertical = 10000
	await process_frame
	check(report.tape_scroll.scroll_vertical>0 and report.tapes.get_child(-1).get_global_rect().end.y<=report.tape_scroll.get_global_rect().end.y+1,"last tape reachable")
	report.free()

func menu_key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	for down in [true, false]:
		key.pressed = down
		root.push_input(key, true)

func skill_page() -> void:
	var menu := Menu.new()
	root.add_child(menu)
	await process_frame
	var page = menu.skill_panel
	check(page != null and menu.skill_button.button_pressed and not menu.allocation.visible, "skills open first")
	check(page.empty.visible and not page.switches[0].visible and page.progress.text.ends_with("0 / 1") and page.goal.text == "→ 学会", "fresh profile previews locked skills without actions")
	menu_key(KEY_DOWN)
	check(page.choice == 1 and page.title.text == Skills.NAMES[&"swift"], "direction updates preview")
	tap(page.next_button)
	await process_frame
	check(menu.skill_panel == null and menu.allocation.visible and menu.allocation_button.button_pressed and
			not menu.skill_button.button_pressed and menu.plus[0].has_focus(), "next opens talent allocation")
	menu.build.progress.tapes = {&"swift": 13, &"eye": 7, &"affinity": 4, &"luck": 3}
	check(menu.build.set_skill(&"affinity", true), "partly equipped profile")
	tap(menu.skill_button)
	await process_frame
	page = menu.skill_panel
	check(page.choice == 8 and page.rows[8].has_focus() and page.shortcuts[8].visible, "open at equipped uncommon skill")
	check(page.progress.text.ends_with("0 / 5") and page.goal.text == "→ 3 级" and page.status.text.contains("2 级"), "uncommon tape requirement")
	tap(page.tabs[0])
	await process_frame
	check(page.choice == 1 and page.progress.text == "已满级" and page.goal.text.is_empty(), "first learned skill on tab")
	tap(page.switches[2])
	check(page.choice == 2 and page.progress.text.ends_with("2 / 8") and page.goal.text == "→ 3 级" and menu.build.skills.size() == 1, "insufficient slots still allow preview")
	tap(page.shortcuts[8])
	check(page.choice == 8 and page.rows[8].has_focus() and menu.build.skill(&"affinity") == 2, "shortcut changes group without removing skill")
	tap(page.tabs[0])
	check(page.choice == 2, "remember selection across groups")
	tap(page.rows[1])
	menu_key(KEY_RIGHT)
	check(page.switches[1].has_focus(), "right reaches learnable action")
	menu_key(KEY_ENTER)
	check(menu.build.skill(&"swift") == 3 and page.shortcuts[1].visible, "keyboard equip")
	menu_key(KEY_LEFT)
	check(page.rows[1].has_focus(), "left returns to skill")
	tap(page.switches[1])
	check(not menu.build.skill(&"swift") and not page.shortcuts[1].visible, "touch unequip")
	tap(page.tabs[2])
	check(page.choice == 20 and page.progress.text.ends_with("0 / 3") and page.goal.text == "→ 3 级", "rare tab starts at learned skill with correct threshold")
	tap(menu.allocation_button)
	await process_frame
	check(menu.allocation.visible and menu.skill_panel == null and menu.build.skill(&"affinity") == 2, "tab keeps skills")
	menu.free()

func packed_page() -> void:
	var menu := Menu.new()
	var build := menu.build
	build.progress.credit = Progress.LIMIT
	check(build.capacity() == 3 and not build.adjust_slots(13) and build.remaining() == 42, "reject bulk purchase beyond 15")
	check(build.adjust_slots(11) and build.capacity() == 14, "reach 14 skill slots")
	for id in Skills.NAMES:
		build.progress.tapes[id] = Skills.thresholds(id).back()
		build.set_skill(id, true)
	root.add_child(menu)
	menu._open_skills()
	await process_frame
	var page = menu.skill_panel
	check(not page.plus.disabled, "15th slot is available")
	tap(page.plus)
	check(build.capacity() == 15 and build.remaining() == 30 and page.plus.disabled, "15 total slots including base")
	tap(page.plus)
	check(not build.adjust_slots(1) and build.capacity() == 15 and build.remaining() == 30, "no sixteenth slot or charge")
	click(page.minus)
	check(build.capacity() == 14 and not page.plus.disabled and build.remaining() == 31, "refunding reopens slot purchase")
	click(page.plus)
	for i in 3:
		menu._adjust(i, 10)
	check(build.points == Vector3i(10,10,10) and build.remaining() == 0 and build.capacity() == 15, "full attributes and slots use every level point")
	check(Skills.valid(build.skills,12) and not Skills.valid(build.skills,13), "strict limit on new configurations")
	var end := 0.0
	var equipped := 0
	for i in page.shortcuts.size():
		var shortcut: Button = page.shortcuts[i]
		if not shortcut.visible: continue
		equipped += 1
		check(shortcut.position.x >= end and shortcut.get_rect().end.x < 924, "full loadout keeps each shortcut clear of its neighbors and cancel")
		end = shortcut.get_rect().end.x
	check(equipped == build.skills.size() and equipped > 5 and page.plus.disabled, "compact loadout and talent cap")
	for i in page.rows.size():
		page._jump(i)
		await process_frame
		var id: StringName = page.ids[i]
		check(page.title.text == Skills.NAMES[id] and page.rows[i].has_focus(), "review skill " + str(id))
		for n in 3:
			var label: Label = page.descriptions[n]
			check(label.size.y <= 108 and label.accessibility_name == Skills.rank_effect(id,n+1), "rank fits " + str(id))
			if id == &"current":
				check(page.note.text.contains("震动装备") and label.text == "%d%%" % roundi(100 * Skills.CONVERSION[n+1]), "source and conversion rate")
				check(label.accessibility_name.contains("震动装备") and label.accessibility_name.contains(label.text), "standalone conversion description")
			else:
				check(label.text == Skills.rank_effect(id,n+1) and label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT, "restore rank text " + str(id))
		if Skills.CONTEXT.has(id):
			check(page.note.text == Skills.CONTEXT[id] and Skills.description(id,1) == page.note.text + page.descriptions[0].text, "shared condition " + str(id))
	menu.free()

func old_loadout() -> Dictionary:
	var learned := {}
	for id in Skills.COMMON + [&"affinity", &"current", &"focus"]:
		learned[id] = 2
	return learned

func legacy_profile() -> void:
	var path := Build.storage_path
	Build.storage_path += ".old"
	var config := ConfigFile.new()
	config.set_value("build", "extra_slots", 16)
	config.set_value("build", "skills", old_loadout().keys())
	config.set_value("sensitivity", "thigh_root", 5)
	config.set_value("sensitivity", "sole", 3)
	check(config.save(Build.storage_path) == OK, "older settings fixture")
	var build := Build.new()
	check(build.capacity() == 15 and build.remaining() == 30 and Skills.cost(build.skills) == 15, "legacy profile refunds four talent points")
	check(build.skill(&"current") == 0 and build.skill(&"focus") > 0 and build.progress.skill_level(&"current") == 3, "keep earlier picks and later skills that fit without losing tapes")
	check(build.sensitivity[&"thigh_root"] == 5 and build.sensitivity[&"sole"] == 1 and build.sensitivity_remaining() == 0, "only trim excess sensitivity")
	check(build.save() and Build.new().skills == build.skills, "capped profile round trip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Build.storage_path))
	Build.storage_path = path

func legacy_run() -> void:
	var stage = load(Slots.DEBUG_MAP).instantiate()
	var original = stage.get_node("Player").build
	original.points = Vector3i.ZERO
	original.extra_slots = 17
	original.skills = old_loadout()
	original.skills.erase(&"affinity")
	original.skills.merge({&"stride":2, &"affinity":2, &"luck":3})
	original.sensitivity.assign({&"thigh_root":5, &"sole":3})
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	var data: Dictionary = bytes_to_var(var_to_bytes(stage.RunState.capture(stage)))
	check(not Slots._can_restore(data), "reject a current run above the cap")
	data.build.erase("skill_revision")
	check(Slots._can_restore(data), "old over-cap run remains readable")
	if not Slots.load_run(self, data):
		check(false, "load legacy run")
		return
	await scene_changed
	await physics_frame
	if not current_scene or has_meta(&"load_error"):
		check(false, "legacy map must regenerate")
		return
	var restored = current_scene.player.build
	check(restored.capacity() == 15 and restored.remaining() == 30 and Skills.cost(restored.skills) == 15, "legacy run restores within cap")
	check(restored.skill(&"stride") == 2 and not restored.skill(&"current") and restored.sensitivity_remaining() == 0, "preserve recorded ranks and allocation")
	check(restored.skill(&"affinity") == 2 and restored.skill(&"luck") == 3, "retain map and loot skills before other skills")
	check(Slots._can_restore(current_scene.RunState.capture(current_scene)), "next save has a valid current loadout")

func menu_flow() -> void:
	var menu := Menu.new()
	root.add_child(menu)
	await process_frame
	click(menu.skill_button)
	await process_frame
	var panel = menu.skill_panel
	check(panel!=null and panel.visible and panel.rows.size()==Skills.NAMES.size(),"skill menu opens")
	if not panel: return
	click(panel.switches[0])
	click(panel.switches[2])
	check(Skills.cost(menu.build.skills)==3 and panel.switches[1].disabled,"one plus two slots")
	click(panel.plus)
	check(menu.build.extra_slots==1 and menu.build.remaining()==Progress.MAXIMUM-1 and not panel.switches[1].disabled,"buy slot")
	click(panel.switches[1])
	check(panel.minus.disabled and not menu.build.adjust_slots(-1),"cannot refund occupied slot")
	click(panel.switches[1])
	click(panel.minus)
	check(menu.build.extra_slots==0 and menu.build.remaining()==Progress.MAXIMUM,"refund")
	click(panel.switches[2])
	click(panel.tabs[1])
	check(not panel.rows[0].visible and panel.rows[8].visible and not panel.switches[8].disabled,"uncommon tab")
	click(panel.switches[8])
	check(menu.build.skill(&"affinity")==3 and panel.switches[9].disabled,"shared capacity")
	click(panel.switches[8])
	click(panel.tabs[2])
	check(panel.rows[15].visible and not panel.rows[8].visible,"rare tab")
	click(panel.switches[15])
	check(menu.build.skill(&"toes")==3 and panel.switches[18].disabled,"rare capacity")
	click(panel.switches[15])
	click(panel.tabs[0])
	click(panel.switches[2])
	check(panel.rows[0].visible and not panel.rows[8].visible,"return to common tab")
	menu._close_skills()
	check(menu.build.save(),"save selection")
	var copy := Build.new()
	check(copy.skills=={&"home":3,&"eye":3},"reload selection")
	menu.free()
	var build := Build.new()
	check(build.adjust_slots(8),"capacity")
	for id in Skills.COMMON:
		if not build.skill(id): check(build.set_skill(id,true),"equip "+str(id))
	build.points=Vector3i(1,1,2)
	build.equip(Build.BLADE,true)
	build.adjust_sensitivity(&"sole",6)
	check(build.remaining()==Progress.MAXIMUM-12 and build.save(),"save full loadout")

func run() -> void:
	var prefix := "user://skill_test_%d_" % OS.get_process_id()
	Progress.storage_path=prefix+"progress.cfg"
	Build.storage_path=prefix+"talents.cfg"
	await skill_page()
	await packed_page()
	await profile()
	legacy_profile()
	await menu_flow()
	change_scene_to_file(Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var stage=current_scene
	var actor=stage.player
	var body=actor.body
	check(actor.home_rank==3 and actor.strength==7 and actor.dexterity==4 and actor.stamina_limit==165,"starting stats")
	check(actor.mana_storage_capacity==170 and actor.mana_limit==110 and is_equal_approx(actor.base_move_speed(),actor.speed*1.15),"reserve and movement")
	var start:Vector2=actor.position
	var rooms:={}
	for patch in stage.get_node("Floor").patches: rooms[patch.name]=patch.area.get_center()
	actor.position=rooms["档案室"]
	actor.sync_skill_room()
	check(actor.home_rank==0 and actor.strength==4 and actor.dexterity==1 and actor.stamina<=120,"leave room")
	actor.position=rooms["员工休息室"]
	actor.sync_skill_room()
	check(actor.home_rank==3 and actor.stamina==120,"rest room, no free refill")
	actor.position=start
	actor.sync_skill_room()
	for level in [1,2,3]:
		actor.build.skills[&"breath"]=level
		check(actor.breathing_bonus()==0.25,"breathing cap")
		for advanced in [false,true]:
			body.equip_binding(&"mouth",State.Binding.Kind.BALL_GAG,advanced)
			check(actor.breathing_bonus()==([0.0,0.125,0.0 if advanced else 0.25][level-1]),"mouth penalty")
			body.take_off(&"mouth")
	var sheet=stage.get_node("Overlay/Location/BodyInspector")
	sheet.effects._refresh()
	for i in 8: check(sheet.effects.buttons[sheet.effects.first_skill+i].visible,"buff icon")
	var survey=stage.perception
	var site=stage.crevices[0]
	var saved_pos:Vector2=site.global_position
	site.global_position=actor.global_position+Vector2(45,0)
	survey.known.erase(site)
	actor.build.skills[&"eye"]=1
	check(not survey._can_discover(site,true,null),"eye one excludes distant crack")
	actor.build.skills[&"eye"]=2
	check(survey._can_discover(site,true,null),"eye two discovers in-sight crack")
	site.global_position=saved_pos
	actor.build.skills[&"eye"]=3
	survey.on_spell_cast(actor.PERCEPTION,Spell.Result.FAILED,Spell.Method.HANDS)
	check(survey.directions.targets.is_empty(),"failed perception")
	survey.on_spell_cast(actor.PERCEPTION,Spell.Result.SUCCESS,Spell.Method.HANDS)
	check(survey.directions.targets.has(0) and survey.directions.targets.has(2),"spring and safe")
	for i in survey.directions.targets:
		check(not survey.known.has(survey.directions.targets[i]),"direction does not discover")
	var spring=survey.directions.targets.get(0)
	if spring:
		survey.observe(spring)
		survey.directions.update(stage)
		check(not survey.directions.targets.has(0),"remove discovered target")
	for i in 4:
		actor.build.skills[&"blade"]=i
		check(actor.blade_limit()==[2,3,4,4][i],"blade limits")
	var drops=stage.get_node("GroundItems").get_child_count()
	var point:=&"ankle"
	body.set_sample_worn(point,true,State.Binding.Kind.BELT)
	sheet._select(point)
	var source=actor.escape.BLADE_SOURCE
	check(not sheet.tool_buttons[source].visible,"no charges before cast")
	actor.spell_rng.seed=1
	actor.cast_spell(Build.BLADE)
	actor._advance_cast(50.0)
	check(actor.direct_blade() and actor.magic_knife.remaining_uses==4 and drops==stage.get_node("GroundItems").get_child_count(),"direct charges")
	check(actor.escape.tool_at(point,source)==actor.magic_knife,"cut available")
	var button:Button=sheet.tool_buttons[source]
	check(button.visible and button.get_meta(&"tool").remaining_uses == 4 and button.accessibility_description.contains("魔力刃"),"direct blade action in detail")
	button.pressed.emit()
	if actor.escape.target: actor.escape.advance(50.0)
	check(actor.magic_knife.remaining_uses==3,"use one charge")
	var data:=State.capture(stage)
	var bad:=data.duplicate(true)
	bad.build.skills[&"home"]=4
	check(not Slots._can_restore(bad),"invalid rank")
	check(Slots.load_run(self,bytes_to_var(var_to_bytes(data))),"run save")
	await scene_changed
	await physics_frame
	stage=current_scene
	actor=stage.player
	check(actor.build.skills.size()==8 and actor.home_rank==3 and actor.magic_knife.remaining_uses==3,"restore skills and uses")
	check(stage.perception.directions.targets.has(2),"restore direction")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	stage=current_scene
	actor=stage.player
	survey=stage.perception
	var units=stage.get_node("PatrolEncounter").units
	check(not units.is_empty(),"normal mode patrols")
	if not units.is_empty():
		var unit=units[0]
		unit.position=actor.position+Vector2(10,0)
		unit.show()
		unit.cargo.append(Loot.tool(0))
		actor.build.skills[&"eye"]=2
		unit.sensed_cargo=0
		survey._process(0)
		check(unit.sensed_cargo==0,"eye rank two excludes cargo")
		actor.build.skills[&"eye"]=3
		survey._process(0)
		check(unit.sensed_cargo==unit.cargo.size(),"visible enemy cargo")
		for rank in [1,2,3]:
			actor.build.skills[&"sense"]=rank
			survey.on_spell_cast(actor.PERCEPTION,Spell.Result.SUCCESS,Spell.Method.HANDS)
			check(survey.directions.targets.size()==rank,"direction count at "+str(rank))
		var enemy=survey.directions.targets.get(1)
		if enemy:
			for candidate in units:
				if candidate.health>0 and not survey.sight.can_see(candidate.global_position,false,true):
					check(actor.position.distance_to(enemy.position)<=actor.position.distance_to(candidate.position),"nearest enemy")
			stage.run_seconds+=9.99
			survey.directions.update(stage)
			check(survey.directions.targets.has(1),"tracking before timeout")
			stage.run_seconds+=0.02
			survey.directions.update(stage)
			check(not survey.directions.targets.has(1),"tracking timeout")
	unload_current_scene()
	await process_frame
	await legacy_run()
	unload_current_scene()
	await create_timer(0.5).timeout
	for path in [Build.storage_path,Progress.storage_path]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("SKILLS ",checks," checks ",errors," errors")
	quit(int(errors>0))
