extends Control

const Pleasure := preload("res://player/pleasure.gd")
const Actor := preload("res://player/player.gd")
const Device := preload("res://factory/input_device.gd")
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
var actor: Actor
var device: Device
var prompt := Control.new()
var frame := preload("res://factory/interface_finish.gd").box(Color("#141a30f5"), Color("#817197"), 0, 0, 10)
var stage := Rect2()
var card := Rect2()
var progress := 0.0

func _init(player: Actor, input_device: Device) -> void:
	actor = player
	meter = actor.pleasure
	device = input_device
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
	get_parent().console.spell_dock.item_rect_changed.connect(_layout)
	meter.changed.connect(_sync)
	add_child(prompt)
	prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt.draw.connect(_draw_prompt)
	device.changed.connect(prompt.queue_redraw)
	set_process_input(false)

func present(words: String) -> void:
	if not visible and meter.lock_left > 0.0: _begin()
	lettering.text = words
	lettering.reset_size()
	_sync()

func _begin() -> void:
	var rope := actor.body.primary_family == Actor.Body.Binding.Family.ROPE
	var clip := RopeClip if rope else Clip
	if figure.mesh != clip:
		figure.set_clip(clip, RopeAtlas if rope else Atlas)
	lettering.text = ""
	show()
	_layout()

func _layout() -> void:
	if not visible: return
	stage = Playfield.rect(size)
	var spells: Control = get_parent().console.spell_dock
	if spells.position.y > 0.0: stage.size.y = minf(stage.size.y, spells.position.y)
	stage.size.y -= 96.0
	prompt.size = Vector2(minf(460.0, stage.size.x - 32.0), 76.0)
	prompt.position = Vector2(stage.get_center().x - prompt.size.x * 0.5, stage.end.y + 6.0).round()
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
	if meter.lock_left <= 0.0 or meter.voice == Pleasure.Voice.IDLE:
		hide()
		set_process_input(false)
		return
	if not visible:
		_begin()
		return
	var waiting := meter.voice == Pleasure.Voice.WAITING
	set_process_input(waiting)
	prompt.visible = waiting or meter.voice_elapsed < meter.voice_stop + 1.0
	if prompt.visible: prompt.queue_redraw()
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

func _input(event: InputEvent) -> void:
	if actor.menu_paused or get_tree().paused or not event.is_pressed() or event.is_echo(): return
	if event is InputEventKey:
		if event.keycode != KEY_SPACE: return
	elif event is InputEventJoypadButton:
		if event.button_index != JOY_BUTTON_A: return
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_LEFT: return
		var at := get_global_transform_with_canvas().affine_inverse() * Vector2(event.position)
		if not prompt.get_rect().has_point(at) and not stage.grow_side(SIDE_TOP, -Playfield.HEADER).has_point(at): return
	else:
		return
	get_viewport().set_input_as_handled()
	# Ignore the press that caused the interruption while the prompt fades in.
	if meter.voice_elapsed >= 0.12: meter.try_quiet()

func _draw_prompt() -> void:
	var width := prompt.size.x
	var font := get_theme_default_font()
	var mint := Color("#84f4d9")
	var rose := Color("#ffa6c9")
	prompt.draw_style_box(frame, Rect2(Vector2.ZERO, prompt.size))
	if meter.voice == Pleasure.Voice.OVERWHELMED:
		prompt.draw_string(font, Vector2(0, 47), tr("忍不住了"), HORIZONTAL_ALIGNMENT_CENTER, width, 26, rose)
		return
	var waiting := meter.voice == Pleasure.Voice.WAITING
	var inside := meter.in_voice_window() if waiting else meter.voice == Pleasure.Voice.QUIET
	var key := tr("轻触") if device.using_touch else ("A" if device.using_gamepad else tr("空格"))
	var label := key + tr("　忍住") if waiting else tr("忍住了" if inside else "没忍住")
	var tint := mint if inside else (Color.WHITE if waiting else rose)
	prompt.draw_string(font, Vector2(0, 30), label, HORIZONTAL_ALIGNMENT_CENTER, width, 23, tint)
	var speed := (width - 56.0) / Pleasure.VOICE_TIMEOUT
	var x := 28.0 + speed * (meter.voice_elapsed if waiting else meter.voice_stop)
	var start := 28.0 + speed * meter.voice_window.x
	var span := speed * (meter.voice_window.y - meter.voice_window.x)
	prompt.draw_rect(Rect2(28, 49, width - 56, 10), Color("#414561"))
	prompt.draw_rect(Rect2(start, 44, span, 20), Color("#3a948d") if inside else Color("#275653"))
	prompt.draw_rect(Rect2(start, 44, span, 20), mint, false, 2)
	prompt.draw_line(Vector2(x, 40), Vector2(x, 68), Color.WHITE, 4)
	prompt.draw_circle(Vector2(x, 54), 6.0, tint)

func _draw() -> void:
	draw_rect(stage, Color("#211a2b52"))
	var track := Rect2(Vector2(card.get_center().x - card.size.x * 0.25, card.end.y + 4.0), Vector2(card.size.x * 0.5, 5.0))
	draw_rect(track, Color("#654358"))
	track.size.x *= progress
	draw_rect(track, Color("#ffb4cc"))
