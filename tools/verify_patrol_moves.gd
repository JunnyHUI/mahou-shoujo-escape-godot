extends "res://tools/verify_uncommon.gd"

const Move := preload("res://factory/patrol_move.gd")

func run():
	var prefix := "user://enemy_move_%d_" % OS.get_process_id()
	Progress.storage_path = prefix+"progress.cfg"
	Build.storage_path = prefix+"talents.cfg"
	seed(131)
	var s = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	var build = s.get_node("Player").build
	build.skills.clear()
	build.points.z=3
	build.loadout.clear()
	build.equip(build.BLINK,true)
	root.add_child(s)
	current_scene=s
	await physics_frame
	var p = s.player
	for slot in p.body._worn.keys(): p.body._remove_binding(slot)
	var e = s.get_node("PatrolEncounter")
	for enemy in e.enemies: enemy.set_physics_process(false)
	var drone = e._spawn(e.Patrol.Kind.DRONE)
	var box = e._spawn(e.Patrol.Kind.BOX)
	var home: Vector2 = p.global_position-Vector2(18,0)
	p.global_position = home
	for u in [box,drone]:
		u.set_physics_process(false)
		u.global_position=home+Vector2.RIGHT*64
		u.rotation=PI
		u.begin_chase(false)
		u.sight_cooldown=20
		u.reported_sighting=true
		check(not u.special.begin(u,Vector2.LEFT*64),"no skill at zero")
	e.alert.value=20
	check(not drone.special.begin(drone,Vector2.LEFT*64),"no immediate dive on sight")
	for tier in [20,40,70]:
		e.alert.value=tier
		var scale: float = {20:1.0,40:.85,70:.75}[tier]
		e.special_wait=0
		drone.special.cooldown=0
		check(drone.special.begin(drone,Vector2.LEFT*64),"dive starts")
		check(is_equal_approx(drone.special.cooldown,12*scale) and is_equal_approx(drone.special.left,.65 if tier==70 else .8),"dive timings")
		check(e.special_wait==2 and not box.special.begin(box,Vector2.LEFT*64),"shared delay")
		drone.push_back(Vector2.RIGHT*12)
		check(drone.special.phase==Move.Phase.IDLE,"push cancels dive")
		drone.recoil=Vector2.ZERO
		e.special_wait=0
		box.special.cooldown=0
		check(box.special.begin(box,Vector2.LEFT*64),"hook starts")
		check(is_equal_approx(box.special.cooldown,18*scale) and is_equal_approx(box.special.left,.85 if tier==70 else 1.0),"hook timings")
		box.special.cancel(box)
	e.alert.value=20
	box.global_position=home+Vector2(0,60)
	await physics_frame
	drone.special.cooldown=0
	e.special_wait=0
	drone._physics_process(.01)
	check(drone.special.phase==Move.Phase.AIM,"chase selects dive")
	drone._physics_process(.8)
	for i in 14: drone._physics_process(1.0/60)
	check(is_equal_approx(p.stamina,p.stamina_limit-12) and is_equal_approx(p.balance.added,.2*p.fall_limit()),"dive damage once")
	drone.global_position=home+Vector2.RIGHT*64
	drone.special.cooldown=0
	drone.attack_wait=0
	e.special_wait=0
	drone._physics_process(.01)
	p.global_position=home+Vector2.UP*26
	await physics_frame
	drone._physics_process(.8)
	for i in 24: drone._physics_process(1.0/60)
	check(drone.global_position.distance_to(home)<11 and drone.mode==drone.Mode.CHASE,"missed dive brakes near last sighting")
	drone.global_position=home+Vector2.RIGHT*64
	drone.rotation=PI
	drone.special.cooldown=0
	drone.attack_wait=0
	e.special_wait=0
	p.global_position=home+Vector2.LEFT*32
	await physics_frame
	drone._physics_process(.01)
	p.global_position+=Vector2.UP*26
	await physics_frame
	drone._physics_process(.8)
	for i in 24: drone._physics_process(1.0/60)
	check(drone.down_duration==0.75 and drone.down_left>0.65,"sidestep wall stun")
	drone.global_position=home+Vector2(0,70)
	p.global_position=home
	box.global_position=home+Vector2.RIGHT*64
	for i in 4:
		e.special_wait=0
		box.special.cooldown=0
		box.attack_wait=0
		box.down_left=0
		box.rotation=PI
		p.global_position=home
		box._physics_process(.01)
		box._physics_process(1.0)
		check(box.special.phase==Move.Phase.HOOK,"box launches")
		if i==0:
			var wave:=Bolt.new()
			s.add_child(wave)
			wave.direction=Vector2.RIGHT
			wave.launch_wave(p,s.get_node("Sight"),false)
			wave._physics_process(.13)
			box._physics_process(.22)
			check(wave.interceptions==1 and not p.tow_source,"hook parried")
			wave.free()
			continue
		box._physics_process(.3)
		check(p.tow_source==box and not p.locked and p.techniques.ready_for(p.techniques.Move.PUNCH),"pull allows attack")
		if i==1:
			var at=p.global_position
			p.set_touch_axis(Vector2.RIGHT,false)
			p._update_motion(.1)
			p.set_touch_axis(Vector2.ZERO,false)
			check(p.global_position==at,"manual walking blocked during pull")
			box.dazzle()
			check(not p.tow_source,"stun breaks pull")
		elif i==2:
			p.mana=100
			p.pleasure.value=0
			p.cast_spell(build.BLINK,&"",null,&"",home+Vector2.UP*10)
			check(p.mana==80 and not p.tow_source and p.global_position.is_equal_approx(home+Vector2.UP*10),"blink escapes pull")
		else:
			box._physics_process(.2)
			check(is_equal_approx(p.global_position.x-home.x,11.625),"pull speed")
			var data=State.capture(s)
			check(Slots._can_restore(data),"save during pull")
			var legacy=data.duplicate(true)
			legacy.shift.timers.erase("special_wait")
			for row in legacy.shift.units: row.erase("special")
			check(Slots._can_restore(legacy),"legacy patrol save")
			var bad=data.duplicate(true)
			bad.shift.units.back().special.travel=999.0
			check(not Slots._can_restore(bad),"reject invalid pull")
			if Slots.load_run(self,bytes_to_var(var_to_bytes(data))):
				await scene_changed
				await physics_frame
				p=current_scene.player
				check(is_instance_valid(p.tow_source),"restore tether")
				if is_instance_valid(p.tow_source):
					var before=p.stamina
					p.tow_source._physics_process(.61)
					check(not p.tow_source and p.stamina<before,"release and attack")
			else: check(false,"restore failed")
	await unload_fixture()
	print("PATROL MOVES ",checks," checks ",errors," errors")
	quit(int(errors>0))
