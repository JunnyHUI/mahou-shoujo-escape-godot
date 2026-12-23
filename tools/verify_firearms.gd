extends SceneTree

const Build := preload("res://player/talent_build.gd")
const Gun := Build.Skills.Firearm
const Slots := preload("res://factory/save_slots.gd")
const Projectile := preload("res://factory/magic_bolt.gd")
const Patrol := preload("res://factory/patrol.gd")
const Loot := preload("res://factory_loot.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("Magic firearms: " + label)

func allocation() -> void:
	var b := Build.new()
	b.progress.credit = 4 * Build.Progress.PER_LEVEL
	b.points = Vector3i(0,0,7)
	b.progress.tapes[&"firearms"] = 6
	b.equip(Build.INVISIBLE,true)
	b.equip(Build.MUSCLE,true)
	b.equip(Build.CALM,true)
	check(b.used_slots()==5 and b.set_skill(&"firearms",true),"equip in three slots")
	check(b.used_slots()==3 and not b.loadout.has(Build.CALM) and b.spell_capacity()==3,"trim tail")
	b.equip(Build.BURST,true)
	check(not b.loadout.has(Build.BURST),"fourth slot blocked")
	for rank in [1,2,3]:
		b.choose_rank(&"firearms",rank)
		for total in 14:
			b.points.z = mini(10,total)
			b.extra_spell_slots = maxi(0,total-10)
			var amount := total - 3
			var expected := maxi(1,[0,amount,amount*2,floori(amount*.5)][rank])
			check(b.magazine_capacity()==expected and b.spell_capacity()==mini(3,total),"capacity %d tier %d" % [total,rank])
	check(b.adjust_spell_slots(-1) and b.spell_capacity()==3,"refund converted slot")
	check(b.set_skill(&"firearms",false) and b.spell_capacity()==12 and b.magazine_capacity()==0,"remove cap")
	var tape = Loot.recording(&"firearms",3)
	check(tape.inspect_model != null and tape.rarity == tape.Rarity.RARE,"rare recording")

func press(down: bool) -> void:
	var key := InputEventAction.new()
	key.action = &"punch"
	key.pressed = down
	root.push_input(key)

func last_shot(stage):
	for i in range(stage.get_child_count()-1,-1,-1):
		var node = stage.get_child(i)
		if node is Projectile and not node.is_queued_for_deletion(): return node
	return null

func tap(moves) -> void:
	moves.punch_held = true
	moves.punch_held = false
	moves.advance(.01,true)

func ballistics(stage, p, rank: int) -> void:
	var unit := Patrol.new()
	unit.max_health = 100
	unit.position = Vector2(-2500,-2500)
	stage.get_node("PatrolEncounter").units.front().get_parent().add_child(unit)
	unit.set_physics_process(false)
	var wall := StaticBody2D.new()
	var box := CollisionShape2D.new()
	box.shape = RectangleShape2D.new()
	box.shape.size = Vector2(4,32)
	wall.add_child(box)
	wall.position = unit.position + Vector2(-24,64)
	stage.add_child(wall)
	await physics_frame
	var m = p.techniques
	var guide = stage.get_node_or_null("SniperSight")
	check((guide != null) == (rank == Gun.SNIPER),"sight exclusive to sniper")
	var start := unit.position - Vector2(48,0)
	for lane in [0,64,128]:
		m.advance(2,true)
		m.rounds = 1
		p.marker.global_position = start + Vector2(0,lane)
		p.marker.global_rotation = PI*.5
		if guide:
			unit.visible = true
			var hp := unit.health
			guide._physics_process(0)
			check(guide.visible and guide.ready_to_fire and guide.marked == (lane == 0),"sight identifies first target")
			check(unit.health == hp and m.rounds == 1,"preview has no side effects")
		tap(m)
		var bullet = last_shot(stage)
		bullet._physics_process(1)
		if guide:
			check((guide.global_position + guide.tip).is_equal_approx(bullet.global_position),"sight endpoint matches bullet")
			guide._physics_process(0)
			check(not guide.ready_to_fire,"dim when empty")
		if lane == 0:
			check(unit.health == 100-Gun.DAMAGE[rank] and bullet._hit_patrol,"hits patrol")
		elif lane == 64:
			check(not bullet._hit_patrol and bullet._impact_left>0 and is_equal_approx(bullet.global_position.x,start.x+22),"wall blocks")
		else:
			check(bullet.is_queued_for_deletion() and is_equal_approx(bullet.global_position.x,start.x+Gun.RANGE[rank]),"expires at range")

func test_rank(rank: int) -> void:
	var stage = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	var p = stage.get_node("Player")
	p.build.skills = {&"firearms":rank,&"wave":3}
	p.build.extra_slots = 1
	p.build.points = Vector3i(0,0,8)
	p.build.loadout.clear()
	p.build.equip(Build.INVISIBLE,true)
	seed(812)
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	await physics_frame
	for slot in p.body._worn.keys(): p.body._remove_binding(slot)
	p.apply_fitted_posture(p.Posture.STANDING,p.position)
	var m = p.techniques
	var bar = stage.get_node("Overlay/Location/TechniqueBar")
	var effects = stage.get_node("Overlay/Location/BodyInspector").effects
	effects._refresh()
	var icon = effects.first_skill+effects.skill_ids.find(&"firearms")
	check(effects.buttons[icon].visible and not effects.buttons[effects.Id.GAG].visible,"skill bit independent of gag")
	check(Gun.DAMAGE[rank] == [0,12,6,45][rank],"weapon balance")
	check(m.rounds==[0,5,10,2][rank] and not m.wave_rank and p.build.used_slots()<=3,"initial ammunition and skill priority")
	check(bar.punch.accessibility_name==Gun.NAMES[rank] and bar.punch_face.weapon_icon!=null,"button")
	p.apply_fitted_posture(p.Posture.SITTING,p.position)
	check(not m.ready_for(m.Move.PUNCH) and m.ready_for(m.Move.KICK),"posture")
	p.apply_fitted_posture(p.Posture.STANDING,p.position)
	p.body.equip_binding(&"wrist")
	check(not m.allowed(m.Move.PUNCH),"bound hands block shot")
	if rank == Gun.SNIPER:
		var guide = stage.get_node("SniperSight")
		guide._physics_process(0)
		check(not guide.visible,"bound hands hide sight")
	p.body._remove_binding(&"wrist")
	check(m.ready_for(m.Move.PUNCH),"free hands")
	var count: int = m.rounds
	p.mana = 0.0
	var stamina: float = p.stamina
	press(true)
	m.advance(.01,true)
	var shot = last_shot(stage)
	check(m.rounds==count-1 and shot!=null and is_equal_approx(p.stamina,stamina) and p.mana==0,"fire with no mana")
	if shot:
		check(shot.gun_rank==rank and shot.damage==Gun.DAMAGE[rank] and not shot.wave and not shot.target,"projectile")
		check(is_equal_approx(shot._remaining+12.0,Gun.RANGE[rank]),"range from muzzle")
		var heading: Vector2 = shot.direction
		if rank == Gun.SNIPER:
			check(stage.camera.offset.dot(heading) < -5.0,"sniper kicks opposite the shot")
			stage._shot_kick.custom_step(.15)
			check(stage.camera.offset.dot(heading) > 0 and stage.camera.offset.length() < 1,"small recoil rebound")
			stage._shot_kick.custom_step(.21)
			check(stage.camera.offset.is_zero_approx() and shot.direction == heading,"camera settles without altering aim")
		m.advance(Gun.INTERVAL[rank]+.01,true)
		check(m.rounds==count-(2 if rank==2 else 1),"hold behavior")
		if rank==2:
			check(not last_shot(stage).direction.is_equal_approx(heading),"sustained fire has kick")
	press(false)
	m.advance(.5,true)
	check(m.burst_index==0,"recover aim")
	p.mana = 100.0
	for i in 15:
		if not m.rounds: break
		m.advance(2,true)
		tap(m)
	bar._refresh()
	check(m.rounds==0 and p.mana==100 and bar.punch_face.ammunition=="装填","empty, no automatic refill")
	tap(m)
	check(m.pending(m.Move.PUNCH) and not m.reloading,"queued empty tap during last shot")
	m.advance(Gun.INTERVAL[rank],true)
	check(m.rounds==count and is_equal_approx(p.mana,100.0-count*Gun.MANA[rank]) and m.reloading,"full reload")
	m.advance(Gun.RELOAD[rank]+.01,true)
	check(m.rounds==count and not m.reloading,"released tap reloads exactly once")
	m.rounds = 1
	m.punch_held = true
	m.advance(.01,true)
	m.advance(2,true)
	check(m.rounds==0 and not m.reloading,"holding last shot never reloads")
	m.punch_held = false
	m.punch_held = true
	m.advance(.01,true)
	m.advance(2,true)
	check(m.rounds==count and not m.reloading,"held reload never fires")
	m.punch_held = false
	m.rounds = 0
	p.mana = Gun.MANA[rank] - .25
	tap(m)
	check(not m.rounds and not m.reloading,"insufficient mana")
	p.mana = Gun.MANA[rank] + 1.25
	p.body.equip_binding(&"wrist")
	tap(m)
	check(not m.rounds and p.mana>1.25,"bound hands block reload")
	p.body._remove_binding(&"wrist")
	bar.punch.button_down.emit()
	bar.punch.button_up.emit()
	m.advance(.01,true)
	check(m.rounds==1 and p.mana==1.25 and m.reloading,"partial reload by button")
	if rank == 2:
		var data = bytes_to_var(var_to_bytes(stage.RunState.capture(stage)))
		check(Slots._can_restore(data),"valid snapshot")
		var bad: Dictionary = data.duplicate(true)
		bad.actor.cooldowns.rounds = count + 1
		check(not Slots._can_restore(bad),"invalid ammo")
		bad = data.duplicate(true)
		bad.actor.cooldowns.burst_index = Gun.SPRAY.size()
		check(not Slots._can_restore(bad),"invalid recoil")
		if not data.shift.bolts.is_empty():
			bad = data.duplicate(true)
			bad.shift.bolts[0].gun_rank = 4
			check(not Slots._can_restore(bad),"invalid projectile")
		if Slots.load_run(self,data):
			await scene_changed
			await physics_frame
			p = current_scene.player
			m = p.techniques
			check(not has_meta(&"load_error") and m.rounds==1 and m.reloading and m.punch_left>0.5,"restore reload")
			m.advance(2,true)
			check(m.rounds==1 and p.mana<2,"no duplicate reload")
		else: check(false,"load run")
	await ballistics(current_scene,p,rank)
	unload_current_scene()
	await process_frame

func run() -> void:
	allocation()
	for rank in [1,2,3]: await test_rank(rank)
	await create_timer(.3).timeout
	print("FIREARMS ",checks," checks ",failures," errors")
	quit(int(failures>0))
