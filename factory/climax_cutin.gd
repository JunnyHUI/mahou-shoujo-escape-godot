extends Control

const Pleasure := preload("res://player/pleasure.gd")
const Body := preload("res://player/body_parts.gd")
const Playfield := preload("res://factory/playfield.gd")
const DisplayFont := preload("res://factory/art/fonts/display.otf")
const Clip := preload("res://factory/art/qte/recline_motion.res")
var Atlas: Texture2D:
	get: return preload("res://factory/display_options.gd").fabric("res://factory/art/qte/recline_atlas.webp")
const RopeClip := preload("res://factory/art/qte/rope_climax_motion.res")
var RopeAtlas: Texture2D:
	get: return preload("res://factory/display_options.gd").fabric("res://factory/art/qte/rope_climax_atlas.png")
var figure := preload("res://factory/portrait_motion.gd").new()
var lettering := Label.new()
var meter: Pleasure
var stage := Rect2()
var card := Rect2()
var progress := 0.0

func _init(source: Pleasure) -> void:
	meter = source
	name = "ClimaxCutin"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(figure)
	add_child(lettering)
	lettering.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lettering.add_theme_font_override("font", DisplayFont)
	lettering.add_theme_color_override("font_color", Color("#fff4ef"))
	lettering.add_theme_color_override("font_outline_color", Color("#782854"))
	lettering.add_theme_color_override("font_shadow_color", Color("#d86c92"))
	lettering.add_theme_constant_override("outline_size", 6)
	lettering.add_theme_constant_override("shadow_offset_x", 2)
	lettering.add_theme_constant_override("shadow_offset_y", 4)
	lettering.add_theme_constant_override("shadow_outline_size", 5)
	lettering.rotation = -0.09
	resized.connect(_layout)
	meter.changed.connect(_sync)

func present(words: String, body: Body) -> void:
	var rope := body.primary_family == Body.Binding.Family.ROPE
	var clip := RopeClip if rope else Clip
	if figure.mesh != clip:
		figure.set_clip(clip, RopeAtlas if rope else Atlas)
	lettering.text = words
	show()
	_layout()

func _layout() -> void:
	if not visible: return
	stage = Playfield.rect(size)
	stage.size.y -= 96.0
	var area := stage.grow(-roundf(stage.size.y * 0.045))
	if figure.mesh == RopeClip:
		area = area.grow_side(SIDE_TOP, -32.0)
	figure.fit(area)
	card = Rect2(figure.position, figure.canvas_size * figure.scale)
	var points := clampi(roundi(card.size.x * 0.069), 18, 60)
	lettering.add_theme_font_size_override("font_size", points)
	lettering.reset_size()
	_sync()

func _sync() -> void:
	if not visible: return
	if meter.lock_left <= 0.0:
		hide()
		return
	progress = clampf(1.0 - meter.lock_left / meter.lock_duration, 0.0, 1.0)
	# The rope motion has a single recovery. Stretch it across the entire lock.
	var phase := progress
	if figure.mesh != RopeClip:
		var cycles := maxi(1, roundi(meter.lock_duration * figure.fps / figure.last_frame))
		phase = fposmod(progress * cycles, 1.0)
	figure.seek(phase * figure.last_frame)
	var elapsed := meter.lock_duration - meter.lock_left
	modulate.a = smoothstep(0.0, 0.12, elapsed) * smoothstep(0.0, 0.18, meter.lock_left)
	var entrance := smoothstep(0.08, 0.36, elapsed)
	lettering.modulate.a = entrance
	lettering.scale = Vector2.ONE * (1.0 + 0.13 * sin(entrance * PI))
	var anchor := Vector2(0.05, 0.78) if figure.mesh == RopeClip else Vector2(0.07, 0.18)
	lettering.position = (card.position + card.size * anchor + Vector2(0.0, 8.0 * (1.0 - entrance))).round()
	queue_redraw()

func _draw() -> void:
	draw_rect(stage, Color("#211a2b52"))
	var track := Rect2(Vector2(card.get_center().x - card.size.x * 0.25, card.end.y + 4.0), Vector2(card.size.x * 0.5, 5.0))
	draw_rect(track, Color("#654358"))
	track.size.x *= progress
	draw_rect(track, Color("#ffb4cc"))
