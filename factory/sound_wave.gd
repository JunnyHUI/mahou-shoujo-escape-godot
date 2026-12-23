extends Node2D

const Actor := preload("res://player/player.gd")
const Ring := preload("res://factory/sound_wave.gdshader")
const SOUNDS := {
	Actor.NoiseCue.HOOK_BREAK: preload("res://factory/audio/vent_clatter.wav"),
	Actor.NoiseCue.ALARM: preload("res://factory/audio/floor_alarm.wav"),
	Actor.NoiseCue.CONTAINER: preload("res://factory/audio/container_latch.wav"),
	Actor.NoiseCue.FALL: preload("res://factory/audio/fall_impact.wav"),
	Actor.NoiseCue.VENT: preload("res://factory/audio/vent_clatter.wav"),
}

var _regions: Array[Rect2] = []
var _ring := ShaderMaterial.new()
var _duration := 0.0
var _elapsed := 0.0

func play(cue: Actor.NoiseCue, origin: Vector2, areas: Array[Rect2], loud: bool) -> void:
	# A wrong code sounds immediately while the keypad pauses the scene.
	if cue == Actor.NoiseCue.ALARM and get_tree().paused:
		process_mode = PROCESS_MODE_ALWAYS
	global_position = origin
	z_as_relative = false
	z_index = 8
	_duration = 0.96 if loud else 0.72
	var radius := 0.0
	for area in areas:
		var local := Rect2(area.position - origin, area.size)
		_regions.append(local)
		radius = maxf(radius, local.position.abs().max(local.end.abs()).length())
	if cue == Actor.NoiseCue.MONITOR: radius = minf(radius, Actor.Bells.MONITOR_RADIUS)
	if cue == Actor.NoiseCue.BELL_SMALL: radius = minf(radius, Actor.Bells.SMALL_RADIUS)
	_ring.shader = Ring
	_ring.set_shader_parameter("reach", radius)
	_ring.set_shader_parameter("loud", loud)
	material = _ring
	# HopAudio and the voice track handle their own cues, including during a balance pause.
	if SOUNDS.has(cue):
		var sound := AudioStreamPlayer.new()
		sound.bus = preload("res://factory/audio_mix.gd").route(&"Effects")
		sound.stream = SOUNDS[cue]
		sound.volume_db = -6.0 if loud else -12.0
		add_child(sound)
		sound.play()
	queue_redraw()

func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
	else:
		_ring.set_shader_parameter("progress", _elapsed / _duration)

func _draw() -> void:
	for region in _regions:
		draw_rect(region, Color.WHITE)
