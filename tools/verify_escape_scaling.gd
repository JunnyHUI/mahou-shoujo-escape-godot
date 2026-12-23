extends "res://tools/verify_touch.gd"

const Binding = State.Binding
const Balance = preload("res://player/balance_struggle.gd")
const Slip = preload("res://player/slip_practice.gd")
const SITE := &"ankle"

func run() -> void:
	var belt := Binding.new(Binding.Kind.BELT)
	var game := Balance.new(belt, 0, 42)
	check(game.zone_damage() == 1.0, "base zone at zero strength")
	game.set_attributes(5, 0)
	check(game.zone_damage() == 1.25, "strength between tier thresholds")
	game.set_attributes(8, 0)
	check(game.zone_damage() == 2.8 and game.zone_damage(2) == 1.4, "tier and neighbor divisor")
	game.completed = game.total_pairs
	check(game.zone_damage() == 11.2, "final pair scales once")
	belt.set_fit(0.65)
	check(Balance.new(belt, 10, 42).zone_damage() == 7.5, "fitted zone")
	var stroke := 14.0 / 1.35 * 0.65 / 3.0
	check(is_equal_approx(Slip.damage_for(Slip.Grade.CLEAN, belt, 5), stroke * 1.35), "clean stroke scales")
	check(is_equal_approx(Slip.damage_for(Slip.Grade.TIGHTEN, belt, 5), -stroke * 0.5), "miss penalty unchanged")
	check(Slip.damage_for(Slip.Grade.GRAZE, belt, 5) == 0.0, "graze unchanged")
	belt.set_fit(1.2)
	check(belt.slip_damage_factor() == 1.0, "over-tight starts at zero progress")
	belt.set_fit(0.25)
	check(belt.slip_damage_factor() == 1.75, "late bonus")
	belt.set_fit(0.0)
	check(belt.slip_damage_factor() == 2.0, "bonus ceiling")
	var sleeve := Binding.new(Binding.Kind.REINFORCED_ARMBINDER)
	sleeve.reinforcements.append(belt)
	belt.set_fit(0.6)
	sleeve.set_fit(0.2)
	check(sleeve.slip_damage_factor() == 1.4 and sleeve.slip_room() == 0.0, "reinforcement floor")

	change_scene_to_file(load("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	await physics_frame
	var p = current_scene.player
	p.strength = 5
	p.dexterity = 5
	p.stamina = 80.0
	var body = p.body
	body.primary_family = Binding.Family.LEATHER
	body.equip_binding(SITE, Binding.Kind.BELT)
	belt = body.binding_at(SITE)
	check(p.escape.start(SITE, Method.STRUGGLE), "start tight struggle")
	p.escape.balance.zone_scored.emit()
	check(belt.durability == 108.0 - 1.25, "live strength without final hand multiplier")
	p.escape.cancel()
	belt.set_fit(0.65)
	belt.oiled_slips = 3
	check(p.escape.start(SITE, Method.SLIP), "start fitted slip")
	p.escape.slip_round.stroke_resolved.emit(Slip.Grade.CLEAN)
	check(is_equal_approx(35.1 - belt.slip_durability, stroke * 1.35 * 2) and belt.oiled_slips == 2, "oil stacks once")
	var next_factor := 2.0 - belt.slip_durability / 54.0
	var before := belt.slip_durability
	p.escape.slip_round.stroke_resolved.emit(Slip.Grade.CLEAN)
	check(is_equal_approx(before - belt.slip_durability, stroke * next_factor * 2), "recompute progress between strokes")
	p.escape.cancel()
	belt.oiled_slips = 0
	belt.set_fit(0.5)
	var used: float = body.advance_loose_escape(SITE, Method.SLIP, p.struggle_strength_at, p.dexterity_at, 0.8, false, true)
	var remaining := belt.slip_durability
	belt.set_fit(0.5)
	for frame in 48:
		body.advance_loose_escape(SITE, Method.SLIP, p.struggle_strength_at, p.dexterity_at, 1.0/60, false, frame == 0)
	check(used == 0.8 and is_equal_approx(belt.slip_durability, remaining), "frame independent channel")
	belt.set_fit(0.5)
	var start_stamina: float = p.stamina
	check(p.escape.start(SITE, Method.SLIP), "start loose channel")
	p.escape.advance(5.0)
	check(not body.is_worn(SITE), "channel releases target")
	check(is_equal_approx(start_stamina - p.stamina, 3.0 * 1.226626186), "only charge elapsed time")
	body.equip_binding(SITE, Binding.Kind.BELT)
	belt = body.binding_at(SITE)
	belt.set_fit(0.5)
	belt.oiled_slips = 3
	used = body.advance_loose_escape(SITE, Method.SLIP, p.struggle_strength_at, p.dexterity_at, 5.0, true, true)
	check(is_equal_approx(used, 1.226626186 / 2) and belt.oiled_slips == 2, "oiled channel costs one use")
	body.equip_binding(SITE, Binding.Kind.BELT)
	belt = body.binding_at(SITE)
	belt.receive_escape_damage(54.0, Method.STRUGGLE, true)
	body.advance_loose_escape(SITE, Method.STRUGGLE, p.struggle_strength_at, p.dexterity_at, 1.0, false, true)
	check(is_equal_approx(54.0 - belt.durability, 108.0 * (exp(14.0 / 1.35 * 1.25 / 108.0) - 1)), "continuous strength scaling")
	belt.set_fit(1.0)
	belt.receive_escape_damage(53.4, Method.STRUGGLE, true)
	belt.has_lock = true
	game = Balance.new(belt, 5, 42)
	body.resolve_escape(SITE, Method.STRUGGLE, p.struggle_strength_at, p.dexterity_at, game, Slip.Grade.CLEAN)
	check(belt.durability == 54.0 and is_equal_approx(game.result_damage, 0.6), "lock floor still caps damage")
	current_scene.get_node("Overlay/Location/PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("ESCAPE SCALING ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
