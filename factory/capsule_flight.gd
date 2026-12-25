extends Node2D

const Capsule := preload("res://items/shock_capsule.gd")
const FLIGHT := 0.22
const MINT := Color("#86f3de")
var icon: Texture2D
var travel: Vector2
var arc_height: float
var progress := 0.0
var landed := false
var _encounter
var _flight: Tween

func launch(texture: Texture2D, start: Vector2, destination: Vector2, on_land: Callable, elapsed := 0.0) -> void:
	z_index = 6
	icon = texture
	global_position = destination
	travel = destination - start
	arc_height = minf(14.0, travel.length() * 0.28)
	_encounter = get_parent().get_node_or_null("PatrolEncounter")
	var flight := create_tween()
	_flight = flight
	progress = elapsed
	flight.tween_method(_advance, elapsed, 1.0, FLIGHT * (1.0 - elapsed))
	flight.tween_callback(on_land)
	flight.tween_callback(_impact)
	flight.tween_method(_advance, 0.0, 1.0, 0.41)
	flight.tween_callback(queue_free)

func _advance(value: float) -> void:
	if not landed and _encounter and _encounter.iron_unit:
		var start := global_position + travel*(progress-1)
		var end := global_position + travel*(value-1)
		if _encounter.iron_unit.shield_contact(start,end).is_finite():
			_flight.kill()
			queue_free()
			return
	progress = value
	queue_redraw()

func _impact() -> void:
	landed = true
	_advance(0.0)

func _point(t: float) -> Vector2:
	return travel * (t - 1.0) + Vector2.UP * (4.0 * t * (1.0 - t) * arc_height)

func _draw() -> void:
	var t := progress
	if not landed:
		var floor_at := travel * (t - 1.0)
		draw_set_transform(floor_at, 0, Vector2(1,0.4))
		draw_circle(Vector2.ZERO, 3.6, Color("#13243a86"), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		for i in 5:
			var u := t - i * 0.052
			if u <= 0.0: break
			draw_line(_point(u), _point(maxf(0.0, u-0.052)), Color(MINT, 0.7 - 0.13*i), 1.5 - i*0.24, true)
		draw_circle(_point(t),5.4,Color(MINT,.22))
		draw_set_transform(_point(t), t * TAU * signf(travel.x))
		draw_texture_rect(icon, Rect2(-4.2,-4.2,8.4,8.4), false)
		return
	var radius := Capsule.RADIUS * lerpf(0.25, 1.0, minf(1.0, t * 0.41 / 0.18))
	var fade := 1.0 - smoothstep(0.44, 1.0, t)
	draw_circle(Vector2.ZERO, radius, Color(MINT, 0.09 * fade))
	draw_arc(Vector2.ZERO,radius-2.,0,TAU,80,Color(MINT,.22*fade),4.,true)
	for i in 8:
		var d := Vector2.from_angle(TAU*i/8.+.18)
		var r := radius*(.64+.12*(i%3))
		var kink := d.orthogonal()*(2.2*fade if i%2 else -2.2*fade)
		var path := PackedVector2Array([d*r*.32,d*r*.56+kink,d*r*.72-kink,d*r])
		draw_polyline(path,Color("#b2fff4",fade*.86),.75,true)
		draw_circle(d*r,1.2*fade,Color.WHITE)
	draw_arc(Vector2.ZERO, radius, 0, TAU, 80, Color(MINT, fade), 1.0, true)
	for i in 12:
		var a := i * TAU / 12.0
		draw_arc(Vector2.ZERO, radius - 2.0, a + 0.08, a + 0.36, 9, Color(0.86,1.0,0.98,fade), 0.6, true)
		var ray := Vector2.from_angle(a)
		var tip := ray * radius * (0.82 if i % 2 else 0.57)
		draw_line(tip * (0.45 + 0.55*t), tip, Color(MINT, fade * (1.0 - t)), 0.8, true)
	draw_circle(Vector2.ZERO, 4.2 * (1.0 - t), Color(Color.WHITE, fade * (1.0 - t)), true, -1, true)
