extends "res://tools/touch_input.gd"

const State = preload("res://factory/run_state.gd")
const Method = State.Binding.Method
const Guide = preload("res://factory/guide_catalog.gd")
var checks := 0
var errors := 0

# Rewind one draw so the real contact path consumes the requested outcome.
func next_plate(traps, kind: int) -> Variant:
	for i in 256:
		var state: int = traps.contact_rng.state
		if traps._roll_kind() == kind:
			traps.contact_rng.state = state
			for key in traps.plates:
				if not traps.spent.has(key): return key
			break
	return null

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("Touch: " + label)

func _initialize() -> void:
	run.call_deferred()

func check_copy(s, hud) -> void:
	var mobile := str(Guide.entries(Guide.Page.HELP, true)) + str(Guide.entries(Guide.Page.SPELLS, true))
	for key in ["按 E", "按住 E", "按住 S", "Tab", "F1", "按 C", "键盘", "手柄", "快捷键", "数字键", "滚轮", "鼠标", "Esc", "按 H", "按 M"]:
		check(not mobile.contains(key), "mobile help excludes " + key)
	check(mobile.contains("双指") and mobile.contains("长按") and mobile.contains("左上角"), "touch help gestures")
	var desktop := str(Guide.entries(Guide.Page.HELP, false))
	check(desktop.contains("按住 E") and desktop.contains("按 Tab"), "desktop guide retains bindings")
	var device = s.get_node("InputDevice")
	check(device.interaction_hint("移到身侧", true, true) == "长按　移到身侧", "touch alternate hold")
	var items = hud.get_node("InventoryBar")
	check(items.shortcut.text.is_empty() and not items.action_keys[items.transfer].visible and not items.action_keys[items.discard].visible and items.transfer.text=="换位" and items.discard.text=="丢弃" and
		items.shortcut.accessibility_name=="切换道具栏" and items.transfer.accessibility_name=="换位" and items.discard.accessibility_name=="丢弃", "touch inventory labels without keycaps")
	var techniques = hud.get_node("TechniqueBar")
	check(techniques.punch.text=="近身打" and techniques.kick.text=="飞踢", "touch techniques")
	var magic = hud.get_node("MagicHUD")
	check(magic.readouts[s.player.BOLT].shortcut.text.is_empty() and magic.bolt.accessibility_description.contains("左上角"), "spell drag handle")
	check(s.minimap.device.using_touch and s.overview.device.using_touch, "map input matches HUD")

func check_detail(s) -> void:
	var survey = s.perception
	for i in survey.findings.size():
		var world: Vector2 = survey.anchor_for(survey.findings[i])
		if world == Vector2.INF or survey.scene_at(world) != i: continue
		var at: Vector2 = s.get_canvas_transform() * world
		if not root.get_visible_rect().has_point(at): continue
		finger(0,at,true)
		if s._tap_detail != i:
			finger(0,at,false,true)
			continue
		drag(0,at+Vector2(9,0))
		check(s._tap_detail==i and s.player.movement_stick()==Vector2.ZERO,"tap tolerates finger drift")
		finger(0,at,false,true)
		check(s._tap_detail==-1 and survey.selected==-1,"cancel does not inspect")
		finger(0,at,true)
		drag(0,at+Vector2(9,0))
		finger(0,at,false)
		check(survey.selected==i,"tap inspects after drift")
		survey.close_detail()
		finger(0,at,true)
		drag(0,at+Vector2(58,0))
		check(s._tap_detail==-1 and s.player.movement_stick().x>0,"drag moves instead of inspecting")
		finger(0,at,false)
		check(survey.selected==-1,"drag release does not inspect")
		return
	check(false,"visible detail fixture")

func check_grip(s,hud) -> void:
	var p = s.player
	for slot in p.body._worn.keys():
		p.body.unlock(slot)
		p.body.take_off(slot)
	var door = s.cell_gate
	door.unlock()
	p.global_position = door.interaction_point() + door.face_normal()*12
	p.marker.global_rotation = door.global_rotation
	p.force_update_transform()
	await physics_frame
	s.camera.reset_smoothing()
	s.camera.force_update_scroll()
	await process_frame
	await process_frame
	check(hud.prompt_target==door and hud.door_prompt.visible,"door prompt in reach")
	check(hud.door_prompt.text=="抓住把手", "touch grip label")
	var at := Vector2(380,335)
	var along := Vector2.RIGHT.rotated(door.global_rotation)
	tap(hud.door_prompt)
	check(door.is_gripped(),"touch prompt grips door after lift")
	tap(hud.door_prompt)
	check(door.is_gripped(),"second tap before prompt refresh must not release the handle")
	finger(0,at,true)
	drag(0,at+along*80)
	check(door.is_gripped() and p.movement_stick().is_equal_approx(along),"tap then move keeps grip")
	finger(0,at,false)
	await process_frame
	check(hud.door_prompt.text=="松开把手", "touch release label")
	tap(hud.door_prompt)
	check(not door.is_gripped(),"release before second grip")
	tap(hud.door_prompt)
	check(not door.is_gripped(),"second release tap must not grab the handle again")
	await process_frame
	# Same-contact dragging and a fresh stick stroke must never drive the door together.
	var grab_at: Vector2 = hud.door_prompt.get_global_rect().get_center()
	finger(0,grab_at,true)
	var motion := InputEventScreenDrag.new()
	motion.position = root.get_final_transform() * (grab_at+along*56)
	motion.relative = motion.position - root.get_final_transform() * grab_at
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	check(p.pointer_steering and s.walk_stick.contacts.is_empty(),"same finger drags handle directly")
	for tick in 12: p._update_motion(1.0/60)
	check(door.slide>0,"direct touch moves door")
	finger(0,grab_at+along*56,false)
	check(door.is_gripped() and not p.pointer_steering and not p._drag_goal.is_valid(),"lift ends only direct drag")
	finger(0,at,true)
	check(door.is_gripped(),"new touch does not release handle")
	drag(0,at+along*90)
	check(p.movement_stick().is_equal_approx(along),"grip uses floating stick")
	for tick in 90:
		p._update_motion(1.0/60)
		if door.opened: break
	finger(0,at,false)
	check(door.opened and door.is_gripped(),"stick opens door without losing grip")
	check(p.movement_stick()==Vector2.ZERO and not p.pointer_steering,"lift stops motion")
	finger(0,at,true)
	drag(0,at-along*7)
	finger(0,at,false,true)
	check(door.is_gripped() and not p.pointer_steering,"canceled touch keeps grip")
	await process_frame
	tap(hud.door_prompt)
	check(not door.is_gripped() and p.inventory.handle_slot<0,"prompt releases grip")
	var box = s.Fixture.new()
	box.prepare("toolbox",true)
	box.scale = Vector2.ONE * s.FIXTURE_SCALE
	# The corridor junction can spawn a patrol on the drawer's travel path.
	box.position = s.get_node("Floor").local_world("旧工具间",122,359)
	s.add_child(box)
	box.install_door()
	s.openables.append(box.door)
	await physics_frame
	p.marker.rotation = PI
	p.apply_fitted_posture(p.Posture.SUPINE,box.door.interaction_point()+Vector2.DOWN*12)
	check(box.door.grab(p) and p.inventory.handle_slot==p.Inventory.Slot.FEET,"hook drawer")
	p.toggle_reverse_mode()
	finger(0,at,true)
	drag(0,at+Vector2.DOWN*90)
	for tick in 90:
		p._update_motion(1.0/60)
		if box.door.opened: break
	finger(0,at,false)
	check(box.door.opened and box.door.is_gripped(),"reverse stick pulls drawer")
	var click := InputEventMouseButton.new()
	click.position = at
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click,true)
	click.pressed = false
	root.push_input(click,true)
	check(not box.door.is_gripped(),"desktop click still releases")

func tap_blank_map(map) -> void:
	# The map center can contain a selectable landmark.
	for x in range(100,int(map.size.x)-100,56):
		var at := Vector2(x,map.size.y*.5)
		if map._site_at(at,21) or map._near_player_edge(at):continue
		finger(0,at,true)
		finger(0,at,false)
		return
	check(false,"map has blank space to tap")

func check_map(s) -> void:
	var mini_center: Vector2 = s.minimap.get_global_rect().get_center()
	finger(0, mini_center, true)
	s.minimap.follow(s.player.position + Vector2.RIGHT, 0)
	finger(0, mini_center, false)
	await process_frame
	var map = s.overview
	check(paused and map.visible, "minimap opens overview across movement update")
	var initial: Transform2D = map._geometry.transform
	tap(map._zoom_buttons[2])
	tap(map._zoom_buttons[2])
	await process_frame
	var enlarged: Transform2D = map._geometry.transform
	check(map.visible and enlarged.x.x > initial.x.x, "zoom button enlarges map")
	var start: Vector2 = map.size * 0.5
	var finish := start - Vector2(180,115)
	finger(0, start, true)
	drag(0, finish)
	finger(0, finish, false)
	await process_frame
	check(paused and map.visible and not map._geometry.position.is_equal_approx(enlarged.origin), "drag pans and keeps map open")
	tap(map._zoom_buttons[1])
	check(map._geometry.transform.is_equal_approx(initial), "reset restores full plan")
	var wheel := InputEventMouseButton.new()
	wheel.position = root.get_final_transform() * start
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	Input.flush_buffered_events()
	check(map._geometry.scale.x > initial.x.x and paused, "wheel zooms without closing")
	await process_frame
	tap_blank_map(map)
	check(not paused and not map.visible, "tap closes map")
	s.open_map()
	check(map._geometry.transform.is_equal_approx(initial), "reopen restores fit")
	await process_frame
	tap_blank_map(map)
	check(not paused and not map.visible, "tap closes reopened map")
	await process_frame

func check_area_aim() -> void:
	change_scene_to_file(preload("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	var s = current_scene
	var p = s.player
	var button: Button = s.throw_button
	var slot = p.Inventory.Slot.LEFT_HAND
	var height = p.held_height(slot)
	p.inventory.select(slot)
	var capsule = preload("res://items/shock_capsule.tres").duplicate()
	check(p.inventory.receive(capsule,slot,height,height),"hold capsule")
	await physics_frame
	s.camera.reset_smoothing()
	s.camera.force_update_scroll()
	await process_frame
	var origin: Vector2 = p.get_global_transform_with_canvas().origin
	var at: Vector2 = p.get_canvas_transform() * (p.global_position + Vector2.RIGHT * 26)
	finger(0,origin,true)
	drag(0,origin + Vector2.RIGHT * 80)
	check(p.movement_stick() == Vector2.RIGHT,"held capsule still allows stick movement")
	finger(0,origin,false,true)
	await process_frame
	await process_frame
	check(button.is_visible_in_tree() and not s.area_aim.visible,"throw button waits for press")
	tap(button)
	check(button.button_pressed,"arm throw")
	finger(0,origin,true)
	drag(0,at)
	await physics_frame
	await process_frame
	check(s.area_aim.visible and s.area_aim.valid and p.movement_stick().is_zero_approx(),"preview without movement")
	# Compare the displayed center to the touch, avoiding cancellation at large world coordinates.
	var preview: Vector2 = s.area_aim.get_global_transform_with_canvas() * s.area_aim.target
	check(s.area_aim.radius == capsule.RADIUS and preview.distance_to(at) < 0.01,"preview follows finger")
	finger(0,at,false,true)
	check(not button.button_pressed and s._held_capsule()==capsule and not s.area_aim.visible,"system cancel preserves capsule")
	tap(button)
	finger(0,at,true)
	var outside := button.get_global_rect().get_center()
	drag(0,outside)
	finger(0,outside,false)
	check(not button.button_pressed and s._held_capsule()==capsule,"release over inventory cancels")
	tap(button)
	finger(0,at,true)
	paused = true
	paused = false
	finger(0,at,false)
	check(not button.button_pressed and s._held_capsule()==capsule,"pause clears pending throw")
	var magic = s.get_node("Overlay/Location/MagicHUD")
	var burst = p.Talents.BURST
	var spell: Button = magic.buttons[burst]
	var moves = s.get_node("Overlay/Location/TechniqueBar")
	var row: Rect2 = magic.actions.get_global_rect()
	var inventory = s.get_node("Overlay/Location/InventoryBar")
	check(row.end.x <= moves.global_position.x and moves.get_global_rect().end.x <= inventory.global_position.x, "inventory, attacks and spells keep separate hit areas")
	var occupied: Array[Rect2] = []
	for slot_button: Button in magic.buttons.values():
		var bounds := slot_button.get_global_rect()
		var label := slot_button.accessibility_name
		check(slot_button.is_visible_in_tree() and row.grow(1).encloses(bounds) and root.get_visible_rect().encloses(bounds), "visible spell " + label)
		check(bounds.size.x >= 64 and bounds.size.y >= 80 and slot_button.mouse_filter != Control.MOUSE_FILTER_IGNORE, "spell touch area " + label)
		for other in occupied:
			check(not bounds.intersects(other), "separate spell " + label)
		occupied.append(bounds)
		var hover := InputEventMouseMotion.new()
		hover.device = InputEvent.DEVICE_ID_EMULATION
		hover.position = bounds.get_center()
		hover.relative = Vector2.RIGHT
		root.push_input(hover, true)
		check(root.gui_get_hovered_control() == slot_button, "unobstructed spell " + label)
	tap(button)
	tap(spell)
	check(not button.button_pressed and s.aimed_spell==burst and spell.aiming,"spell takes over throw")
	await process_frame
	await process_frame
	var summary: Label = magic.context
	var info = magic.spell_readout(burst)
	var strip = s.get_node("Overlay/Location").action_strip
	check(strip.is_visible_in_tree() and strip.title == burst.resource_name and strip.accessibility_description.contains(burst.required_parts_text()), "targeting shows name with accessible method")
	check(not summary.visible and summary.text == strip.title and summary.accessibility_description.contains(burst.required_parts_text()), "context yields to the action strip")
	check(strip.Face.BodyFont.get_string_size(strip.title,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x <= strip.stop.position.x-67, "targeted spell fits action strip")
	check(info.mouth.required and not info.hands.required and info.parts_box.has_area() and info.cost.text == str(burst.mana_cost), "targeting shows mouth icon and cost")
	var font := summary.get_theme_font("font")
	check(font.get_string_size(summary.text,HORIZONTAL_ALIGNMENT_LEFT,-1,summary.get_theme_font_size("font_size")).x <= summary.size.x, "spell summary fits header")
	tap(spell)
	check(not s.aimed_spell and not spell.aiming,"second tap cancels targeting")
	await process_frame
	await process_frame
	check(not strip.visible and not summary.visible, "cancel clears touch summary")
	tap(spell)
	tap(button)
	check(button.button_pressed and not s.aimed_spell,"throw takes over spell")
	finger(0,at,true)
	finger(0,at,false)
	check(not button.visible and not s._held_capsule(),"release throws once")
	tap(spell)
	finger(0,origin,true)
	drag(0,at)
	await physics_frame
	await process_frame
	check(s.area_aim.visible and s.area_aim.valid and s.area_aim.radius==s.BURST_RADIUS and p.casting==null,"preview precedes chant")
	finger(0,at,false)
	check(p.casting==burst and not s.aimed_spell and not spell.aiming and not s.area_aim.visible,"release starts one chant")
	var point: Vector2 = p.global_position + Vector2.RIGHT * 26
	check(p.casting_location().is_equal_approx(point),"chant targets release point")
	await physics_frame
	await physics_frame
	check(s.area_aim.visible and s.area_aim.chant >= 0.0 and s.area_aim.to_global(s.area_aim.target).is_equal_approx(point),"impact marker persists through chant")
	p.cancel_cast()
	await physics_frame
	await physics_frame
	check(not s.area_aim.visible and not p.casting_location().is_finite(),"interrupt clears marker")
	await check_map(s)

func _check_term_list(menu) -> void:
	check(menu.review.disabled and menu.clear.disabled,"terms: empty draft")
	var rest: Dictionary = menu.options.rest
	check(rest.less.disabled and rest.value.text=="0","terms: no negative tier")
	for i in range(1,6):
		tap(rest.more)
		check(menu.selected.get("rest")==i and rest.value.text==str(i),"terms: raise to %d"%i)
		if i==3: check(not rest.more.disabled and rest.desc.text.contains("45%"),"terms: third tier can still rise")
	check(rest.more.disabled and rest.desc.text.contains("75%"),"terms: fifth step cap")
	for i in 5: tap(rest.less)
	check(not menu.selected.has("rest") and rest.less.disabled,"terms: zero removes clause")
	tap(menu.tabs[4])
	await process_frame
	var drones: Dictionary = menu.options.drones
	tap(drones.more)
	check(drones.value.text=="2" and menu.summary.total==29,"terms: two points above opening danger 27")
	tap(drones.more)
	check(drones.value.text=="3" and drones.more.disabled,"terms: final reinforcement costs three")
	tap(menu.clear)
	for key in ["weak","slow","rest","tough","arms","sensitive","chant","mark","sight","dark","floor","chest"]:
		menu.toggle(key,2)
	tap(menu.tabs[4])
	await process_frame
	check(not menu.options.chase.more.disabled and menu.summary.total==51,"terms: opening danger plus twelve two-point rules")
	check(menu.summary.gains[0].text=="+30.0%" and menu.summary.gains[1].text=="+19.0%","terms: ten full danger steps")
	tap(menu.review)
	for i in 3: await process_frame
	check(menu.options.size()==12 and menu.review.button_pressed,"terms: review across groups")
	var at: Vector2 = menu.options.rest.more.get_global_rect().get_center()
	finger(0,at,true)
	drag(0,at-Vector2(0,112))
	finger(0,at-Vector2(0,112),false)
	await process_frame
	check(menu.list.scroll_vertical>90 and menu.summary.total==51,"terms: swipe over tier without toggling")
	tap(menu.options.arms.less)
	check(menu.selected.arms==1 and menu.summary.total==50,"terms: change tier from review")
	tap(menu.options.arms.less)
	await process_frame
	check(not menu.options.has("arms") and menu.list.scroll_vertical>90,"terms: remove and keep place")
	tap(menu.review)
	check(menu.group==4 and menu.tabs[4].button_pressed,"terms: return to prior group")
	tap(menu.clear)
	check(menu.summary.total==27 and menu.selected.is_empty() and not menu.options.chase.more.disabled,"terms: clear keeps opening alert only")
	menu.toggle("permanent_mark",1)
	tap(menu.tabs[3])
	await process_frame
	check(menu.options.mark.more.disabled,"terms: conflicting mark disabled")
	tap(menu.clear)
	check(not menu.options.mark.more.disabled,"terms: clear restores conflicting choice")

func run() -> void:
	if OS.get_cmdline_user_args().size() == 2:
		var dims := OS.get_cmdline_user_args()
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		root.content_scale_size = Vector2i(int(dims[0]),int(dims[1]))
		await process_frame
		check(root.get_visible_rect().size.is_equal_approx(Vector2(root.content_scale_size)),"viewport")
	const TouchBuild := preload("res://player/talent_build.gd")
	TouchBuild.storage_path = "user://touch_build_%d.cfg" % OS.get_process_id()
	TouchBuild.Progress.storage_path = "user://touch_progress_%d.cfg" % OS.get_process_id()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await process_frame
	tap(current_scene.get_node("Menu/Actions/Start"))
	await process_frame
	const Allocation := preload("res://factory/talent_menu.gd")
	var talents := current_scene.get_child(-1) as Allocation
	check(talents != null and talents.launch_after_save and not talents.save_button.disabled, "touch start opens allocation")
	if errors:
		quit(1)
		return
	check(talents.skill_panel != null and not talents.allocation.visible, "touch start shows skills first")
	tap(talents.skill_panel.next_button)
	await process_frame
	check(talents.save_button.is_visible_in_tree(), "touch advances to allocation")
	tap(talents.save_button)
	check(talents.is_queued_for_deletion(), "touch confirms the allocation")
	await process_frame
	await process_frame
	var terms = current_scene.get_node("TermsMenu")
	tap(terms.levels[4])
	check(terms.alert==40,"touch chooses alert step")
	await _check_term_list(terms)
	tap(terms.levels[0])
	check(terms.summary.total==0,"terms: clear opening alert")
	tap(terms.start)
	if errors:
		quit(1)
		return
	await scene_changed
	await process_frame
	var s = current_scene
	var p = s.player
	var hud = s.get_node("Overlay/Location")
	var tr = hud.get_node("StruggleTrial")
	var sheet = hud.get_node("BodyInspector")
	var at := Vector2(380,335)
	var alt := Vector2(790,415)
	check(s.get_node("InputDevice").using_touch or not OS.has_feature("mobile"),"mobile hints")
	for point in [at,alt]:
		finger(0,point,true)
		check(not p.pointer_steering and p.movement_stick()==Vector2.ZERO,"no movement on tap")
		drag(0,point+Vector2(6,3))
		check(p.movement_stick()==Vector2.ZERO,"dead zone")
		drag(0,point+Vector2(90,0))
		check(p.movement_stick().is_equal_approx(Vector2.RIGHT),"floating origin")
		check(not p._touch_sprint,"full walk without sprint")
		drag(0,point+Vector2(130,0))
		check(p._touch_sprint and p.movement_stick().is_equal_approx(Vector2.RIGHT),"sprint beyond ring")
		drag(0,point+Vector2(108,0))
		check(p._touch_sprint,"sprint threshold jitter")
		drag(0,point+Vector2(88,0))
		check(not p._touch_sprint and p.movement_stick().is_equal_approx(Vector2.RIGHT),"ease back to walk")
		drag(0,point+Vector2(135,0))
		finger(0,point,false,true)
		check(p.movement_stick()==Vector2.ZERO and not p._touch_sprint,"canceled sprint")
	check(s.get_node("InputDevice").using_touch,"touch device")
	check_copy(s,hud)
	var panel = hud.console
	var list_rect: Rect2 = panel.worn_grid.get_global_rect()
	var selected: Rect2 = panel.quick_slots[sheet.selected].get_global_rect()
	check(panel.quick_slots[sheet.selected].is_visible_in_tree() and not sheet.part_index.is_visible_in_tree(), "worn shortcut visible with full part list closed")
	check(list_rect.grow(1).encloses(selected), "current part visible without scrolling")
	check(panel.gear_surface.global_position.y >= sheet.effects.get_global_rect().end.y and sheet.effects.size.y >= 47, "status icons have a row above details")
	var mouse := InputEventMouseButton.new()
	mouse.position = at
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	root.push_input(mouse,true)
	check(p.pointer_steering and s.walk_stick.contacts.is_empty(),"desktop pointer")
	mouse.pressed = false
	root.push_input(mouse,true)
	check(not p.pointer_steering,"desktop release")
	check(hud.get_node("InventoryBar").shortcut.text=="Tab" and hud.get_node("TechniqueBar").kick.text.begins_with("K"), "return to keyboard labels")
	check(not hud.get_node("MagicHUD").readouts[p.BOLT].shortcut.text.is_empty(), "restore spell digits")
	var pad := InputEventJoypadMotion.new()
	pad.axis = JOY_AXIS_RIGHT_X
	pad.axis_value = 0.4
	root.push_input(pad,true)
	check(hud.get_node("InventoryBar").shortcut.text=="LB" and hud.get_node("TechniqueBar").kick.text.begins_with("RT"), "gamepad labels")
	check(s.get_node("InputDevice").interaction_hint("移到身侧", true, true)=="长按 B　移到身侧", "gamepad hold")
	pad.axis_value = 0.0
	root.push_input(pad,true)
	await process_frame
	check_detail(s)
	finger(0,at,true)
	check(Input.is_action_pressed("move_to_pointer"),"touch mapped to left click")
	drag(0,at+Vector2(45,0))
	check(p.movement_stick().x > 0.2 and p.movement_stick().x < 0.8,"analog travel")
	drag(0,at+Vector2(135,0))
	check(hud.get_node("PauseMenu").open_menu(),"pause while moving")
	finger(0,at,false)
	hud.get_node("PauseMenu").resume.pressed.emit()
	check(p.movement_stick()==Vector2.ZERO and not p._touch_sprint and not Input.is_action_pressed("move_to_pointer"),"no stuck direction")
	if p.uses_standing_hop():
		p.jump_preparation=true
		for press in 2:
			finger(0,at,true)
			drag(0,at+Vector2(88,0))
			check(p.movement_stick().x==float(press),"two flicks to jump")
			finger(0,at,false)
		p.jump_preparation=false
	var point := &""
	for slot in p.body._worn:
		if p.escape.can_choose_qte_method(slot,Method.STRUGGLE):
			point = slot
			break
	check(point != &"","struggle fixture")
	sheet._select(point)
	sheet._act(Method.STRUGGLE)
	await process_frame
	at = tr.board.get_global_rect().get_center()
	alt = Vector2(210,320)
	var field_area := Rect2(0,panel.map_header.size.y,panel.dock.size.x,hud.size.y - panel.map_header.size.y)
	check(root.get_visible_rect().encloses(tr.instrument_panel.get_global_rect()),"QTE fits")
	check(tr.instrument_panel.get_global_rect().is_equal_approx(field_area), "struggle fills playfield below status bar")
	check(tr.board.keys==PackedStringArray(["向左","向右"]) and tr.slip_board.keys==tr.board.keys,"touch directions on both boards")
	check(tr.monitor.is_visible_in_tree() and tr.monitor.world_copy.get_index() == 0, "live monitor samples scene before HUD")
	check(tr.readout.global_position.x >= tr.monitor.get_global_rect().end.x and tr.readout.get_global_rect().end.y <= tr.portrait.global_position.y, "gauges beside live feed and above figure")
	check(tr.instrument_panel.dial.encloses(tr.page.get_rect()) and not tr.page.get_rect().intersects(tr.portrait.get_rect()), "interaction stays inside frame and clears figure")
	check(tr.board.get_global_rect().end.y <= tr.voice.global_position.y and tr.voice.get_global_rect().end.y <= tr.footer.global_position.y, "speech clears board and actions")
	check(tr.monitor.get_global_rect().end.y <= tr.portrait.global_position.y and not tr.board.get_global_rect().intersects(tr.voice.get_global_rect()), "monitor and board clear portrait and messages")
	tap(tr.help_button)
	await process_frame
	check(tr.help_sheet.visible and not tr.help_sheet.controls.visible and tr.help_sheet.instructions.text.contains("双指"), "touch struggle instructions")
	tap(tr.help_sheet.back)
	await process_frame
	check(not tr.help_sheet.visible, "dismiss touch help")
	tr.help_sheet.present(true, true)
	check(not tr.help_sheet.controls.visible and tr.help_sheet.instructions.text.contains("圆环") and not tr.help_sheet.instructions.text.contains("双指"), "touch slip instructions")
	tr.help_sheet.present(false, false)
	check(tr.help_sheet.controls.visible, "restore keyboard and gamepad help")
	tr.help_sheet.dismiss()
	var game = tr.round_state
	var right: Vector2 = tr.board.get_global_transform_with_canvas() * (tr.board.key_origin(1) + Vector2(0,16))
	var left: Vector2 = tr.board.get_global_transform_with_canvas() * (tr.board.key_origin(0) + Vector2(0,16))
	finger(0,right,true)
	check(game.held==[false,true],"right key on press")
	drag(0,right-Vector2(65,0))
	check(game.held==[false,true],"key press stays on its side")
	finger(1,left,true)
	check(game.held==[true,true],"two keys together")
	finger(0,right,false)
	check(game.held==[true,false],"right released without left tap")
	finger(0,at,true)
	drag(0,at-Vector2(68,0))
	finger(1,left,false,true)
	check(game.held==[true,false],"same side still held by stick")
	finger(0,at,false)
	check(game.held==[false,false],"last contact released")
	finger(0,at,true)
	check(game.held==[false,false],"emulated mouse ignored")
	drag(0,at+Vector2(72,0))
	check(game.held==[false,true],"right only")
	finger(1,alt,true)
	drag(1,alt-Vector2(68,0))
	check(game.held==[true,true],"two thumbs")
	finger(0,at,false)
	check(game.held==[true,false],"one thumb lifted")
	finger(1,alt,false,true)
	check(game.held==[false,false],"touch canceled")
	finger(0,at,true)
	finger(0,at,false)
	check(game.held==[false,false],"tap release")
	var key := InputEventKey.new()
	key.physical_keycode=KEY_D
	key.pressed=true
	root.push_input(key,true)
	check(game.held==[false,true] and not s.get_node("InputDevice").using_touch,"keyboard")
	key.pressed=false
	root.push_input(key,true)
	tap(tr.help_button)
	check(tr.help_sheet.visible and tr.sticks.contacts.is_empty(),"help tap")
	tr.help_sheet.dismiss()
	finger(0,at,true)
	drag(0,at-Vector2(64,0))
	tr.pause_button.pressed.emit()
	finger(0,at,false)
	hud.get_node("PauseMenu").resume.pressed.emit()
	tr._physics_process(.001)
	check(game.held==[false,false] and tr.sticks.contacts.is_empty(),"no stale press after pausing")
	tap(tr.pause_button)
	check(paused and hud.get_node("PauseMenu").visible,"pause tap")
	await process_frame
	tap(hud.get_node("PauseMenu").resume)
	check(not paused and tr.can_process(),"resume tap")
	tr._close()
	check(tr.monitor.world_copy == null and not tr.shade.visible, "release monitor on leaving struggle")
	for slot in p.body._worn:
		p.body.binding_at(slot).durability = p.body.binding_at(slot).max_durability * 0.4
		if p.escape.can_choose_qte_method(slot,Method.SLIP):
			point = slot
			break
	sheet._select(point)
	sheet._act(Method.SLIP)
	await process_frame
	var slip = tr.slip_board.trial
	check(slip != null,"slip fixture")
	check(tr.instrument_panel.get_global_rect().is_equal_approx(field_area) and tr.monitor.is_visible_in_tree() and tr.monitor.world_copy != null, "slip shares playfield and live monitor")
	at = tr.slip_board.get_global_rect().get_center()
	var lead_key: Vector2 = tr.slip_board.get_global_transform_with_canvas() * (tr.slip_board.key_origin(slip.lead) + Vector2(0,16))
	finger(0,lead_key,true)
	check(slip.held[slip.lead] and not slip.held[1-slip.lead],"slip key")
	finger(0,lead_key,false)
	check(slip.held==[false,false],"slip key release")
	finger(0,at,true)
	drag(0,at+Vector2(-64 if slip.lead==0 else 64,0))
	check(slip.held[slip.lead] and not slip.held[1-slip.lead],"slip lead")
	tr._advance_round(0.08)
	finger(0,at,false)
	check(slip.held==[false,false],"slip release")
	tr._close()
	p.balance.sequence = PackedInt32Array([KEY_D,KEY_D,KEY_W,KEY_A,KEY_S])
	p.balance.cursor = 0
	p.balance.start_input_window()
	finger(0,alt,true)
	drag(0,alt+Vector2(48,0))
	drag(0,alt+Vector2(72,0))
	check(p.balance.cursor==1,"held direction counted once")
	drag(0,alt+Vector2(60,58))
	drag(0,alt+Vector2(58,60))
	check(p.balance.checking() and p.balance.cursor==1,"diagonal drift does not submit another direction")
	drag(0,alt)
	for dir in [Vector2.RIGHT,Vector2.UP,Vector2.LEFT,Vector2.DOWN]:
		drag(0,alt+dir*64)
	finger(0,alt,false)
	check(not p.balance.checking() and p.balance.extra_letters>0,"four directions and repeat")
	var item = p.body.binding_at(point)
	var lock = State.PickTrial.begin(p,item,1.0,func(_result):pass,point)
	lock.ready_in = 0.0
	finger(0,alt,true)
	finger(0,alt,false,true)
	check(lock.misses==0 and lock.hits==0,"cancel doesn't strike")
	lock.phase = lock.zones[0].x + 0.01
	finger(0,alt,true)
	finger(0,alt,false)
	check(lock.hits==1 and lock.misses==0,"tap once")
	lock.phase = lock.zones[1].x + 0.01
	finger(0,at,true)
	drag(0,at+Vector2(0,64))
	drag(0,at+Vector2(0,72))
	finger(0,at,false)
	check(lock.hits==2 and lock.misses==0,"one flick")
	lock.end(lock.Result.CANCEL)
	await process_frame
	await check_grip(s,hud)
	await check_area_aim()
	hud = current_scene.get_node("Overlay/Location")
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	for path in [TouchBuild.storage_path, TouchBuild.Progress.storage_path, preload("res://factory/terms_presets.gd").path()]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("RESULT ", checks, " checks ", errors, " errors")
	quit(int(errors>0))
