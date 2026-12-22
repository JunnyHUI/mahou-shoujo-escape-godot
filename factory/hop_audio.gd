extends Node

const Actor := preload("res://player/player.gd")
const HeelStep := [
	preload("res://factory/audio/hop/heel_step_01.wav"),
	preload("res://factory/audio/hop/heel_step_02.wav"),
	preload("res://factory/audio/hop/heel_step_03.wav"),
	preload("res://factory/audio/hop/heel_step_04.wav"),
]
const HeelLand := [
	preload("res://factory/audio/hop/heel_land_01.wav"),
	preload("res://factory/audio/hop/heel_land_02.wav"),
	preload("res://factory/audio/hop/heel_land_03.wav"),
	preload("res://factory/audio/hop/heel_land_04.wav"),
]
const Soft := [
	preload("res://factory/audio/hop/soft_01.wav"),
	preload("res://factory/audio/hop/soft_02.wav"),
	preload("res://factory/audio/hop/soft_03.wav"),
	preload("res://factory/audio/hop/soft_04.wav"),
]
const Firm := [
	preload("res://factory/audio/hop/firm_01.wav"),
	preload("res://factory/audio/hop/firm_02.wav"),
	preload("res://factory/audio/hop/firm_03.wav"),
	preload("res://factory/audio/hop/firm_04.wav"),
]
const Cuff := [
	preload("res://factory/audio/hop/cuff_01.wav"),
	preload("res://factory/audio/hop/cuff_02.wav"),
	preload("res://factory/audio/hop/cuff_03.wav"),
	preload("res://factory/audio/hop/cuff_04.wav"),
]
const Lift := [
	preload("res://factory/audio/hop/lift_01.wav"),
	preload("res://factory/audio/hop/lift_02.wav"),
	preload("res://factory/audio/hop/lift_03.wav"),
	preload("res://factory/audio/hop/lift_04.wav"),
]

var actor: Actor
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0
var variant := 0
var heel_variant := 0
var stride_left := 0.0

func _init(player: Actor) -> void:
	name = "HopAudio"
	# The balance intro can pause the scene on the very frame of impact.
	process_mode = Node.PROCESS_MODE_ALWAYS
	actor = player
	# Keep the previous landing's tail audible during fast hops.
	for i in 3:
		var voice := AudioStreamPlayer.new()
		voice.bus = preload("res://factory/audio_mix.gd").route(&"Effects")
		add_child(voice)
		voices.append(voice)
	actor.action_reported.connect(_on_action)
	actor.hop_landed.connect(_on_landing)
	actor.walked.connect(_on_walked)

func _cuffed() -> bool:
	var ankle := actor.body.binding_at(&"ankle")
	return ankle != null and ankle.kind in Actor.Body.Binding.CUFFS_BY_SLOT[&"ankle"]

func _on_action(_message: String, cue: StringName) -> void:
	if cue == &"walk":
		stride_left = 0.0
	elif cue == &"hop" and not actor.body.wearing_heels and _cuffed():
		_play(Lift[variant], -6.0)

func _on_walked(distance: float, delta: float) -> void:
	if not actor.body.wearing_heels:
		stride_left = 0.0
		return
	# Use actual travel, with shorter strides when movement is restricted.
	stride_left -= Actor.stride_fraction(distance, delta)
	if stride_left <= 0.0:
		_play(HeelStep[heel_variant], -7.0)
		heel_variant = (heel_variant + 1) % HeelStep.size()
		stride_left += 1.0

func _on_landing(sprinting: bool) -> void:
	stride_left = 0.0
	if actor.body.wearing_heels:
		_play(HeelLand[variant], -2.5)
	elif _cuffed():
		_play(Cuff[variant], -6.0)
	else:
		_play(Firm[variant] if sprinting else Soft[variant], -10.0)
	variant = (variant + 1) % Soft.size()

func _play(sample: AudioStream, gain_db: float) -> void:
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stream = sample
	voice.volume_db = gain_db
	voice.play()
