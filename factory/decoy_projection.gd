extends Node2D

const ART := preload("res://pixel_top/decoy.svg")
const DURATION := 90.0
const ICE := Color("#9eeaff")
const LILAC := Color("#cdc0ff")
var duration := DURATION
var selected := false
var remaining := DURATION
var overlap := false

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func update_projection(seconds: float, player_position: Vector2) -> void:
	remaining = seconds
	overlap = global_position.distance_squared_to(player_position) < 12.0 * 12.0
	queue_redraw()

func _draw() -> void:
	var t := duration - remaining
	var intro := smoothstep(0.0, 0.32, t)
	var fade := smoothstep(0.0, 0.55, remaining)
	var opacity := (0.18 if overlap and not selected else 0.96) * intro * fade
	if selected:
		draw_arc(Vector2.ZERO,11,0,TAU,40,ICE,0.9,true)
		var tip := Vector2(0,-15+sin(t*5)*0.7)
		draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-3,-3.5),tip+Vector2(3,-3.5)]),ICE)
	var ink := Color(ICE, opacity)
	var base := Vector2(0, 5)
	draw_set_transform(base, 0, Vector2(1, 0.4))
	draw_circle(Vector2.ZERO, 9.0, Color(Color("#27204c"), opacity * 0.55))
	draw_arc(Vector2.ZERO, 7.4, 0, TAU, 44, Color(LILAC, opacity * 0.75), 0.65, true)
	for i in 4:
		var angle := t * 0.65 + i * PI * 0.5
		draw_arc(Vector2.ZERO, 9.0, angle, angle + 1.15, 16, Color(ICE, fade), 0.7, true)
		draw_circle(Vector2.from_angle(angle + 1.35) * 9.0, 0.88, Color(LILAC, fade))
	draw_set_transform(Vector2.ZERO)
	var lift := -3.0 + sin(t * 2.6) * 0.65 + (1.0 - intro) * 4.0
	draw_texture_rect(ART, Rect2(-7.5, lift - 8.75, 15, 17.5), false, Color(Color.WHITE, opacity))
	if intro < 1.0 or remaining < 3.0:
		var scan := intro if intro < 1.0 else fposmod(remaining, 1.0)
		var y := lift + 8.75 - scan * 17.5
		var band := sin(scan * PI) * opacity
		var rgb := ICE if intro < 1.0 else Color("#ffc784")
		draw_line(Vector2(-7, y), Vector2(7, y), Color(rgb, band), 0.9, true)
		for side in [-1, 1]:
			var edge := Vector2(side * 7, y)
			draw_line(edge - Vector2(0, 1.4), edge + Vector2(0, 1.4), Color(rgb, band), 1.2, true)
	for i in 6:
		var phase := fposmod(t * 0.62 + i * 0.38, 1.0)
		var at := Vector2((7.0 + 2.2 * sin(t + i)) * (-1 if i % 2 else 1), 5.0 - phase * 15.5)
		var size := sin(phase * PI) * 0.8
		draw_line(at - Vector2.UP * size, at + Vector2.UP * size, ink, 0.45)
		draw_line(at - Vector2.RIGHT * size, at + Vector2.RIGHT * size, ink, 0.45)
	# This gauge stays level while the projection floats.
	var fill := maxf(0.32, 18.0 * remaining / duration)
	draw_rect(Rect2(-9.5, -16, 19, 2.4), Color("#191630eb"))
	draw_rect(Rect2(-9, -15.5, fill, 1.4), Color("#ffc784") if remaining <= 10.0 else ICE)
	for x in [-3, 3]:
		draw_rect(Rect2(x - 0.16, -15.5, 0.32, 1.4), Color("#191630aa"))
