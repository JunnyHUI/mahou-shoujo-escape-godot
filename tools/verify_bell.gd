extends "res://tools/verify_touch.gd"

const Alert := preload("res://factory/alert_rules.gd")
const Kind := State.Binding.Kind
const Actor := preload("res://player/player.gd")
const Cue := Actor.NoiseCue
const Left := Actor.Inventory.Slot.LEFT_HAND

func run() -> void:
	change_scene_to_file(preload("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	var bar = hud.get_node("InventoryBar")
	var panel = hud.console.portrait
	var p = current_scene.player
	var b = p.body
	var inv = p.inventory
	var rules := Alert.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 719
	for alert in [20,40,70]:
		rules.value = alert
		var count := 0
		for i in 24:
			check(rules._equip_ring(b,rng) == &"nipples","ring equip")
			var ring = b.bell_ring()
			if ring:
				count += 1
				check(ring.level == rules.tier + 1,"bell level")
				check(is_equal_approx(b.active_gear[ring].base_pleasure,0.3 if alert == 40 else 0.5),"pull")
			b._remove_binding(&"nipples")
		check(count == 0 if alert == 20 else count > 0 and count < 24,"random pool")
	var cues := []
	p.noise_made.connect(func(cue,_pos): cues.append(cue))
	p.bells.walk(50.0,false,1.0)
	check(cues.is_empty(),"unequipped")
	b.equip_binding(&"nipples",Kind.BELL_RING)
	await process_frame
	check(panel.rings.texture == panel.BellArt,"portrait")
	p.bells.walk(50.0,false,1.0)
	check(cues == [Cue.BELL_SMALL,Cue.BELL_SMALL,Cue.BELL_SMALL],"three steps")
	check(panel.bell_speed != 0,"swing")
	cues.clear()
	p.action_reported.emit("",&"hop")
	p.techniques.strike.emit(Actor.Techniques.Move.KICK,Vector2.RIGHT,1.0,1,1)
	b.struggle_tension.emit(b.bell_ring(),false)
	b.struggle_tension.emit(b.bell_ring(),true)
	b.slip_motion.emit()
	check(cues == [Cue.BELL_SMALL,Cue.BELL_LARGE,Cue.BELL_MEDIUM,Cue.BELL_SMALL],"no cooldown")
	inv.select(Left)
	bar.caption.pressed.emit()
	check(p.bells.hand == Left and not inv.has_room(Left),"hold")
	check(not p.bells.ring(2),"silent")
	var data = State._actor(p)
	p.bells.release()
	p.bells.restore(data.get("bell_hand",-1))
	check(p.bells.hand == Left,"restore")
	check(inv.hold_handle(Left) and p.bells.hand == -1,"release for handle")
	inv.release_handle()
	p.bells.toggle(Left)
	b._remove_binding(&"nipples")
	check(p.bells.hand == -1,"release on removal")
	b.equip_binding(&"nipples",Kind.BELL_RING,false,false,false,true,1.2,3)
	cues.clear()
	for i in 3: p.bells.ring(i)
	check(cues == [Cue.BELL_MEDIUM,Cue.BELL_LARGE,Cue.BELL_LARGE],"level four")
	print("BELL ",checks," checks ",errors," errors")
	quit(int(errors > 0))

