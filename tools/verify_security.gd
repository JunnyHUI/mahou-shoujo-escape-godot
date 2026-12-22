extends "res://tools/verify_touch.gd"

const Security := preload("res://factory/security.gd")
const Patrol := Security.Patrol
const Terminal := preload("res://factory/security_terminal.gd")
const Furnishing := preload("res://pixel_top/furnishing.gd")
var stage
var e
var s: Security

func bind_stage():
	stage = current_scene
	e = stage.get_node("PatrolEncounter")
	s = e.security

func _terminal(id: int, cancel := false):
	var desk = stage.scenery.filter(func(prop):return prop is Furnishing and prop.kind=="monitor-console").front()
	var p = stage.player
	var at: Vector2 = desk.to_global(Vector2(0,desk.extent.y*0.5+11))
	p.global_position = at
	p.force_update_transform()
	stage.camera.reset_smoothing()
	stage.camera.force_update_scroll()
	await physics_frame
	check(stage.interaction_slot(desk) == 0,"security: reachable terminal")
	check(stage.interaction_target(desk.global_position) == desk,"security: pointer at console")
	check(stage.interaction_target() == desk,"security: action key targets desk")
	if not stage.try_interact(desk,&"interact"):
		check(false,"security: interaction opens menu")
		return
	await process_frame
	var panel = stage.ui.get_node("SecurityTerminal")
	check(paused and panel is Terminal,"security: modal pause")
	if cancel:
		panel._close()
		check(not paused and s.command < 0,"security: cancel preserves use")
	else:
		var button: Button = panel.find_child("Command%d" % id,true,false)
		check(button != null and not button.disabled,"security: enabled choice")
		button.pressed.emit()
		check(not paused and s.command == id and stage.interaction_slot(desk)<0,"security: one use")
	await process_frame

func _counts():
	for row in [[0,4,3,9],[19,4,3,9],[20,4,4,10],[39,4,4,10],[40,5,4,12],[69,5,4,12],[70,5,5,13],[89,5,5,13],[90,6,5,14],[99,6,5,14],[100,6,6,16]]:
		e.change_alert(row[0]-e.alert.value)
		var drones := 0
		for unit in e.units:
			if unit.kind == Patrol.Kind.DRONE: drones += 1
		check(drones==row[1] and s.live_count()==row[1]+row[2] and s.limit()==row[3],"security: count at %s" % row[0])
	for kind in 2:
		var unit = e.units[kind]
		for i in 6:
			e.alert.value = [0,20,40,70,90,100][i]
			s.disabled(unit)
			check(unit.repair_left == [[300,240,180,120,90,60],[360,300,240,180,150,120]][kind][i],"security: downtime")
		unit.repair_left = 0

func _shutdown():
	var unit = e.units[0]
	var history = stage.get_node("Overlay/Location").event_log
	unit.stock = 0
	unit.reload_left = 8
	unit.global_position = stage.player.global_position+Vector2(26,0)
	unit.take_hit(999,false)
	var notice = history.entries.back()
	check(notice.compact() and notice.icon.get_width() == notice.icon.get_height() and "停机" in notice.words and "警戒" in notice.words, "shutdown reports exact alert and one sprite frame")
	var count: int = stage.get_node("GroundItems").get_child_count()
	check(unit.health==0 and unit.bonus_claimed and unit.repair_left==60,"security: down and bonus")
	s.advance(59.9)
	check(unit.health==0 and unit.boot_left==0,"security: no early wake")
	s.advance(0.11)
	check("重启" in history.entries.back().words and history.entries.back().icon == notice.icon, "nearby restart warning")
	check(unit.health==0 and unit.boot_left==3 and unit.repair_count==0,"security: warning does not count as restart")
	s.advance(2.99)
	check(unit.health==0,"security: delay")
	s.advance(0.02)
	check(unit.health==42 and unit.stock==7 and unit.mode==Patrol.Mode.RETURN and unit.collision_layer>0,"security: restored")
	unit.take_hit(999,false)
	check(stage.get_node("GroundItems").get_child_count()==count,"security: no second bonus")
	check(unit.repair_left==240 and unit.repair_count==1,"security: second repair adds three minutes")
	unit.cargo.append(stage.Loot.master_key())
	s.advance(239.9)
	check(unit.health==0 and unit.boot_left==0,"security: second repair waits full time")
	s.advance(0.11)
	s.advance(3)
	unit.take_hit(999,false)
	check(unit.repair_left==420 and unit.repair_count==2,"security: third repair adds six minutes")
	check(e.units[1].repair_count==0,"security: counts are per unit")
	check(stage.get_node("GroundItems").get_child_count()==count+1 and unit.cargo.is_empty(),"security: actual cargo survives bonus gate")

func _reinforce():
	# Leave one minute on the third repair before starting the temporary alarm wave.
	s.advance(360)
	for i in 6: e.trigger_alarm(stage.player.global_position)
	check(s.live_count()==16 and e.units.size()==17,"security: alarm cap")
	var extra = e.units.back()
	check(extra.reinforcement and extra.mode==Patrol.Mode.INVESTIGATE,"security: alarm investigation")
	for unit in e.units: unit.disengage()
	var first = e.units[0]
	first.global_position = stage.player.global_position+Vector2.RIGHT*150
	s.advance(60)
	check(first.health==0 and first.repair_left==0 and first.repair_count==2,"security: repair waits for capacity without counting a restart")
	stage.player.invisible_left = 0.0
	extra.begin_chase()
	check(extra.mode==Patrol.Mode.CHASE,"security: chase started")
	s.advance(59.9)
	check(s.live_count()==16,"security: no early retirement")
	s.advance(0.2)
	check(s.live_count()==12 and extra.retire_left==120,"security: chase retains drone")
	s.advance(0.1)
	check(first.health>0 and first.repair_count==3,"security: slot released, one restart")
	extra.disengage()
	stage.player.invisible_left = 90
	s.advance(120)
	await process_frame
	check(s.live_count()==12,"security: alarm expires")
	for unit in e.units:
		if unit.kind==Patrol.Kind.BOX:
			unit.take_hit(999,false)
			check(unit.repair_left==120,"security: independent first box repair")
	e.call_box()
	e._advance_dispatch(4.9)
	check(e._dispatch==null,"security: summon delay")
	e._advance_dispatch(0.11)
	check(e._dispatch and e._dispatch.reinforcement,"security: summon at five seconds")
	e._dispatch = null
	var route = first.circuit
	stage.reset_after_custody()
	check(s.live_count()==12 and not first.bonus_claimed and first.circuit!=route,"security: repair, rotate, rearm")
	check(e.units.all(func(unit): return unit.repair_count==0),"security: custody resets all repair counters")
	await process_frame

func run() -> void:
	seed(31416)
	preload("res://factory/alert_rules.gd").initial = 0
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	bind_stage()
	stage.player.invisible_left = 90.0
	for slot in stage.player.body._worn.keys(): stage.player.body._remove_binding(slot)
	_counts()
	_shutdown()
	await _reinforce()
	await _terminal(0,true)
	var box = e.units.filter(func(unit): return unit.kind==Patrol.Kind.BOX).front()
	box.global_position = stage.player.global_position + Vector2.RIGHT*150
	box.take_hit(999,false)
	s.advance(120)
	box.take_hit(999,false)
	check(box.repair_left==300,"security: second box repair")
	s.advance(300)
	box.take_hit(999,false)
	check(box.repair_left==480,"security: third box repair")
	await _terminal(Security.Command.MAINTENANCE)
	var drone = e.units[0]
	drone.take_hit(999,false)
	s.advance(175)
	check(drone.repair_left==60 and not s.execute(1),"security: paused repair and single use")
	var snap := State.capture(stage)
	check(State.Slots._can_restore(snap),"security: valid save")
	var broken := snap.duplicate(true)
	broken.shift.security.command = 4
	check(not State.Slots._can_restore(broken),"security: reject invalid terminal")
	broken.shift.security.command = 0
	broken.shift.units[0].repair_left = -1.0
	check(not State.Slots._can_restore(broken),"security: reject invalid repair timer")
	broken = snap.duplicate(true)
	broken.shift.units[0].repair_count = -1
	check(not State.Slots._can_restore(broken),"security: reject invalid repair count")
	broken.shift.units[0].repair_count = 1
	broken.shift.units[0].repair_left = 481.0
	check(not State.Slots._can_restore(broken),"security: reject excess repair time")
	var legacy := snap.duplicate(true)
	for row in legacy.shift.units:
		row.erase("repair_count")
		row.repair_left = minf(row.repair_left,120.0)
	check(State.Slots._can_restore(legacy),"security: accept pre-counter save")
	legacy.shift.erase("security")
	for row in legacy.shift.units:
		for field in ["repair_left","boot_left","bonus_claimed","reinforcement","retire_left"]: row.erase(field)
	check(State.Slots._can_restore(legacy),"security: accept old save")
	if State.Slots.load_run(self,bytes_to_var(var_to_bytes(snap))):
		await scene_changed
		await physics_frame
		bind_stage()
		drone = e.units[0]
		check(s.command==0 and absf(s.remaining-5)<0.2 and drone.repair_left==60 and drone.bonus_claimed,"security: restore timers and loot")
		box = e.units.filter(func(unit): return unit.kind==Patrol.Kind.BOX).front()
		check(box.repair_count==2 and box.repair_left>470,"security: reload extended timer")
		s.advance(s.remaining+1)
		check(is_equal_approx(drone.repair_left,59.0),"security: resume after maintenance")
		s.advance(box.repair_left)
		s.advance(3)
		box.take_hit(999,false)
		check(box.repair_left==660,"security: fourth repair after load")
	else: check(false,"security: reload")
	stage.reset_after_custody()
	await _terminal(Security.Command.INSPECTION)
	var before: float = e._inspection_left
	e._advance_inspection(10)
	check(e._inspection_left==before,"security: paused inspection")
	stage.reset_after_custody()
	await _terminal(Security.Command.RECORDS)
	check(e.alert.value==85,"security: -15")
	stage.reset_after_custody()
	check(s.execute(2) and e.alert.value==70,"security: high floor")
	stage.reset_after_custody()
	check(not s.execute(2) and s.command<0,"security: no wasted charge")
	await _terminal(Security.Command.TRACKING)
	await physics_frame
	await physics_frame
	stage.open_map()
	check(stage.minimap._tracking_units and stage.overview._tracking_units,"security: map feed")
	stage.overview.dismissed.emit()
	s.advance(60)
	await physics_frame
	await physics_frame
	check(not stage.minimap._tracking_units,"security: tracking expires")
	var carrier = e.units[1]
	e._start_escort(carrier)
	e._stage = e.Transfer.RETURN_PLAYER
	carrier.global_position = e._return_point.move_toward(e.destination_door.global_position,17.0)
	stage.player.global_position = e._return_point
	e._trail = PackedVector2Array([stage.player.global_position,carrier.global_position])
	e._route.assign([{"at":carrier.global_position}])
	e._advance_escort(0.0)
	check(s.command==-1 and e.alert.value==80 and e._stage==e.Transfer.FITTING and carrier.mode==Patrol.Mode.ESCORT,"security: arrival resets terminal without interrupting transfer")
	if State.Slots.load_run(self,legacy):
		await scene_changed
		await physics_frame
		bind_stage()
		check(e.units[0].repair_left>0 and e.units[0].bonus_claimed and s.command==-1,"security: legacy downtime initialized")
	else: check(false,"security: load legacy")
	unload_current_scene()
	await create_timer(0.5).timeout
	print("SECURITY ",checks," checks ",errors," errors")
	quit(int(errors>0))
