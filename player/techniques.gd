extends RefCounted

const Height := preload("res://items/item.gd").Height
enum Move { PUNCH, KICK }

signal strike(move: Move, direction: Vector2, reach: float, heights: int, damage: int)
signal contact(move: Move)
const PUNCH_DAMAGE := 6
const KICK_DAMAGE := 8
const STRENGTH_PER_DAMAGE := 4
const PUNCH_DRAIN := 8.0
const KICK_COST := 10.0
const PUNCH_INTERVAL := 0.4
const KICK_INTERVAL := 1.8
const PRESS_WINDOW := 0.14
const AFTERGLOW_INTERVAL_FACTOR := 1.5
const WAVE_COOLDOWN := 2.0
const WAVE_MANA := 5.0
const WAVE_REACH := 150.0
const WAVE_WINDUP := 0.12
const PUSH_DISTANCE := 12.0
const PUNCH_REACH := 20.0
const KICK_REACH := 26.0
const REACH_BY_GRADE := [1.0, 0.85, 0.70, 0.55]

var actor: CharacterBody2D
var punch_held := false:
	set(value):
		if value and not punch_held:
			kick_requested = false
			_punch_requested = true
			_press_left = PRESS_WINDOW
		punch_held = value
var _punch_requested := false
var _press_left := 0.0
var kick_requested := false:
	set(value):
		if value:
			_punch_requested = false
			_press_left = PRESS_WINDOW
		kick_requested = value
var ranged := false
var empowered := false
var wave_left := 0.0
var wave_rank: int:
	get: return actor.build.skill(&"wave")
var ranged_wave: bool:
	get: return wave_rank > 0 and ranged
var strong_wave: bool:
	get: return wave_rank >= 3 and empowered
var swing_ranged := false
var swing_strong := false
var punch_left := 0.0
var kick_left := 0.0
var kick_duration := 0.0
var spent_this_tick := false
var swing := Move.PUNCH
var swing_left := 0.0
var swing_angle := 0.0
var swing_reach := 0.0
var contact_point := Vector2.INF
var hand_side := 1.0

func _init(player: CharacterBody2D) -> void:
	actor = player

func allowed(move: Move) -> bool:
	if actor.posture == actor.Posture.SUPINE:
		return false
	if move == Move.PUNCH:
		return actor.posture == actor.Posture.STANDING and actor.body.arm_grade <= 1 and not actor.body.hands_bound
	return actor.posture == actor.Posture.SITTING or (actor.body.leg_impairment <= 1 and not actor.body.feet_bound)

func ready_for(move: Move, early_by := 0.0) -> bool:
	if not allowed(move) or actor.locked or actor.exhausted or actor.posture_target >= 0:
		return false
	if actor.step.active and early_by <= 0.0:
		return false
	if actor.windup_elapsed > 0.0 or actor.escape.target or actor.transfer_destination >= 0:
		return false
	if actor.inventory.handle_slot >= 0 or (actor.bed and actor.bed.transferring):
		return false
	if move == Move.PUNCH and ((ranged_wave and wave_left > early_by) or (strong_wave and actor.mana < WAVE_MANA)):
		return false
	return actor.stamina_budget() >= PUNCH_DRAIN * punch_interval() if move == Move.PUNCH else (kick_left <= early_by and actor.stamina_budget() >= KICK_COST)

func accepts_press(move: Move) -> bool:
	return ready_for(move, PRESS_WINDOW)

func pending(move: Move) -> bool:
	return kick_requested if move == Move.KICK else _punch_requested

func punch_recovery() -> float:
	var remaining := maxf(punch_left, swing_left if swing == Move.KICK else 0.0)
	return maxf(remaining, wave_left) if ranged_wave else remaining

func punch_interval() -> float:
	return PUNCH_INTERVAL * _interval_factor() * (1.5 if actor.body.arm_grade == 1 else 1.0)

func kick_interval() -> float:
	var base: float = actor.skill_cooldown(KICK_INTERVAL) * _interval_factor()
	if actor.posture == actor.Posture.SITTING:
		var grade: int = actor.body.movement_penalty(false)
		return base * (1.5 + 0.5 * grade)
	return base * (1.5 if actor.body.leg_impairment == 1 else 1.0)

func _interval_factor() -> float:
	return AFTERGLOW_INTERVAL_FACTOR if actor.pleasure.after_left > 0.0 else 1.0

func cancel_input() -> void:
	punch_held = false
	_punch_requested = false
	kick_requested = false
	_press_left = 0.0

func advance(delta: float, can_act: bool) -> void:
	wave_left = maxf(0.0, wave_left - delta)
	punch_left = maxf(0.0, punch_left - delta)
	spent_this_tick = punch_left > 0.000001
	kick_left = maxf(0.0, kick_left - delta)
	if swing_left > 0.0:
		swing_left = maxf(0.0, swing_left - delta)
		actor.marker.queue_redraw()
	if not can_act:
		_punch_requested = false
		kick_requested = false
		return
	# A tap can span a landing and recovery, but the two waits share a single window.
	if kick_requested or _punch_requested:
		var move := Move.KICK if kick_requested else Move.PUNCH
		if _press_left <= 0.0 or not ready_for(move, _press_left) or (move == Move.PUNCH and punch_recovery() > _press_left):
			kick_requested = false
			_punch_requested = false
		_press_left -= delta
	if actor.step.active:
		return
	if kick_requested and kick_left <= 0.0:
		kick_requested = false
		var falls: bool = actor.posture == actor.Posture.SITTING and actor.body.fully_bound
		var landing := Transform2D.IDENTITY
		if falls:
			landing = actor.landing_pose(actor.Posture.SUPINE)
			if landing.origin == Vector2.INF:
				return
		actor.voluntary_action.emit()
		kick_duration = kick_interval()
		kick_left = kick_duration
		actor.spend_stamina(KICK_COST)
		spent_this_tick = true
		if not actor.locked:
			_strike(Move.KICK)
			if falls:
				actor.marker.global_rotation = landing.get_rotation()
				actor.apply_fitted_posture(actor.Posture.SUPINE, landing.origin)
		return
	if not punch_held and not _punch_requested:
		return
	if punch_recovery() > 0.000001 or not ready_for(Move.PUNCH):
		return
	_punch_requested = false
	actor.voluntary_action.emit()
	punch_left = punch_interval()
	actor.spend_stamina(PUNCH_DRAIN * punch_left)
	spent_this_tick = true
	if not actor.locked:
		hand_side = -hand_side
		_strike(Move.PUNCH)

func attack_reach(move: Move) -> float:
	if move == Move.PUNCH:
		return PUNCH_REACH * REACH_BY_GRADE[actor.body.arm_grade]
	var grade: int = actor.body.movement_penalty(false)
	var posture_factor := 0.5 if actor.posture == actor.Posture.SITTING else 1.0
	return KICK_REACH * REACH_BY_GRADE[grade] * posture_factor

func _strike(move: Move) -> void:
	swing = move
	contact_point = Vector2.INF
	swing_ranged = move == Move.PUNCH and ranged_wave
	swing_strong = move == Move.PUNCH and strong_wave
	if swing_ranged: wave_left = actor.skill_cooldown(WAVE_COOLDOWN)
	if swing_strong: actor.mana -= WAVE_MANA
	swing_left = swing_seconds()
	swing_angle = actor.marker.global_rotation
	swing_reach = attack_reach(move)
	var damage := PUNCH_DAMAGE
	if move == Move.KICK:
		damage = 0 if actor.posture == actor.Posture.SITTING else KICK_DAMAGE
	if damage > 0:
		damage += floori(float(actor.strength + actor.focus_strength) / STRENGTH_PER_DAMAGE)
	if swing_strong: damage = roundi(damage * 1.5)
	if actor.pleasure.after_left > 0.0:
		damage = roundi(damage * 0.5)
	var heights: int = actor.supported_heights(Height.LOW | Height.MEDIUM)
	strike.emit(move, Vector2.UP.rotated(swing_angle), swing_reach, heights, damage)
	actor.marker.queue_redraw()

func swing_seconds() -> float:
	if swing_ranged: return 0.30
	return 0.18 if swing == Move.PUNCH else 0.26

func confirm_hit(at: Vector2) -> void:
	contact_point = at
	contact.emit(swing)

func draw_contact(marker: Node2D) -> void:
	if swing_left <= 0.0 or not contact_point.is_finite(): return
	var t := (swing_seconds() - swing_left) / (0.16 if swing == Move.KICK else 0.12)
	if t >= 1.0: return
	var radius := 9.0 if swing == Move.KICK else 6.5
	var tint := Color("#94fff2") if swing == Move.KICK else Color("#ffce7e")
	marker.draw_set_transform(marker.to_local(contact_point), swing_angle - marker.global_rotation)
	for i in [-2, -1, 1, 2]:
		var ray := Vector2.UP.rotated(i * 0.76) * radius
		marker.draw_line(ray * (0.15 + t), ray * (0.75 + t * 0.5), Color(tint, 1.0 - t), 1.15 - 0.75 * t, true)
	const Style := preload("res://factory/interface_finish.gd")
	Style.spark(marker, Vector2.ZERO, radius * (1.0 - t), tint)
	Style.spark(marker, Vector2.ZERO, radius * 0.62 * (1.0 - t), Color.WHITE)

func draw_swing(marker: Node2D) -> void:
	if swing_left <= 0.0:
		return
	var punch := swing == Move.PUNCH
	var phase := 1.0 - swing_left / swing_seconds()
	var extension := sin(PI * pow(phase, 0.7))
	marker.draw_set_transform(Vector2.ZERO, swing_angle - marker.global_rotation)
	if swing_ranged:
		var push := smoothstep(0.22,0.55,phase)
		for side in [-1,1]:
			var palm := Vector2(side * (4.0 - push),-6.0 - 6.0 * push)
			var arm := Vector2(5.0 * side,0.0)
			marker.draw_line(arm,palm,Color("#142544"),3.8,true)
			marker.draw_line(arm,palm,Color("#86ddff"),2.6,true)
			marker.draw_circle(palm,1.8,Color("#e0ffff"))
		return
	var base := Vector2(3.8 * hand_side if punch else 1.5, -4.2)
	var tip := Vector2(base.x * (1.0 - extension), -6.6 - (swing_reach - 6.6) * extension)
	var ink := Color("#192632")
	var color := Color("#ffe1ac") if punch else Color("#9de1dc")
	var width := 2.5 if punch else 3.5
	marker.draw_line(base, tip, ink, width + 1.2, true)
	marker.draw_line(base, tip, color, width, true)
	if punch:
		if wave_rank:
			marker.draw_arc(tip, (8.0 if swing_strong else 5.0)*extension,-2.9,-0.24,16,Color("#8aefff"),1.2,true)
		marker.draw_circle(tip, 2.4, ink, true, -1, true)
		marker.draw_circle(tip, 1.8, color, true, -1, true)
	else:
		marker.draw_line(tip - Vector2(1,0), tip + Vector2(2.8,-0.8), color, 3.8, true)
