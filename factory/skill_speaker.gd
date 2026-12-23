extends Node

const Actor := preload("res://player/player.gd")
const Mix := preload("res://factory/audio_mix.gd")
const Defeat := preload("res://factory/audio/speaker/defeat.mp3")
const Rain := preload("res://factory/audio/speaker/rain-love.ogg")
const Elbows := [
	preload("res://factory/audio/speaker/out.mp3"),
	preload("res://factory/audio/speaker/man.mp3"),
	preload("res://factory/audio/speaker/beautiful.mp3"),
	preload("res://factory/audio/speaker/laugh.mp3"),
]
const RESUME_WINDOW := 8.0
const LOW := 0.25
var actor: Actor
const FADE_IN := 0.65
const FADE_OUT := 0.5
var rain := AudioStreamPlayer.new()
var defeat := AudioStreamPlayer.new()
var punch := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()
var resume_left := 0.0

func bind(player: Actor) -> void:
	actor = player
	for channel in [rain, defeat, punch]:
		channel.bus = Mix.route(&"Speaker")
		add_child(channel)
	for channel in [rain, defeat]:
		channel.volume_linear = 0.0
		channel.finished.connect(channel.play.bind(0.0))
	punch.volume_db = -8.0
	actor.techniques.strike.connect(_strike)

func _strike(move, _direction, _reach, _height, _damage) -> void:
	if actor.build.skill(&"speaker") < 2 or move != Actor.Techniques.Move.PUNCH or actor.techniques.swing_ranged or actor.techniques.gun_rank: return
	punch.stream = Elbows[rng.randi_range(0, Elbows.size()-1)]
	punch.play()

func advance(delta: float, defeated: bool, chasing: bool) -> void:
	var rank := actor.build.skill(&"speaker")
	var low := rank >= 3 and chasing and not defeated and actor.stamina <= actor.stamina_limit * LOW
	if low:
		resume_left = RESUME_WINDOW
	elif defeated or rank < 3:
		resume_left = 0.0
	else:
		resume_left = maxf(0.0, resume_left - delta)
	_fade(rain, Rain, low, delta, resume_left > 0.0)
	_fade(defeat, Defeat, defeated and rank > 0, delta, false)

# Ramp from the current gain so a threshold reversal never restarts the clip.
func _fade(channel: AudioStreamPlayer, clip: AudioStream, active: bool, delta: float, keep: bool) -> void:
	if active:
		if not channel.stream:
			channel.stream = clip
			channel.stream_paused = false
			channel.play()
		elif channel.stream_paused:
			channel.stream_paused = false
	elif not channel.stream or (keep and channel.stream_paused):
		return
	var peak := db_to_linear(-12.0)
	var target := peak if active else 0.0
	if active and is_equal_approx(channel.volume_linear, peak): return
	var gain := move_toward(channel.volume_linear, target, peak * delta / (FADE_IN if active else FADE_OUT))
	channel.volume_linear = gain
	if not active and gain <= 0.00001:
		if keep:
			channel.stream_paused = true
		else:
			channel.stop()
			channel.stream = null
