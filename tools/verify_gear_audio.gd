extends "res://tools/verify_touch.gd"

const Binding := State.Binding
const Kind := Binding.Kind
const Foley := preload("res://factory/binding_audio.gd")
const Actor := preload("res://player/player.gd")

const Original := preload("res://factory/audio/rope-leather-tension.mp3")

func matches_cue(channel: AudioStreamPlayer, material: String, fitting: bool) -> bool:
	if not channel.playing: return false
	if material in ["leather", "rope"]:
		return channel.stream == Original and channel.volume_db == 11.0 and channel.max_polyphony == 2
	var suffix := "_fit.wav" if fitting else "_strain.wav"
	return channel.stream.resource_path.ends_with(material + suffix) and channel.volume_db == (-9.0 if fitting else -10.0) and channel.max_polyphony == 1

func run() -> void:
	change_scene_to_file(preload("res://factory/save_slots.gd").DEBUG_MAP)
	await scene_changed
	await physics_frame
	var hud = current_scene.get_node("Overlay/Location")
	var audio: Foley = hud.binding_audio
	var p = current_scene.player
	var body = p.body
	var effects = preload("res://factory/audio_mix.gd").route(&"Effects")
	check(audio.bus == effects and audio.fitting.bus == effects, "gear: effects volume routing")
	var used := {}
	for kind in Kind.values():
		var item := Binding.new(kind)
		var material := Foley.material_for(item)
		used[material] = true
		var samples: Array = Foley.Sounds[material]
		if material in [Foley.MaterialType.LEATHER, Foley.MaterialType.ROPE]:
			check(samples == [Original, Original], "gear: original shared recording %s" % kind)
			continue
		check(samples.size() == 2 and samples[0] != samples[1], "gear: distinguish effort and fit %s" % kind)
		for clip in samples:
			check(clip.get_length() > 0.1 and clip.get_length() < 0.6, "gear: compact cue %s" % kind)
	check(used.size() == Foley.MaterialType.size(), "gear: reachable material sets")
	for pair in [[Kind.HANDCUFFS,"metal"], [Kind.TAPE_TOGETHER,"tape"], [Kind.LATEX_SUIT_II,"rubber"],
			[Kind.CLOTH_GAG,"fabric"], [Kind.FINGER_CUFFS,"clasp"], [Kind.WAND,"device"],
			[Kind.ROPE,"rope"], [Kind.REINFORCEMENT_BELT,"leather"],
			[Kind.ANKLE_STOCKS,"wood"], [Kind.X_GAG,"tape"], [Kind.BLINDFOLD,"leather"], [Kind.JACKET,"leather"]]:
		await process_frame
		var item := Binding.new(pair[0])
		body.binding_equipped.emit(item)
		check(matches_cue(audio.fitting, pair[1], true), "gear: equip "+pair[1])
		var first := audio.fitting.get_stream_playback()
		body.binding_equipped.emit(Binding.new(Kind.BELT))
		check(first == audio.fitting.get_stream_playback(), "gear: one fitting per batch")
		body.struggle_tension.emit(item, false)
		check(matches_cue(audio, pair[1], false), "gear: effort "+pair[1])
		var prior := audio.get_stream_playback()
		await process_frame
		body.struggle_tension.emit(item, true)
		check(audio.get_stream_playback() == prior, "gear: sustained effort does not retrigger")
	await process_frame
	audio.stop()
	p.strength = 5
	p.stamina = 80.0
	body.primary_family = Binding.Family.LEATHER
	body.equip_binding(&"ankle",Kind.BELT)
	check(matches_cue(audio.fitting, "leather", true) and not audio.playing, "gear: real equip only")
	var belt = body.binding_at(&"ankle")
	var start: float = belt.durability
	check(p.escape.start(&"ankle", Method.STRUGGLE), "gear: start struggle")
	p.escape.balance.zone_scored.emit()
	check(belt.durability < start and matches_cue(audio, "leather", false), "gear: scored damage")
	p.escape.cancel()
	await process_frame
	audio.stop()
	belt.receive_escape_damage(54.0, Method.STRUGGLE, true)
	body.advance_loose_escape(&"ankle",Method.STRUGGLE,p.struggle_strength_at,p.dexterity_at,0.0,false,true)
	check(not audio.playing, "gear: zero elapsed time is silent")
	body.advance_loose_escape(&"ankle",Method.STRUGGLE,p.struggle_strength_at,p.dexterity_at,0.1,false,false)
	check(audio.playing, "gear: resume after the previous sample ends")
	check(is_equal_approx(p.bead_audio.stream.get_length(),0.094), "gear: heavy bead pop")
	await process_frame
	audio.stop()
	check(body.equip_beads(2), "gear: fit small beads")
	p.pleasure.value = 0
	p.strength = 8
	check(p.struggle_strength_at(Binding.BEADS) == 8, "gear: one partial step before crossing")
	var sounds := []
	body.bead_pulses.connect(func(count, _gain): sounds.append(count))
	var efforts := []
	body.struggle_tension.connect(func(_item, _continuing): efforts.append(true))
	check(p.escape.start(Binding.BEADS, Method.STRUGGLE) and audio.playing and sounds == [0], "gear: partial pull gives tension")
	check(audio.stream.resource_path.ends_with("device_strain.wav"), "gear: pull material")
	await process_frame
	audio.stop()
	check(p.escape.start(Binding.BEADS, Method.STRUGGLE) and not audio.playing and sounds == [0,1], "gear: crossing plays only the pop")
	check(efforts.is_empty(), "gear: no extra bell events")
	body.pull_beads(0.0, true)
	check(not audio.playing, "gear: no damage no pull sound")
	for spell in [Actor.Talents.BLINK,Actor.Talents.DAZZLE,Actor.Talents.TELEPORT]:
		p.spell_cast.emit(spell,Actor.Spell.Result.SUCCESS,0)
		var field = hud.ui_sounds.field
		var path := "field/%s.wav" % Actor.Spell.Effect.keys()[spell.effect].to_lower()
		check(field.pending != null and field.pending.resource_path.ends_with(path), "gear: dedicated spell "+path)
		await process_frame
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("GEAR AUDIO ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
