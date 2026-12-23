extends "res://tools/verify_touch.gd"

const Gear = State.Binding.SensitiveEquipment

func _sole_motion() -> void:
	var p = preload("res://player/player.tscn").instantiate()
	root.add_child(p)
	var b = p.body
	b.primary_family = b.Binding.Family.LEATHER
	b.equip_binding(&"sole")
	p.land_in_place()
	check(p.pleasure.value == 0.0, "sole: zero sensitivity ignores landing")
	b.set_sensitivity(&"sole", 4)
	b.binding_at(&"sole").set_fit(0.7)
	b.equip_binding(&"thigh_root")
	b.set_sensitivity(&"thigh_root", 4)
	b.binding_at(&"thigh_root").set_fit(0.7)
	var sole: Gear = b.active_gear[b.binding_at(&"sole")]
	p.spend_stamina(1.0)
	p.step.begin(Vector2.RIGHT, 12.0, p.HOP_DURATION, 0.5, p.HOP_COST, false)
	p._advance_step(p.HOP_DURATION * 0.5)
	check(p.step.active and p.pleasure.value == 0.0 and sole.spent == 1.0, "sole: no landing during flight")
	p._advance_step(p.HOP_DURATION * 0.5)
	check(is_equal_approx(p.pleasure.value, 1.65) and sole.spent == 1.0, "sole: one extra landing pulse, remainder intact")
	p.pleasure.value = 0.0
	p.spend_stamina(2.0)
	check(is_equal_approx(p.pleasure.value, 1.1), "sole: ordinary payment unchanged")
	p.pleasure.value = 0.0
	p.apply_fitted_posture(p.Posture.SITTING, p.position)
	p._start_scoot(Vector2.RIGHT, 6.0, 12.0, 1.0, 0.1)
	check(is_equal_approx(p.pleasure.value, 3.3) and sole.spent == 0.0, "sole: two grounded pulses double only sole")
	check(is_equal_approx(b.fall_stimulus(), 1.1), "sole: falls do not double")
	p.pleasure.value = 0.0
	b.set_sensitivity(&"sole", 8)
	b.binding_at(&"sole").set_fit(1.0)
	p.apply_fitted_posture(p.Posture.STANDING, p.position)
	p.balance.clear()
	p.stamina = 1.0
	p._hop_sprinting = true
	p.build.skills[&"stride"] = 3
	p._settle_step(true, p._hop_cost(true))
	check(is_equal_approx(p.pleasure.value, 0.9) and sole.spent == 1.0, "sole: landing samples current fit and sensitivity below threshold")
	p.stamina = 80.0
	p.pleasure.value = 0.0
	b.equip_binding(&"footwear")
	check(not b.is_worn(&"sole") and b.landing_stimulus() == 0.0, "sole: wearing shoes clears previous sole effect")
	b.equip_binding(&"sole")
	b.binding_at(&"sole").set_fit(0.7)
	check(b.wearing_heels and b.is_worn(&"sole"), "sole: belt outside heels")
	p.pleasure.value = 0.0
	p.balance.clear()
	p.land_in_place()
	check(is_equal_approx(p.pleasure.value, 1.15), "sole: heels suppress landing bonus")
	p.pleasure.value = 0.0
	p.apply_fitted_posture(p.Posture.SUPINE, p.position)
	p._settle_step(false, 3.0)
	check(is_equal_approx(p.pleasure.value, 1.15), "sole: heels suppress movement bonus")
	p.free()

func run() -> void:
	_sole_motion()
	var slots = load("res://factory/save_slots.gd")
	change_scene_to_file(slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	var body = p.body
	body.primary_family = body.Binding.Family.LEATHER
	p.stamina = 80.0
	p.pleasure.value = 0.0
	body.set_sensitivity(&"vagina",2)
	body.equip_binding(&"vagina_outer")
	p.spend_stamina(2.75)
	check(p.pleasure.value == 0.0, "tension below threshold")
	p.spend_stamina(0.25)
	check(is_equal_approx(p.pleasure.value,1.65), "tension includes sensitivity and tightness")
	p.spend_stamina(7.0)
	check(is_equal_approx(p.pleasure.value,4.95), "two pulses on one payment")
	var worn = body.binding_at(&"vagina_outer")
	var original_fit = worn.durability
	worn.receive_escape_damage(8.0,State.Binding.Method.STRUGGLE,true)
	var data = State.capture(current_scene)
	check(slots._can_restore(data) and slots.load_run(self,data), "tension save")
	await scene_changed
	p = current_scene.player
	body = p.body
	var gear: Gear = body.active_gear[body.binding_at(&"vagina_outer")]
	check(gear.spent == 1.0, "new save preserves remainder")
	var encounter = current_scene.get_node("PatrolEncounter")
	worn = body.binding_at(&"vagina_outer")
	current_scene._seize(false)
	encounter._remember_loadout()
	encounter._decoy_count = encounter._last_count
	encounter._decoy_locks = encounter._last_locks.duplicate()
	encounter._inspection_result(true)
	check(worn.durability < original_fit,"decoy ignores loose belt")
	encounter._inspection_result()
	check(worn.durability == original_fit and gear.spent == 1.0,"inspection restores original fit after save without resetting cost")
	check(body.retighten_tension()==0,"no repeated tightening")
	body.equip_binding(&"nipples",State.Binding.Kind.BELT,false,false,false,false,0.75)
	var checked = body.binding_at(&"nipples")
	var baseline = checked.durability
	checked.receive_escape_damage(40.0,State.Binding.Method.STRUGGLE,true)
	encounter._inspection_result()
	check(checked.durability == baseline,"restore partial fit without escalating")
	body.take_off(&"nipples")
	worn.receive_escape_damage(8.0,State.Binding.Method.STRUGGLE,true)
	encounter._inspection_result()
	check(is_equal_approx(worn.durability,original_fit*1.2),"restore before applying inspection penalty")
	var timing = data.actor.wear[&"vagina_outer"].timing
	timing.erase("stamina_interval")
	timing.spent = 4.0
	check(slots._can_restore(data) and slots.load_run(self,data), "legacy tension save")
	await scene_changed
	p = current_scene.player
	body = p.body
	var sheet = current_scene.get_node("Overlay/Location/BodyInspector")
	gear = body.active_gear[body.binding_at(&"vagina_outer")]
	check(gear.spent == 2.0, "legacy save preserves progress")
	body.set_sensitivity(&"vagina",2)
	body.set_sensitivity(&"nipples",1)
	body.set_sensitivity(&"thigh_root",2)
	body.set_sensitivity(&"sole",0)
	for site in [&"nipples",&"thigh_root",&"sole"]:
		body.equip_binding(site)
	check(body.active_gear.size() == 3,"zero sensitivity local gear inactive")
	body.set_sensitivity(&"sole",1)
	for site in [&"vagina_outer",&"nipples",&"thigh_root",&"sole"]:
		var effect: Gear = body.active_gear[body.binding_at(site)]
		check(effect.base_pleasure == (1.0 if site in [&"vagina_outer",&"nipples"] else 0.5),"belt base " + str(site))
	for site in [&"vagina_outer",&"anus",&"nipples",&"thigh_root",&"sole"]:
		sheet._select(site)
		check(sheet.notes.text.contains("牵扯"),"equipment note " + str(site))
	var chest = body.binding_at(&"nipples")
	chest.set_fit(0.7)
	body.set_sensitivity(&"nipples",0)
	check(body._pulse_damage(chest) == 1.0,"fitted base unaffected")
	body.set_sensitivity(&"nipples",10)
	check(body._pulse_damage(chest) == 1.25,"fitted sensitivity adds 25 percent at ten")
	body.set_sensitivity(&"anus",10)
	var belt = body.binding_at(&"vagina_outer")
	check(is_equal_approx(body._pulse_damage(belt),1.65),"coverage alone adds no sensitivity")
	var original = gear.stimulated
	gear.stimulated = [&"anus"]
	check(body._pulse_damage(belt) == 1.875,"direct stimulation uses reduced sensitivity")
	gear.stimulated = [&"vagina",&"anus"]
	check(is_equal_approx(body._pulse_damage(belt),2.025),"mixed stimulation scales each site independently")
	gear.stimulated = original
	chest.set_fit(1.0)
	body.set_sensitivity(&"nipples",1)
	p.pleasure.value = 0.0
	p.spend_stamina(1.0)
	check(is_equal_approx(p.pleasure.value,1.65),"independent counters")
	p.spend_stamina(2.0)
	check(is_equal_approx(p.pleasure.value,4.74375),"four independent multipliers")
	check(is_equal_approx(body.fall_stimulus(),4.74375) and gear.spent == 2.0,"fall keeps remainders")
	body.equip_binding(&"eyes")
	p.pleasure.apply_mark()
	p.pleasure.value = 0.0
	p.spend_stamina(3.0)
	check(is_equal_approx(p.pleasure.value,9.2503125),"eye and mark multiply once")
	p.pleasure.value = 0.0
	p.pleasure.gain(10.0)
	check(is_equal_approx(p.pleasure.value,19.5),"unrelated source unchanged")
	p.pleasure.gain(50.0)
	check(p.pleasure.lock_left > 0 and p.pleasure.after_left == 0, "climax precedes afterglow")
	p.pleasure.gain(10.0)
	check(p.pleasure.value == 0.0, "no gain during lock")
	p.pleasure.advance(p.pleasure.lock_left)
	check(p.pleasure.after_left > 0, "afterglow starts at lock expiry")
	var strip = sheet.effects
	var after = body.Status.Id.AFTERGLOW
	strip._refresh()
	strip._hover(after,true)
	check(strip.buttons[after].visible and strip.caption.text.contains("-50%"), "afterglow tooltip")
	var caption: String = strip.caption.text
	p.pleasure.advance(1.0)
	strip._refresh()
	check(strip.caption.text != caption, "afterglow timer ticks")
	p.spend_stamina(3.0)
	check(is_equal_approx(p.pleasure.value,9.2503125 * 0.5), "afterglow halves marked equipment gain once")
	p.pleasure.value = 0.0
	p.pleasure.gain(10.0)
	check(is_equal_approx(p.pleasure.value,9.75), "afterglow halves direct gain")
	p.pleasure.advance(p.pleasure.after_left)
	strip._refresh()
	check(not strip.buttons[after].visible, "afterglow clears from HUD")
	p.pleasure.value = 0.0
	p.pleasure.gain(10.0)
	check(is_equal_approx(p.pleasure.value,19.5), "normal gain at afterglow expiry")
	gear.trigger = Gear.Trigger.TIMED
	gear.base_pleasure = 2.0
	check(not gear.has_tension and body._pulse_damage(body.binding_at(&"anus")) == 6.0,"timed source exempt")
	current_scene.get_node("Overlay/Location/PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("TENSION ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
