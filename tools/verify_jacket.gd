extends "res://tools/verify_hook.gd"

const Rules = preload("res://factory/alert_rules.gd")

func run() -> void:
	change_scene_to_file(State.Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	var body = p.body
	var hud = current_scene.get_node("Overlay/Location")
	var hook = p.hook_sources[0]
	var at: Vector2 = hook.global_position + hook.inward * 17.0
	hook.mount_height = hook.Height.MEDIUM
	p.apply_fitted_posture(p.Posture.STANDING, at)
	body.primary_family = Binding.Family.LEATHER
	body.equip_binding(Sleeve,Binding.Kind.JACKET)
	var wrist = body.binding_at(Sleeve)
	var band = body.binding_at(Upper)
	check(body.hand_capacity == 0 and body.arm_grade == 3 and body.covered_for_tools(Left), "full jacket coverage")
	check(wrist.level == 4 and band.level == 4 and wrist.durability == 432 and band.durability == 324, "jacket tracks")
	for part in [wrist,band]:
		check(not part.has_slip_track and not part.allows(Method.SLIP,20) and part.allows(Method.CUT) and part.allows(Method.STRUGGLE), "methods")
		check(body._struggle_factor(part)==0.5,"mutual protection")
	for pose in [0,1,2,3]:
		for profile in [&"upper_arm",&"forearm",&"hand"]:
			var contact = body.Contact
			check(contact.heights(profile,pose,3,body.upper_back_method) == contact.heights(profile,pose,3,body.Upper.Back.JAPANESE),"jacket heights")
			check(contact.in_area(profile,pose,Vector2.UP,false,body.upper_back_method) and not contact.in_area(profile,pose,Vector2.DOWN,false,body.upper_back_method),"front reach")
	var toward := Vector2.UP.angle_to(-hook.inward)
	p.marker.global_rotation = toward + PI
	check(not hook.available(p,Sleeve) and not hook.available(p,Upper),"rear unavailable")
	p.marker.global_rotation = toward
	check(hook.available(p,Sleeve) and hook.available(p,Upper),"front availability")
	var trial := Trial.new()
	check(trial.begin(p,hook),"enter hook trial")
	check(trial.points.size()==5,"five front targets")
	var targets := trial.points.keys()
	trial._close()
	for key in targets:
		var test := Trial.new()
		check(test.begin(p,hook),"start buckle trial")
		var contact = test.points[key]
		test._pose(0.)
		var low: float = contact.aim.y
		test.lift = 1.
		test._pose(0.)
		var span: float = low - contact.aim.y
		test.lift = clampf((low-test.pin.y)/span,-1.,1.)
		test.x += test.pin.x - contact.aim.x
		test._pose(0.)
		test.advance(0.,0.,0.)
		check(test.finished and body.binding_at(contact.slot).hook_assisted,"catch correct buckle "+str(key))
		if not test.finished: test._close()
		hook.release()
	for slot in [Sleeve,Upper]:
		check(hook.attach(p,slot),"attach jacket")
		check(body._struggle_factor(body.binding_at(slot))==1.0 and State.capture(current_scene).actor.wear[slot].hook_index==0,"hook offsets reduction")
		hook.release()
	var snapshot = body.inspection_snapshot()
	check(p.part_heights(Sleeve)==p.part_heights(&"wrist") and p.part_heights(Upper)==p.part_heights(&"mid_upper_arm"),"tool heights")
	check(p.environment_contact(Sleeve,hook.interaction_point(),hook.Height.MEDIUM),"front tool")
	check(body.occupied_neighbors(Sleeve).is_empty() and body.occupied_neighbors(Upper).is_empty(),"separate damage")
	body.apply_tool(Upper,Method.CUT,1.0)
	check(body.jacket_wrist() and not body.jacket_upper() and body._struggle_factor(wrist)==1.0 and wrist.durability==432,"upper only removed")
	check(hud.console.portrait.armbinder_front.current.resource_path.ends_with("jacket_light.tres"),"light portrait")
	body.restore_missing(snapshot)
	check(body.jacket_upper() and body.jacket_wrist(),"restore upper")
	body.apply_tool(Sleeve,Method.CUT,1.0)
	check(body.jacket_upper() and not body.jacket_wrist() and p.inventory.hand_capacity==1 and body.Status.Id.WRIST not in body.active_effects,"shared grip")
	check(hud.console.portrait.armbinder_front.current.resource_path.ends_with("jacket_open.tres"),"open portrait")
	var save := State.capture(current_scene)
	check(State.Slots._can_restore(save),"partial save")
	State._restore_actor(p,save.actor)
	check(body.jacket_upper() and not body.jacket_wrist() and p.inventory.hand_capacity==1,"partial restore")
	body.apply_tool(Upper,Method.CUT,1.0)
	check(not body.wearing_jacket() and p.inventory.hand_capacity==2,"both off")
	var rules := Rules.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 422
	var hits := 0
	for i in 500:
		if rules._roll_sleeve(body,Binding.Kind.ARMBINDER,rng)==Binding.Kind.JACKET: hits+=1
	check(hits>200 and hits<300,"leather split")
	hits = 0
	for i in 500:
		if rules._roll_sleeve(body,Binding.Kind.REINFORCED_ARMBINDER,rng)==Binding.Kind.PRAYER_ARMBINDER: hits+=1
	check(hits>200 and hits<300,"reinforced leather split")
	for shoulders in [true,false]:
		body.equip_binding(&"wrist")
		check(body.is_worn(&"wrist"),"inner wrist setup")
		body.equip_binding(Sleeve,Binding.Kind.PRAYER_ARMBINDER)
		body.equip_binding(&"wrist",-1,false,false,false,false,1.0)
		check(p.prayer_bound and not body.is_worn(&"wrist") and not body.can_equip_tape(Binding.Kind.TAPE_TOGETHER),"exclusive prayer")
		var inner_piece = body.binding_at(Sleeve)
		check(not body.take_off(Sleeve) and not p.escape.can_start(Sleeve,Method.STRUGGLE) and not p.escape.can_start(Sleeve,Method.SLIP),"inner actions blocked")
		body.apply_tool(Sleeve,Method.CUT,1.0,true)
		check(body.binding_at(Sleeve)==inner_piece and not hook.attach(p,Sleeve,true),"inner tool and hook blocked")
		check(not body.open_zipper(Sleeve) and Sleeve not in body.occupied_neighbors(Upper),"protected zipper and shell")
		body.binding_at(Left).set_fit(0.5)
		check(p.escape.can_start(Left,Method.SLIP),"inner strap available")
		if not shoulders:
			body.apply_tool(Left,Method.CUT,1.0)
			check(not body.is_worn(Left) and p.prayer_bound and not body.open_zipper(Sleeve),"strap only")
		var panel = hud.console.portrait
		panel.show_facing(body,Sleeve,panel.Facing.BACK)
		check(panel.prayer_back.visible and panel.prayer_back.texture != null,"prayer portrait")
		var full := State.capture(current_scene)
		check(State.Slots._can_restore(full),"prayer save")
		State._restore_actor(p,full.actor)
		full.actor.wear.erase(Upper)
		check(not State.Slots._can_restore(full),"missing prayer band")
		var retained = body.binding_at(Wrist)
		var shell = body.binding_at(Sleeve)
		check(p.prayer_bound and retained and shell.reinforcements.size()==2,"prayer restore")
		body._remove_binding(Upper)
		panel.show_facing(body,Sleeve,panel.Facing.BACK)
		check(not panel.prayer_back.visible and panel.armbinder_motion.visible,"regular portrait")
		check(not p.prayer_bound and shell==body.binding_at(Sleeve) and shell.kind==Binding.Kind.ARMBINDER,"downgrade")
		check(body.is_worn(Left)==shoulders and retained==body.binding_at(Wrist) and shell.reinforcements==[retained],"retained bands")
		if shoulders:
			check(p.escape.can_start(Left,Method.SLIP) and body.binding_at(Sleeve).can_unzip(Sleeve),"inner actions restored")
		var partial := State.capture(current_scene)
		check(State.Slots._can_restore(partial),"downgrade save")
		State._restore_actor(p,partial.actor)
		check(body.binding_at(Sleeve).reinforcements.size()==1 and not p.prayer_bound,"downgrade restore")
		body._remove_binding(Sleeve)
	body.equip_binding(Sleeve,Binding.Kind.PRAYER_ARMBINDER)
	p.marker.global_rotation = toward + PI
	body.binding_at(Left).set_fit(0.5)
	for buckle in [Upper,Wrist,Left]:
		var rear := Trial.new()
		if not rear.begin(p,hook):
			check(false,"prayer hook available")
			continue
		check(rear.points.size()==4 and not rear.points.has(Sleeve) and rear.points[Upper].anchor.y > rear.points[Wrist].anchor.y,"bands and straps without zipper")
		var pin_target = rear.points[buckle]
		var piece = body.binding_at(buckle)
		var before: float = body._direct_slip_factor(piece) if buckle==Left else body._struggle_factor(piece)
		rear._pose(0.)
		var start_y: float = pin_target.aim.y
		rear.lift = 1.
		rear._pose(0.)
		rear.lift = clampf((start_y-rear.pin.y)/(start_y-pin_target.aim.y),-1.,1.)
		rear.x += rear.pin.x-pin_target.aim.x
		rear._pose(0.)
		rear.advance(0.,0.,0.)
		var after: float = body._direct_slip_factor(piece) if buckle==Left else body._struggle_factor(piece)
		check(rear.finished and piece.hook_assisted and after==before*2,"catch and assist "+str(buckle))
		if not rear.finished: rear._close()
		hook.release()
	body._remove_binding(Wrist)
	check(p.prayer_bound,"wrist removal keeps prayer")
	var inspection = body.inspection_snapshot()
	body.apply_tool(Upper,Method.CUT,1.0)
	check(not p.prayer_bound and not body.is_worn(Wrist) and body.is_worn(Sleeve),"cut lower after wrist")
	check(hook.available(p,Left) and hook.attach(p,Left),"ordinary shoulder hook restored")
	hook.release()
	body.restore_missing(inspection)
	check(p.prayer_bound and body.is_worn(Upper) and not body.is_worn(Wrist),"restore prayer without wrist")
	body._remove_binding(Sleeve)
	rules.value = 75
	for i in 12:
		rules.fit_uniform_piece(body,Sleeve,rng)
		check(body.jacket_wrist()==body.jacket_upper() and body.is_worn(Sleeve),"uniform complete")
		check(State.Slots._can_restore(State.capture(current_scene)),"uniform saveable")
	rules.value = 95
	rules.fit_uniform_piece(body,Sleeve,rng)
	check(body.binding_at(Sleeve).kind in Binding.REINFORCED_SLEEVES and not body.jacket_upper(),"reinforced kept separate")
	body._remove_binding(Sleeve)
	body.primary_family = Binding.Family.ROPE
	body.equip_binding(Sleeve,Binding.Kind.PRAYER_ARMBINDER)
	check(not body.is_worn(Sleeve),"leather only")
	for i in 32: check(rules._roll_sleeve(body,Binding.Kind.REINFORCED_ARMBINDER,rng)==Binding.Kind.REINFORCED_ARMBINDER,"rope reinforced")
	for i in 8: check(rules._roll_sleeve(body,Binding.Kind.ARMBINDER,rng)==Binding.Kind.ARMBINDER,"rope pool")
	unload_current_scene()
	await create_timer(0.25).timeout
	print("JACKET ",checks," checks ",errors," errors")
	quit(int(errors>0))
