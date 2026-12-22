extends Node2D

const Actor := preload("res://player/player.gd")
const Spell := Actor.Spell
const Effect := Spell.Effect
const Openable := preload("res://factory/openable.gd")
const ManaSpring := preload("res://factory/mana_spring.gd")
enum Cue { TRANSFER = -4, REVEALED, DEPLETED, FIZZLE }
const WARNING_SECONDS := 3
const TINT := {
	Effect.PERCEPTION: Color("#a6ebff"), Effect.UNLOCK: Color("#ffda8a"),
	Effect.BOLT: Color("#c7a6ff"), Effect.MUSCLE: Color("#ffb68e"),
	Effect.DECOY: Color("#a7c8ff"), Effect.INVISIBLE: Color("#9fdcff"),
	Effect.CALM: Color("#8ce8f7"), Effect.BURST: Color("#bc95ff"),
	Effect.BLADE: Color("#d9caff"), Effect.TELEPORT: Color("#a2f7ef")
}

class Flash:
	var origin: Vector2
	var effect: int
	var travel: Vector2
	var radius: float
	var age := 0.0
	var duration := 0.6

var actor: Actor
var fixture: Openable
var spring: ManaSpring
var flashes: Array[Flash] = []

func bind(caster: Actor) -> void:
	actor = caster
	z_index = 4
	actor.spell_cast.connect(_on_cast)
	actor.visibility_spell_changed.connect(_on_visibility)
	set_process(false)

func set_spring(next: ManaSpring) -> void:
	if spring and spring.remaining == 0.0:
		flash(Cue.DEPLETED, spring.global_position)
	spring = next
	set_process(true)
	queue_redraw()

func _on_visibility(active: bool) -> void:
	if active:
		set_process(true)
	else:
		flash(Cue.REVEALED, actor.global_position)

func sync_cast() -> void:
	fixture = actor.casting_fixture() as Openable
	set_process(true)
	queue_redraw()

func _on_cast(spell: Spell, result: Spell.Result, _method: Spell.Method) -> void:
	if result == Spell.Result.STARTED:
		sync_cast()
		return
	if result == Spell.Result.FAILED:
		flash(Cue.FIZZLE, actor.global_position)
	elif result == Spell.Result.SUCCESS and spell.effect not in [Effect.BOLT, Effect.BURST]:
		var point := actor.global_position
		if spell.effect == Effect.UNLOCK and is_instance_valid(fixture):
			point = fixture.handle_toward(point)
		flash(spell.effect, point)

func flash(effect: int, point: Vector2, radius := 0.0) -> Flash:
	var f := Flash.new()
	f.origin = to_local(point)
	f.effect = effect
	f.radius = radius
	if effect == Effect.BURST: f.duration = 0.48
	if effect == Cue.FIZZLE: f.duration = 0.28
	if effect in [Cue.DEPLETED, Cue.REVEALED]: f.duration = 0.42
	flashes.append(f)
	set_process(true)
	queue_redraw()
	return f

func transfer(from: Vector2, to: Vector2) -> void:
	var f := flash(Cue.TRANSFER, from)
	f.travel = to_local(to) - f.origin
	f.duration = clampf(0.19 + f.travel.length() / 650.0, 0.20, 0.46)

func _process(delta: float) -> void:
	if flashes.is_empty() and not actor.casting and not spring and actor.invisible_left > WARNING_SECONDS:
		return
	for i in range(flashes.size() - 1, -1, -1):
		var f := flashes[i]
		f.age += delta
		if f.age >= f.duration: flashes.remove_at(i)
	queue_redraw()
	if flashes.is_empty() and not actor.casting and not spring and actor.invisible_left <= 0.0:
		set_process(false)

func _draw() -> void:
	if spring:
		_mana_stream(to_local(spring.global_position), to_local(actor.global_position), spring.phase)
	if actor.invisible_left > 0 and actor.invisible_left <= WARNING_SECONDS:
		draw_set_transform(to_local(actor.global_position))
		_cloak_warning(actor.invisible_left)
	if actor.casting:
		draw_set_transform(to_local(actor.global_position))
		_chant(actor.casting.effect, actor.cast_progress, actor.bolt_charge)
	for f in flashes:
		draw_set_transform(f.origin)
		var t := f.age / f.duration
		match f.effect:
			Cue.TRANSFER: _transfer(f.travel, t)
			Cue.REVEALED, Cue.DEPLETED: _dissolve(t, f.effect == Cue.DEPLETED)
			_: _release(f.effect, t, f.radius)

func _spark(at: Vector2, r: float, tint: Color) -> void:
	var x := Vector2.RIGHT * r * 0.75
	var y := Vector2.DOWN * r
	draw_colored_polygon(PackedVector2Array([at-y, at+x*0.25, at+y, at-x*0.25]), tint)
	draw_colored_polygon(PackedVector2Array([at-x, at-y*0.22, at+x, at+y*0.22]), tint)

func _transfer(travel: Vector2, t: float) -> void:
	var progress := smoothstep(0.0, 0.81, t)
	var lift := minf(10.0, travel.length() * 0.16)
	var head := travel * progress + Vector2.UP * sin(progress * PI) * lift
	var previous := head
	for i in range(1, 9):
		var u := smoothstep(0.0, 0.81, t - 0.023 * i)
		var p := travel * u + Vector2.UP * sin(u * PI) * lift
		var weight := 1.0 - i / 9.0
		draw_line(previous, p, Color(0.67, 0.55, 1.0, weight), 2.0 * weight, true)
		previous = p
	var fade := 1.0 - smoothstep(0.81, 1.0, t)
	draw_circle(head, 3.1, Color(0.58, 0.40, 1.0, fade * 0.44), true, -1, true)
	_spark(head, 3.2 * fade, Color.WHITE)
	if t > 0.72:
		draw_arc(travel, 2.0 + 21.0 * (t - 0.72), 0, TAU, 28, Color(0.85, 0.74, 1.0, fade), 0.8, true)

func _mana_stream(source: Vector2, target: Vector2, phase: float) -> void:
	# Curve around the sprite even when the player stands directly over the wisp.
	var towards := source - target
	var side := towards.normalized() if towards.length_squared() > 1.0 else Vector2.RIGHT
	var end := target + side * 7.0
	var bend := side.orthogonal() * (7.0 + sin(phase * 2.0))
	var control := source.lerp(end, 0.5) + bend
	if towards.length() < 10.0:
		control += side * 10.0
	var ribbon := PackedVector2Array()
	for i in 17:
		var t := i / 16.0
		ribbon.append(source.lerp(control, t).lerp(control.lerp(end, t), t))
	draw_polyline(ribbon, Color("#4778ff62"), 2.5, true)
	draw_polyline(ribbon, Color("#88eaffba"), 0.55, true)
	for i in 3:
		var t := fposmod(phase * (5.0 / TAU) + i / 3.0, 1.0)
		var p := source.lerp(control, t).lerp(control.lerp(end, t), t)
		draw_circle(p, 1.5, Color("#67ccff77"), true, -1, true)
		_spark(p, 1.25 + 0.4 * sin(t * PI), Color("#eeffff"))
	_spark(end, 2.2 + 0.55 * sin(phase * 15.0), Color("#a8fbff"))

func _cloak_warning(seconds: float) -> void:
	# Each shard lasts a second. Keep the facing arrow and the character clear.
	for i in 3:
		var fraction := clampf(seconds - i, 0.0, 1.0)
		if fraction == 0.0: continue
		var p := Vector2(4.4 * (i - 1), -15.5)
		var size := Vector2(1.55, 2.25) * (0.7 + 0.3 * fraction)
		var diamond := PackedVector2Array([p - Vector2(0, size.y), p + Vector2(size.x, 0),
			p + Vector2(0, size.y), p - Vector2(size.x, 0)])
		draw_colored_polygon(diamond, Color("#132538"))
		draw_polyline(PackedVector2Array([diamond[0],diamond[1],diamond[2],diamond[3],diamond[0]]), Color("#94e5ff"), 0.55, true)
		_spark(p, 1.7 * fraction, Color.WHITE)

func _dissolve(t: float, depleted: bool) -> void:
	var fade := 1.0 - smoothstep(0.25, 1.0, t)
	var tint := Color(Color("#9cefff"), fade)
	var radius := 10.0 * (1.0 - t) if depleted else 8.0 + 7.0 * t
	for i in 7:
		var angle := TAU * i / 7.0 + t * 0.9
		var p := Vector2.from_angle(angle) * radius
		draw_arc(Vector2.ZERO, radius, angle - 0.44, angle - 0.1, 8, Color(tint, 0.66 * fade), 0.65, true)
		_spark(p, 1.9 * fade, tint)
	if depleted:
		_spark(Vector2.ZERO, 5.5 * sin(PI * t), Color(Color.WHITE, fade))

func _chant(effect: int, progress: float, charge: float) -> void:
	var tint := Color(TINT[effect], 0.58 + 0.4 * progress)
	var r := 12.0 - progress * 2.0
	var spin := progress * PI + charge * TAU
	for i in 3:
		var a := spin + i * TAU / 3.0
		draw_arc(Vector2.ZERO, r, a, a + 1.34, 20, Color("#24203c99"), 1.0, true)
		draw_arc(Vector2.ZERO, r, a, a + 1.34, 20, tint, 0.48, true)
		_spark(Vector2.from_angle(a + 1.58) * r, 1.0 + progress * 0.6, tint)

func _release(effect: int, t: float, radius: float) -> void:
	var out := 1.0 - pow(1.0 - t, 3.0)
	var alpha := 1.0 - smoothstep(0.30, 1.0, t)
	var tint := Color(TINT.get(effect, Color("#d6abc4")), alpha)
	var core := Color(Color.WHITE, alpha)
	match effect:
		Effect.BURST:
			var front := radius * (1.0 - pow(1.0 - minf(t * 2.3, 1.0), 3.0))
			draw_circle(Vector2.ZERO, front, Color(tint, alpha * 0.10))
			draw_arc(Vector2.ZERO, front, 0, TAU, 96, tint, 1.3, true)
			_spark(Vector2.ZERO, 8.0 * (1.0 - t), Color(tint, alpha * 0.75))
			_spark(Vector2.ZERO, 4.6 * (1.0 - t), core)
			for i in 12:
				var a := TAU * i / 12.0
				var d := Vector2.from_angle(a)
				var p := d * front * (0.92 if i % 2 == 0 else 0.65)
				draw_line(p * (0.45 + out * 0.55), p, Color(tint, alpha * 0.85), 0.65, true)
				draw_arc(Vector2.ZERO, front * 0.88, a + 0.07, a + 0.45, 10, tint, 0.55, true)
				_spark(p, 2.6 * (1.0 - t), core)
		Effect.PERCEPTION:
			draw_arc(Vector2.ZERO, 8.0 + 39.0 * t, 0, TAU, 90, tint, 0.6, true)
			var p := Vector2(0, -13.0 - out * 2.0)
			for side in [-1, 1]:
				draw_polyline(PackedVector2Array([p-Vector2(6,0),p+Vector2(-3,side*2.2),p+Vector2(0,side*3),p+Vector2(3,side*2.2),p+Vector2(6,0)]), tint, 0.7, true)
			draw_circle(p, 1.6, core)
		Effect.UNLOCK:
			var p := Vector2(0, -7.0 - out * 5.0)
			draw_arc(p + Vector2(0, -1.8 - 2.1 * out), 2.3, PI, TAU, 16, tint, 0.9, true)
			draw_line(p + Vector2(-2.3, -4), p, tint, 0.9, true)
			draw_rect(Rect2(p - Vector2(3.6, 1.5), Vector2(7.2, 5)), tint)
			draw_circle(p + Vector2.DOWN, 0.95, Color("#432e61", alpha))
			_spark(p + Vector2(5.0, -4.0), 2.0, core)
		Effect.MUSCLE:
			for i in 2:
				var p := Vector2(0, -7.0 - 9.0 * out - i * 3.2)
				draw_polyline(PackedVector2Array([p+Vector2(-4,2),p,p+Vector2(4,2)]),tint,1.35,true)
		Effect.BLADE:
			for i in 3:
				var p := Vector2((i - 1) * 5, 2 - i * 2)
				var d := Vector2(6, -11)
				var tip := p + d * (2.0 * out - 1.0)
				var edge := d.orthogonal().normalized() * 0.7
				draw_colored_polygon(PackedVector2Array([p-d*(1.0-t),tip-edge,tip+edge]), tint)
				_spark(tip, 1.6, core)
		Effect.CALM:
			for i in 6:
				var a := TAU * i / 6 + out * 0.45
				var p := Vector2.from_angle(a) * (7.0 + out * 5.0)
				draw_arc(p, 3.5 * out, a - 1.95, a + 1.95, 24, tint, 0.6, true)
				_spark(p, 1.5, core)
		Effect.TELEPORT:
			for i in 3:
				var a := TAU * i / 3.0 + out * PI
				var r := 4.0 + 12.0 * out
				draw_arc(Vector2.ZERO, r, a, a + 1.55, 24, tint, 1.0, true)
				draw_arc(Vector2.ZERO, r * 0.78, -a, -a + 1.2, 24, Color(Color("#c6a9ff"), alpha), 0.7, true)
				_spark(Vector2.from_angle(a) * r, 2.7 * alpha, core)
		Effect.INVISIBLE, Effect.DECOY:
			for i in 10:
				var d := Vector2.from_angle(TAU * i / 10.0)
				var p := d * (8 + out * 5) - Vector2.DOWN * (i % 3) * 3 * out
				if effect == Effect.INVISIBLE:
					draw_line(p, p + Vector2.DOWN * 5.0 * (1.0 - t), tint, 0.65, true)
				_spark(p, (1.7 if i % 2 else 2.4) * (1.0 - t), tint)
		_:
			for i in 6:
				var p := Vector2.from_angle(i * TAU / 6.0) * (11.0 - out * 4.0)
				draw_line(p, p * 0.8, tint, 0.65, true)
