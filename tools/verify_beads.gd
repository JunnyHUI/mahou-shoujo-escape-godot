extends "res://tools/verify_touch.gd"
const Slots := preload("res://factory/save_slots.gd")
const Alert := preload("res://factory/alert_rules.gd")
const B := State.Binding
const Site := B.BEADS
var hits := []
func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 156
	for level in [2,3,4]:
		var rules := Alert.new()
		rules.value = [20,40,70][level-2]
		var trap := false
		var pool := false
		for i in 60:
			var body := Alert.Body.new()
			root.add_child(body)
			rules.stimulus_trap(body,rng)
			if body.is_worn(Site):
				trap = true
				check(body.binding_at(Site).level==level,"trap grade")
			body.free()
			body = Alert.Body.new()
			root.add_child(body)
			if rules._try_accessory(body,rng,false)==Site:
				pool = true
				check(body.binding_at(Site).level==level,"pool grade")
			body.free()
		check(trap and pool,"bead pools")
		var sample := Alert.Body.new()
		root.add_child(sample)
		sample.bead_pulses.connect(func(n,g): hits.append([n,g]))
		check(sample.equip_beads(level),"size equip")
		var worn = sample.binding_at(Site)
		check(worn.bead_strength()==[7,10,13][level-2],"strength per size")
		check(sample.active_gear[worn].base_pleasure==[1.,1.5,2.][level-2],"tension per size")
		sample.pull_beads(50)
		check(worn.bead_strength()==[4,5,7][level-2],"partial strength rounds up")
		sample.pull_beads(50)
		check(hits.back()[1]==5*([3,5,7][level-2]+sample.sensitivity(&"anus")),"final size gain after removal")
		sample.free()
		hits.clear()
	check(B.new(B.Kind.BEADS,0).level==3,"legacy size")
	change_scene_to_file(Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	var b = p.body
	var hud = current_scene.get_node("Overlay/Location")
	var view = hud.console.bead_view
	b.bead_pulses.connect(func(n,g): hits.append([n,g]))
	check(b.equip_beads() and not b.equip_beads(),"only one")
	var item = b.binding_at(Site)
	check(item.max_durability == 100 and not item.lockable and not item.has_slip_track and hits[0][0]==10,"fixed durability")
	check(view.visible and view.opened,"closeup open")
	view.zoom.pressed.emit()
	check(view.enlarged,"zoom")
	view.toggle.pressed.emit()
	check(not view.opened and not view.picture.visible,"close")
	view.toggle.pressed.emit()
	var full = b._pulse_damage(item)
	b.pull_beads(9)
	check(view.strand.target==0 and hits.size()==1 and item.bead_count()==10,"partial step")
	b.pull_beads(41)
	check(hits.size()==2 and hits.back()[0]==5 and hits.back()[1]==5*(5+b.sensitivity(&"anus")),"five pops one gain")
	check(view.strand.target==5 and view.strand.progress==0,"five steps queued")
	view.strand.advance(.09)
	check(is_equal_approx(view.strand.progress,1.0),"one bead per pulse")
	check(is_equal_approx(b._pulse_damage(item),full*.5),"half tension")
	p.pleasure.value=0.
	p.strength=6
	var strength = p.current_strength
	check(strength==6 and p.escape.start(Site,B.Method.STRUGGLE) and item.durability==50-strength,"manual strength")
	check(is_equal_approx(hits.back()[1],full*.5),"one manual pulse")
	b.equip_binding(&"vagina_outer",B.Kind.CROTCH_BELT,false,false,false,false,0.,-1,true)
	check(not b.pull_beads(10) and not p.escape.can_start(Site,B.Method.STRUGGLE) and not b.take_off(Site),"outer cover")
	b.take_off(&"vagina_outer")
	var patrol = current_scene.get_node("PatrolEncounter")
	patrol._remember_loadout()
	patrol._inspection_result(true)
	check(item.durability<100,"decoy")
	patrol._inspection_result()
	check(item.durability==100 and view.strand.target==0,"inspection")
	p.pleasure.value=0.
	var hook = p.hook_sources[3]
	var foot: Vector2 = hook.global_position + hook.inward * 12.0
	p.apply_fitted_posture(p.Posture.SITTING,foot)
	p.marker.global_rotation=Vector2.DOWN.angle_to(hook.inward)
	check(not hook.available(p,Site),"wrong facing")
	p.marker.global_rotation=Vector2.DOWN.angle_to(-hook.inward)
	check(hook.first_available(p)==Site and hook.attach(p,Site),"attach")
	if p.zipper_hook:
		hook.pull(hook.inward,.5)
		var low = item.durability
		check(low==70,"radial pull")
		hook.pull(-hook.inward,.25)
		hook.pull(hook.inward,.25)
		check(item.durability==low,"retrace")
		var data=State.capture(current_scene)
		check(Slots._can_restore(data),"save tether")
		var saved=data.duplicate(true)
		for grade in [0,2,3,4,5]:
			data.actor.wear[Site].level=grade
			check(Slots._can_restore(data)==(grade!=5),"saved bead grade")
			if grade!=5:
				var loaded=State._binding(data.actor.wear[Site])
				check(loaded.level==(3 if grade==0 else grade) and loaded.bead_count()==7,"size round trip")
		data.actor.wear[Site].level=0
		data.actor.zipper.bead_start=0.
		check(not Slots._can_restore(data),"bad tether")
		check(Slots.load_run(self,saved),"load hooked")
		await scene_changed
		await physics_frame
		p=current_scene.player
		b=p.body
		view=current_scene.get_node("Overlay/Location").console.bead_view
		hook=p.hook_sources[3]
		check(view.strand.progress==3 and p.zipper_hook==hook and b.binding_at(Site).durability==low,"restore peak")
		hook.pull(hook.inward,2.)
		check(not b.is_worn(Site) and not p.zipper_hook and view.closing,"immediate detach")
		await create_timer(1.65).timeout
		check(not view.visible and view.strand.progress==10,"last bead before close")
		change_scene_to_file(Slots.DEBUG_MAP)
		await scene_changed
		await physics_frame
		p=current_scene.player
		b=p.body
		view=current_scene.get_node("Overlay/Location").console.bead_view
		p.strength=9
		check(b.equip_beads() and p.escape.can_start(Site,B.Method.UNTIE) and not p.escape.can_start(Site,B.Method.STRUGGLE),"strength below remaining")
		p.pleasure.value=0.
		p.strength=10

		check(p.escape.can_start(Site,B.Method.STRUGGLE) and p.escape.start(Site,B.Method.UNTIE),"start drag at threshold")
		p.strength=9
		check(not p.escape.drag_bead(1.,1.) and b.binding_at(Site).durability==100,"strength drop blocks drag")
		check(p.escape.bead_effort>0. and p.escape.bead_effort<1.,"weak drag has tension")
		p.escape.drag_bead(1.,-1.)
		check(p.escape.bead_effort==0.,"weak drag springs back")
		p.strength=10
		p.escape.advance(5.)
		check(b.binding_at(Site).durability==100,"time alone cannot remove")
		check(not p.escape.drag_bead(.6,1.) and p.escape.drag_bead(.31,1.),"equal strength resistance")
		check(p.escape.drag_bead(.66,1.),"one spare point reduces resistance")
		check(b.binding_at(Site).durability==80 and view.strand.target==2,"partial drag removal")
		p.escape.cancel()
		check(b.binding_at(Site).durability==80 and p.escape.bead_steps==0,"cancel preserves completed steps")
		check(p.escape.start(Site,B.Method.UNTIE) and p.escape.bead_steps==8,"resume remaining steps")
		for i in 3: p.escape.drag_bead(1.,1.)
		check(p.escape.bead_chain==0 and b.binding_at(Site).bead_count()==5,"margin four does not trigger")
		check(p.escape.bead_risk() and p.escape.drag_bead(1.,1.) and p.escape.bead_chain==1,"margin five latches")
		p.strength=0
		p.escape.drag_bead(1.,-1.)
		p.escape.advance(.14)
		check(b.binding_at(Site).bead_count()==4,"release keeps chain timing")
		p.escape.advance(.01)
		check(b.binding_at(Site).bead_count()==3 and p.escape.bead_interval()<.148,"chain accelerates")
		p.escape.advance(1.)
		check(not b.is_worn(Site) and view.closing,"finish drag removal")
		# Keep successive fixtures from jointly triggering the action lock.
		p.pleasure.value=0.
		p.strength=10
		check(b.equip_beads(4) and view.strand.radius_px==50.,"large art")
		p.pleasure.value=0.
		check(p.escape.bead_margin()==-3 and not p.escape.can_start(Site,B.Method.STRUGGLE),"large strength gate")
		b.pull_beads(30)
		p.pleasure.value=0.
		check(p.escape.bead_margin()==0 and p.escape.can_start(Site,B.Method.STRUGGLE),"large after hook")
		b.take_off(Site)
		check(b.equip_beads(2) and view.strand.radius_px==31.,"small art")
		p.pleasure.value=0.
		p.strength=7
		check(p.escape.bead_margin()==0 and p.escape.can_start(Site,B.Method.STRUGGLE),"small strength gate")
	unload_current_scene()
	await create_timer(.3).timeout
	print("BEADS ",checks," checks ",errors," errors")
	quit(int(errors>0))
