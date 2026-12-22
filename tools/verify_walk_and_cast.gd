extends SceneTree

const Slots := preload("res://factory/save_slots.gd")
var checks := 0
var errors := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, reason: String):
	checks += 1
	if not ok:
		errors += 1
		push_error(reason)

func turning(p):
	var start: Vector2 = p.global_position
	p.marker.global_rotation = 0.0
	p.posture_just_changed = false
	Input.action_press("move_east")
	p._update_motion(.05)
	check(is_equal_approx(rad_to_deg(p.marker.global_rotation),16.5), "standing turn at 330 degrees per second")
	Input.action_release("move_east")
	p.global_position = start

func walking(p):
	var b = p.body
	b.primary_family = b.Binding.Family.LEATHER
	var origin: Vector2 = p.global_position
	p.strength = 5
	p.marker.global_rotation = 0.0
	p.posture_just_changed = false
	Input.action_press("move_north")
	var count := 0
	for slot in [&"", &"vagina_outer", &"eyes", &"neck", &"mouth", &"mid_upper_arm", &"above_elbow", &"below_elbow", &"mid_forearm", &"wrist", &"palm", &"fingers"]:
		if slot != &"": b.equip_binding(slot)
		check(b.worn_restraints == count, "piece count %d at %s got %d" % [count, slot, b.worn_restraints])
		p.global_position = origin
		p.stamina = 45.0
		p._update_motion(0.1)
		check(p.global_position.distance_to(origin) > 0.1, "walking %d" % count)
		check(is_equal_approx(p.stamina, 45.0 + 0.35 * maxf(0,1 - 0.1*count)), "walking recovery %d got %f" % [count,p.stamina])
		count += 1
	Input.action_release("move_north")
	p.stamina = 45.0
	p._update_motion(0.1)
	check(is_equal_approx(p.stamina,45.35), "stationary recovery")
	for slot in b._worn.keys(): b._remove_binding(slot)
	check(b.worn_restraints == 0,"removed gear")
	Input.action_press("move_north")
	Input.action_press("sprint")
	p._update_motion(0.1)
	check(p.stamina < 45.35,"sprinting costs stamina")
	Input.action_release("move_north")
	Input.action_release("sprint")

func spells(p):
	p.magic_proficiency = 10
	p.mana = 0
	check(p.cast_spell(p.BOLT) == p.Spell.Result.NO_MANA and p.cooldown_left(p.BOLT) == 0, "no cooldown on rejection")
	p.mana = 100
	p.cast_spell(p.PERCEPTION)
	p.cancel_cast()
	check(p.cooldown_left(p.PERCEPTION) == 0, "no cooldown on interruption")
	for spell in [p.PERCEPTION,p.BOLT,p.UNLOCK]+p.Talents.OPTIONS:
		if spell == p.Talents.INVISIBLE: continue # Timed from reveal in verify_invisibility.
		var slot := &""
		if spell.effect == p.Spell.Effect.UNLOCK:
			slot = &"mid_thigh"
			p.body.equip_binding(slot,p.body.Binding.Kind.BELT,false,true)
		p.mana = 100
		var name: String = spell.resource_name
		var result = p.cast_spell(spell,slot,null,&"",p.global_position)
		check(result == p.Spell.Result.STARTED,"cast " + name)
		if p.casting: p._advance_cast(21.0)
		check(spell.cooldown > 0 and is_equal_approx(p.cooldown_left(spell),spell.cooldown),"cooldown " + name)
		var paid = p.mana
		check(p.cast_spell(spell,slot,null,&"",p.global_position) == p.Spell.Result.INTERRUPTED and p.mana == paid, "repeat " + name)
		if slot != &"": p.body._remove_binding(slot)
	var saved = current_scene.RunState.capture(current_scene)
	p._advance_cooldowns(0.6)
	check(p.cooldown_left(p.BOLT) == 0 and p.cooldown_left(p.PERCEPTION) > 0,"independent timers")
	check(saved.actor.values.spell_cooldowns.has(p.BOLT.resource_path),"snapshot frozen")
	p._advance_cooldowns(30)
	check(is_equal_approx(p.cooldown_left(p.Talents.TELEPORT),149.4), "long teleport timer survives short cooldowns")
	p._advance_cooldowns(149.4)
	check(p.spell_cooldowns.is_empty(),"all timers cleared")

func teleport(p):
	var spell = p.Talents.TELEPORT
	var field = current_scene
	var bar = field.perception.magic_hud
	check(spell.cooldown == 180.0 and spell.slot_cost == 2 and spell.conditions == p.Spell.Method.HANDS, "teleport spec")
	check(bar.buttons.has(spell) and bar.buttons[spell].icon.region.end.y <= bar.buttons[spell].icon.atlas.get_height(), "teleport HUD icon")
	var origin: Vector2 = p.global_position
	p.body.toe_rank = 0
	p.body.set_sample_worn(&"palm", true)
	check(p.cast_spell(spell) == p.Spell.Result.NO_METHOD, "teleport cannot use mouth")
	p.body.set_sample_worn(&"palm", false)
	p.mana = 100
	bar._process(0)
	bar.buttons[spell].pressed.emit()
	check(p.casting == spell and field.aimed_spell == null, "teleport starts without aim")
	p.cancel_cast()
	check(p.global_position == origin and not p.cooldown_left(spell), "interruption stays in place")
	var sites = field.traps.sites.duplicate()
	field.traps.sites.clear()
	var before = p.mana
	p.cast_spell(spell)
	p._advance_cast(10.0)
	check(p.global_position == origin and p.mana == before and not p.cooldown_left(spell), "no landing refunds cast")
	field.traps.sites = sites
	var rooms := {}
	var map_state = field.traps.rng.state
	for pose in p.Posture.values():
		for i in 16:
			p.apply_fitted_posture(pose,p.global_position)
			p.mana = 100
			origin = p.global_position
			check(p.cast_spell(spell) == p.Spell.Result.STARTED, "teleport starts")
			p._advance_cast(10.0)
			var at: Vector2 = p.global_position
			var room = field.get_node("Floor").location_at(at)
			rooms[room] = true
			check(room not in ["","出口","东侧出口"] and at != origin and p.posture == pose, "teleport inside and keep pose")
			check(p.marker.fit_center(pose,at,p.marker.global_rotation,false) == at, "teleport collision")
			check(p.mana == 100 - spell.mana_cost and p.cooldown_left(spell) == 180.0, "teleport cost and cooldown")
			p._advance_cooldowns(180.0)
	check(rooms.size() > 1 and field.traps.rng.state == map_state, "independent random destinations")

func run():
	change_scene_to_file(Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	turning(p)
	walking(p)
	spells(p)
	teleport(p)
	unload_current_scene()
	await create_timer(0.5).timeout
	print("WALK AND CAST ",checks," checks ",errors," errors")
	quit(int(errors>0))
