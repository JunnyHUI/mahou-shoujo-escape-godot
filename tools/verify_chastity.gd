extends "res://tools/verify_touch.gd"

const Alert := preload("res://factory/alert_rules.gd")
const B := State.Binding
const Front := B.CHASTITY
const Rear := B.CHASTITY_BACK

func run() -> void:
	change_scene_to_file(State.Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var actor = current_scene.player
	var body = actor.body
	var panel = current_scene.get_node("Overlay/Location").console.portrait
	var rules := Alert.new()
	rules.value = 75
	for family in [B.Family.LEATHER,B.Family.ROPE]:
		actor.pleasure.value = 0.0
		body.primary_family = family
		body.equip_binding(&"vagina_outer")
		var wrap = body.binding_at(&"anus")
		check(body.equip_insert() and body.equip_beads(), "wrap allows internal fitting")
		var unit: StringName = body.equip_egg(B.INSERT)
		check(unit != &"" and not body.take_off(unit) and not body.take_off(B.INSERT) and not body.pull_beads(100), "wrap prevents removal")
		check(panel.belt.get_index() < panel.egg_lead.get_index(),"waist backing must not cut the lead")
		body.equip_binding(Front)
		check(panel.belt.visible == (family == B.Family.ROPE),"plate covers only the leather waist backing")
		check(body.binding_at(&"anus") == wrap and body.binding_at(Front) == body.binding_at(Rear), "wrap and metal coexist")
		check(not panel.insert_layer.texture and panel.egg_layers[0].texture and panel.chastity_belt.texture, "plate hides insert only")
		check(not body.equip_wand() and not body.is_worn(&"thigh_root") and body.equip_egg(B.BEADS) == &"", "blocked fitting has no side effects")
		check(body.unlock(Rear) and not body.binding_at(Front).has_lock, "shared unlock")
		var saved := State.capture(current_scene)
		check(State.Slots._can_restore(saved), "validate both layers")
		State._restore_actor(actor,saved.actor)
		check(not body.binding_at(Front).has_lock and not body.take_off(unit), "saved unlocked belt still covers")
		check(actor.escape.start(Front,Method.UNTIE), "start normal removal")
		actor.escape.advance(10.0)
		check(not body.is_worn(Rear) and panel.belt.visible and panel.insert_layer.texture and not body.take_off(B.INSERT), "hand removal reveals inner wrap")
		actor.pleasure.value = 0.0
		check(body.take_off(&"anus") and body.take_off(unit) and body.take_off(B.INSERT) and body.take_off(B.BEADS), "last cover removed")
	body.equip_binding(Rear)
	check(not body.equip_beads() and not body.equip_insert(), "metal alone blocks internal fitting")
	check(not body.take_off(Front) and not actor.escape.can_untie(Rear), "locked belt cannot be removed")
	body.equip_binding(&"anus")
	check(not body.is_worn(&"anus"), "metal blocks outer wrap")
	body.unlock(Front)
	rules.fit_uniform_piece(body,Alert.INSERT_FITTING)
	rules.fit_uniform_piece(body,B.WAND)
	rules.fit_uniform_piece(body,B.BEADS)
	check(body.binding_at(Rear).has_lock and body.is_worn(B.WAND) and body.is_worn(B.INSERT) and body.egg_slots().size() == 1, "custody refits and locks")
	check(panel.wand.texture and not panel.insert_layer.texture and panel.wand.get_index() > panel.chastity_belt.get_index(), "external stays above plate")
	body.set_sensitivity(B.WAND,3)
	var reduced: float = body.vibration_gain(5.0,B.WAND)
	var internal: float = body.vibration_gain(5.0,B.INSERT)
	var snapshot = body.inspection_snapshot()
	check(body.unlock(Front) and body.take_off(Rear), "remove at other site")
	check(is_equal_approx(body.vibration_gain(5.0,B.WAND),2*reduced) and body.vibration_gain(5.0,B.INSERT) == internal, "only external motor halved")
	body.restore_missing(snapshot)
	check(body.binding_at(Front).has_lock and body.binding_at(Front)==body.binding_at(Rear), "inspection restores shared belt")
	var legacy := {"actor":{"wear":{&"vagina_outer":{"kind":B.Kind.CHASTITY_BELT}}}}
	State.Slots._upgrade_trial_belt(legacy)
	check(legacy.actor.wear.has(Front) and not legacy.actor.wear.has(&"vagina_outer"), "upgrade old trial belt")
	unload_current_scene()
	await create_timer(0.3).timeout
	print("CHASTITY ",checks," checks ",errors," errors")
	quit(int(errors>0))
