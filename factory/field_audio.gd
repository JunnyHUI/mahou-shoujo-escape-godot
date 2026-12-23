extends Node

const Actor := preload("res://player/player.gd")
const Spell := Actor.Spell
const Binding := Actor.Body.Binding
const CardIcon := preload("res://items/exit_keycard.png")
const Unlock := preload("res://factory/audio/field/unlock.wav")
const Drop := preload("res://factory/audio/field/drop.wav")
const Cut := preload("res://factory/audio/field/cut.wav")
const Unfasten := preload("res://factory/audio/field/unfasten.wav")
const Slide := preload("res://factory/audio/field/zip_slide.wav")
const Snap := preload("res://factory/audio/field/zip_snap.wav")
const Actions := {
	&"card": preload("res://factory/audio/field/scan.wav"),
	&"unlock": Unlock,
	&"grip": preload("res://factory/audio/field/grip.wav"),
	&"release": preload("res://factory/audio/field/release.wav"),
	&"stow": preload("res://factory/audio/field/install.wav"),
	&"discard": Drop,
	&"dislodge": Drop,
}
const Equipment := {
	&"unlocked": Unlock, &"unlocked_removed": Unlock,
	&"cut": Cut, &"severed": Cut,
	&"oiled": preload("res://factory/audio/field/oil.wav"),
	&"removed": Unfasten, &"slipped": Unfasten, &"escaped": Unfasten,
	&"untied": Unfasten,
}
const Shots := [null,preload("res://factory/audio/field/firearm_1.wav"),preload("res://factory/audio/field/firearm_2.wav"),preload("res://factory/audio/field/firearm_3.wav")]
const Magazines := [null,preload("res://factory/audio/field/magazine_1.wav"),preload("res://factory/audio/field/magazine_2.wav"),preload("res://factory/audio/field/magazine_3.wav")]
const Spells := {
	Spell.Effect.PERCEPTION: preload("res://factory/audio/field/perception.wav"),
	Spell.Effect.UNLOCK: preload("res://factory/audio/field/unlock_spell.wav"),
	Spell.Effect.BOLT: preload("res://factory/audio/field/bolt.wav"),
	Spell.Effect.MUSCLE: preload("res://factory/audio/field/muscle.wav"),
	Spell.Effect.DECOY: preload("res://factory/audio/field/decoy.wav"),
	Spell.Effect.INVISIBLE: preload("res://factory/audio/field/invisible.wav"),
	Spell.Effect.CALM: preload("res://factory/audio/field/calm.wav"),
	Spell.Effect.BURST: preload("res://factory/audio/field/burst.wav"),
	Spell.Effect.BLADE: preload("res://factory/audio/field/blade.wav"),
	Spell.Effect.DAZZLE: preload("res://factory/audio/field/calm.wav"),
	Spell.Effect.BLINK: preload("res://factory/audio/field/invisible.wav"),
	Spell.Effect.TELEPORT: preload("res://factory/audio/field/invisible.wav"),
}

signal requested
var pending: AudioStream
var voices: Array[AudioStreamPlayer] = []
var next_voice := 0

func bind(actor: Actor) -> void:
	# Let short mechanical sounds and the previous spell's tail overlap.
	for i in 3:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -10.0
		voice.bus = preload("res://factory/audio_mix.gd").route(&"Effects")
		add_child(voice)
		voices.append(voice)
	actor.inventory.received.connect(_pickup)
	actor.action_reported.connect(func(_words: String, cue: StringName): _offer(Actions.get(cue)))
	actor.body.binding_notice.connect(func(_slot: StringName, _item: Binding, event: StringName): _offer(Equipment.get(event)))
	# The zipper cue supersedes the generic removal sound in the same turn.
	actor.zipper_opened.connect(func(forced: bool): _offer(Snap if forced else Slide))
	actor.spell_cast.connect(_spell)
	actor.techniques.reloaded.connect(func(): _offer(Magazines[actor.techniques.gun_rank]))
	actor.techniques.strike.connect(func(move,_direction,_reach,_heights,_damage):
		if move == Actor.Techniques.Move.PUNCH and actor.techniques.gun_rank:
			_offer(Shots[actor.techniques.gun_rank])
		elif actor.techniques.swing_ranged: _offer(Spells[Spell.Effect.BOLT]))
	actor.techniques.contact.connect(func(move):
		_offer(preload("res://factory/audio/field/kick_hit.wav") if move == Actor.Techniques.Move.KICK else preload("res://factory/audio/field/punch_hit.wav")))

func _pickup(item: Actor.Item, _slot: int) -> void:
	if item.document_id != &"":
		_offer(preload("res://factory/audio/field/paper.wav"))
	elif item.icon == CardIcon:
		_offer(preload("res://factory/audio/field/card.wav"))
	elif item.use_method == Binding.Method.KEY:
		_offer(preload("res://factory/audio/field/keys.wav"))
	else:
		_offer(preload("res://factory/audio/field/tool.wav"))

func _spell(spell: Spell, result: int, _method: int) -> void:
	if result == Spell.Result.SUCCESS:
		_offer(Spells.get(spell.effect))
	elif result == Spell.Result.FAILED:
		_offer(preload("res://factory/audio/field/fizzle.wav"))

func _offer(sample: AudioStream) -> void:
	if sample:
		# The completed spell supersedes its physical unlock in the same turn.
		pending = sample
		requested.emit()

func play_pending() -> void:
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stream = pending
	pending = null
	voice.play()
