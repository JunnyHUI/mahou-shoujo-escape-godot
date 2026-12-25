extends Node2D

const Patrol := preload("res://factory/patrol.gd")
const Turret := preload("res://factory/restraint_turret.gd")
const LIFETIME := 0.68
const HEARING_RANGE := 120.0

class Pulse:
	var source: Patrol
	var origin: Vector2
	var action: bool
	var age := 0.0

	func strength_at(listener: Vector2) -> float:
		return 1.0 - smoothstep(0.0, HEARING_RANGE, origin.distance_to(listener))

var pulses: Array[Pulse] = []
var locks: Array[Turret] = []
var _listener: Vector2

func _ready() -> void:
	# Draw over both sight masks without revealing the enemy sprite or its sight cone.
	z_as_relative = false
	z_index = 8

func advance(enemies: Array, listener: Vector2, view: Rect2, delta: float) -> void:
	_listener = listener
	var clearing := not pulses.is_empty() or not locks.is_empty()
	locks.clear()
	for i in range(pulses.size()-1, -1, -1):
		var pulse := pulses[i]
		pulse.age += delta
		if pulse.age >= LIFETIME or not is_instance_valid(pulse.source) or not _hidden(pulse.source):
			pulses.remove_at(i)
	for unit: Patrol in enemies:
		if unit is Turret and unit.is_locked():
			locks.append(unit)
		var at := unit.global_position
		var travel := at.distance_squared_to(unit.echo_previous)
		unit.echo_previous = at
		var action := unit.echo_action
		unit.echo_action = false
		unit.echo_wait = maxf(0.0, unit.echo_wait - delta)
		# Ignore spawn, relocation and attempts to walk against an obstacle.
		if not action and (unit.echo_wait > 0.0 or travel < 0.0001 or travel > 64.0):
			continue
		if not _hidden(unit) or not view.has_point(at) or at.distance_squared_to(listener) >= HEARING_RANGE * HEARING_RANGE:
			continue
		unit.echo_wait = 1.25 + 0.11 * (unit.get_index() % 5)
		_emit_pulse(unit, at, action)
	if clearing or not pulses.is_empty() or not locks.is_empty():
		queue_redraw()

func _hidden(unit: Patrol) -> bool:
	return not unit.visible and unit.health > 0 and unit.down_left <= 0.0 and not unit.is_queued_for_deletion()

func _emit_pulse(unit: Patrol, at: Vector2, action: bool) -> void:
	for other in pulses:
		if other.source == unit or other.origin.distance_squared_to(at) < 400.0:
			if action and not other.action:
				other.source = unit
				other.origin = at
				other.action = true
				other.age = 0.0
			return
	var pulse := Pulse.new()
	pulse.source = unit
	pulse.origin = at
	pulse.action = action
	pulses.append(pulse)

func _draw() -> void:
	for pulse in pulses:
		_draw_pulse(pulse)
	for gun in locks:
		var muzzle := to_local(gun.global_position)
		var target := to_local(gun.last_seen)
		var red := Color("#ff544a")
		var closing := gun.warning_left / Turret.WARNING
		var radius := 8.5 + 7.5 * closing
		var edge := target.move_toward(muzzle, radius)
		if gun.visible:
			muzzle = muzzle.move_toward(edge, 14.0)
		if muzzle != edge:
			if gun.firing:
				draw_dashed_line(muzzle,edge,Color(red,.68),.65,3.5,false,true)
			else:
				draw_line(muzzle,edge,Color("#ff403a42"),2.7,true)
				draw_line(muzzle,edge,red,.65,true)
		# Leave the target center clear. The ticks contract in time with each shot.
		var gap := 3.*gun.attack_wait/Turret.INTERVAL if gun.firing else 0.
		for i in 4:
			var a := PI*.5*i + PI*.25 + closing*.7
			draw_arc(target,radius,a-.42,a+.42,8,Color("#431e31"),1.9,true)
			draw_arc(target,radius,a-.42,a+.42,8,red,1.1,true)
			var ray := Vector2.from_angle(a)
			var at := target+ray*(radius+gap)
			draw_line(at,at+ray*2.5,Color("#ffdfaa"),.95,true)

func _draw_pulse(pulse: Pulse) -> void:
	var center := to_local(pulse.origin.snappedf(6.0))
	var t := pulse.age / LIFETIME
	var alpha := smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.32, 1.0, t))
	alpha *= pulse.strength_at(_listener)
	var ink := Color("#ffcb85") if pulse.action else Color("#a8dbff")
	var radius := 6.0 + (12.0 if pulse.action else 9.0) * (1.0 - (1.0-t)*(1.0-t))
	for side in [0.0, PI]:
		for band in 2:
			var r := radius - 2.5 * band
			var arc := 0.58 + 0.18 * band
			draw_arc(center, r, side-arc, side+arc, 16, Color(ink, alpha * (0.45 + 0.38 * band)), 0.55, true)
	for i in range(-2, 3):
		var mid := center + Vector2(i * 1.25, 0.0)
		var h := (3.2 - absi(i)) * (0.75 + 0.25 * sin(t * TAU * 2.0 + i))
		var bar := Vector2(0, h)
		draw_line(mid-bar, mid+bar, Color(ink, alpha * 0.9), 0.7, true)
