extends SceneTree
const Progress := preload("res://player/escape_progress.gd")
const Slots := preload("res://factory/save_slots.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Miracle: "+label)

func reload_stage() -> void:
	var data = bytes_to_var(var_to_bytes(current_scene.RunState.capture(current_scene)))
	check(Slots._can_restore(data),"valid save")
	var bad = data.duplicate(true)
	bad.actor.values.miracle_time = INF
	check(not Slots._can_restore(bad),"reject invalid timer")
	bad = data.duplicate(true)
	for unit in bad.shift.units:
		if unit.has("iron"):
			unit.iron.turn = 4
			check(not Slots._can_restore(bad),"reject invalid attack")
			break
	if Slots.load_run(self,data):
		await scene_changed
		await physics_frame
	else: check(false,"load run")

func check_iron_custody() -> void:
	var p = current_scene.player
	var e = current_scene.get_node("PatrolEncounter")
	var b = e.iron_unit
	p.apply_fitted_posture(p.Posture.STANDING,Vector2(1487,302))
	b.global_position = p.global_position+Vector2.RIGHT*16
	b.take_hit(25,false)
	b.upgrade = 4
	b.grab()
	b.capture = 90
	b.left = 0
	await physics_frame
	check(b.capture==100 and p.capture_arm==b and not p.exhausted,"full grip starts grace period")
	for i in 175: await physics_frame
	check(not e._carrier and p.capture_arm==b,"no early custody")
	for i in 10: await physics_frame
	check(e._carrier==b and e.is_towing() and not p.capture_arm and not p.exhausted,"full grip starts iron escort at full stamina")
	if not e._carrier: return
	var before = e.alert.value
	await reload_stage()
	p = current_scene.player
	e = current_scene.get_node("PatrolEncounter")
	b = e.iron_unit
	check(e._carrier==b and e.is_towing() and p.being_escorted,"resume iron escort")
	var fitted := false
	for i in 2100:
		await physics_frame
		if not e._carrier: break
		if e._stage==e.Transfer.FITTING: fitted = true
	check(fitted and e.alert.value==before+10,"reach cell and apply custody once")
	check(not p.being_escorted and not e._carrier and not e._dispatch and e._summon_left==0,"finish without backup")
	check(e.destination_door.has_lock and e.destination_door.is_closed(),"secure cell after iron escort")
	check(b.health==275 and b.upgrade==0 and b.mode!=b.Mode.ESCORT,"keep damage and clear upgrades")

func run() -> void:
	Progress.storage_path = "user://iron-"+str(Time.get_ticks_usec())+".cfg"
	var s = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	var p = s.get_node("Player")
	p.build.skills = {}
	seed(812)
	root.add_child(s)
	current_scene = s
	await physics_frame
	await physics_frame
	for slot in p.body._worn.keys(): p.body._remove_binding(slot)
	p.apply_fitted_posture(p.Posture.STANDING,p.position)
	var e = s.get_node("PatrolEncounter")
	e.destroyed = 4
	e._check_iron()
	check(not e.iron_unit,"four kills")
	e.destroyed = 5
	e._check_iron()
	var b = e.iron_unit
	check(b and b.health==300,"five kills")
	b.global_position = p.global_position+Vector2.RIGHT*16
	b.grab()
	check(p.capture_arm==b,"grab")
	b.grip_damage(24.0)
	check(not p.capture_arm and b.fault>0,"break")
	b.down_left = 0
	b.global_position = s.cell_gate.global_position
	b.breach(s.cell_gate)
	b._update_behavior(4.1)
	check(s.cell_gate.breached and s.cell_gate.opened,"breach")
	b.global_position = p.global_position+Vector2.RIGHT*16
	b.grab()
	await reload_stage()
	s = current_scene
	p = s.player
	e = s.get_node("PatrolEncounter")
	b = e.iron_unit
	check(b and p.capture_arm==b and s.cell_gate.breached,"restore grab and breach")
	var profile = p.build.progress
	var before = profile.archive.coins
	var hero = s.miracle.hud.hero_voice
	b.take_hit(999,false)
	check(hero.playing and hero.stream.resource_path.ends_with("/miracle/awaken.wav"),"first unlock voice")
	check(not p.capture_arm and p.body.miracle_rank==1 and p.miracle_time==15 and not p.build.skill(&"miracle"),"instant first transformation without equipping")
	check(profile.skill_level(&"miracle")==1 and profile.archive.coins==before+15,"direct unlock")
	check(profile.defeat_iron()==0 and profile.archive.coins==before+15,"no duplicate")
	await reload_stage()
	s = current_scene
	p = s.player
	check(p.body.miracle_rank==1 and p.miracle_time>14,"restore first transformation")
	p.body.equip_binding(&"mouth")
	p.body.equip_binding(&"wrist")
	var voice = s.miracle.hud.hero_voice
	var cues := []
	voice.event_spoken.connect(func(cue,_index,_length): cues.append(cue))
	var gear = p.body.binding_at(&"wrist")
	var original = gear.durability
	p.miracle_time = .001
	s.miracle._physics_process(.01)
	check(cues.count(&"gag_on")==1 and p.body.effective_gag()!=null,"one mouth reaction on expiry")
	check(p.body.binding_at(&"wrist")==gear and gear.durability==original,"same bindings intact")
	check(not p.starlight,"no charge from restoration")
	p.body._remove_binding(&"mouth")
	voice.stop()
	s.miracle.transform_now(true)
	s.miracle.finish()
	check(voice.playing and voice.active_priority == voice.Priority.CONDITION,"ordinary binding voice")
	p.body._remove_binding(&"wrist")
	voice.stop()
	s.miracle.transform_now(true)
	voice.stop()
	s.miracle.finish()
	check(not voice.playing,"no binding voice without gear")
	s.miracle.transform_now(true)
	s.miracle.finish(false,true)
	check(voice.playing and voice.stream.resource_path.ends_with("/miracle/fade.wav"),"ordinary fade without gear")
	p.build.skills = {&"miracle":3}
	p.body.equip_binding(&"wrist")
	check(p.starlight==5,"equip charge")
	p.body._remove_binding(&"wrist",&"escaped")
	check(p.starlight==13,"escape charge")
	s.miracle.gain(100)
	s.miracle.activate()
	check(p.body.miracle_rank==3,"manual activation")
	p.body.equip_binding(&"wrist")
	check(not p.body.is_worn(&"wrist"),"immunity")
	s.miracle.activate()
	check(p.finale_time>0,"finisher")
	check(s.miracle.hud.hero_voice.stream.resource_path.ends_with("/miracle/finale.wav"),"finisher voice")
	for i in 240: await physics_frame
	check(not p.body.miracle_rank and not p.finale_time and Engine.time_scale==1,"end")
	s.reset_after_custody()
	check(not s.cell_gate.breached,"repair")
	for rank in [2,3,4]:
		p.build.progress.run_id = "test"+str(rank)
		check(p.build.progress.defeat_iron()==rank and p.build.progress.skill_level(&"miracle")==mini(rank,3),"rank "+str(rank))
	unload_current_scene()
	await process_frame
	for trigger in ["alert","card"]:
		s = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
		# Reuse the corridor layout where the failed handoff was reproduced.
		if trigger=="card": seed(812)
		root.add_child(s)
		current_scene = s
		await physics_frame
		await physics_frame
		p = s.player
		e = s.get_node("PatrolEncounter")
		if trigger=="alert":
			e.alert.value=99
			e._check_iron()
			check(not e.iron_unit,"below alert threshold")
			e.alert.value=100
		else:
			for slot in p.body._worn.keys(): p.body._remove_binding(slot)
			for card in s.mission.vault.loot:
				if card.key_for==s.exit_gate.access_code:
					s.mission.vault.loot.erase(card)
					check(p.inventory.receive(card,p.inventory.Slot.LEFT_HAND,1),"receive base card")
					break
		e._check_iron()
		check(e.iron_unit!=null,"trigger "+trigger)
		var first = e.iron_unit
		e._check_iron()
		check(e.iron_unit==first,"once per run")
		if trigger=="card":
			await check_iron_custody()
		else:
			first.begin_chase(false)
			e.damage_player(p.stamina)
			await physics_frame
			check(p.exhausted and e._dispatch and not e._dispatch.iron and not e._carrier,"exhaustion still calls a box")
		unload_current_scene()
		await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.storage_path))
	print("MIRACLE %d checks %d errors" % [checks,failures])
	quit(int(failures>0))
