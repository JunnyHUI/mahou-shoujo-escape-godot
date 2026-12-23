extends "res://tools/verify_uncommon.gd"

const Speaker := preload("res://factory/skill_speaker.gd")
const Strip := preload("res://factory/status_strip.gd")

func run() -> void:
	var prefix := "user://speaker_%d_" % OS.get_process_id()
	Progress.storage_path = prefix+"progress.cfg"
	Build.storage_path = prefix+"talents.cfg"
	check(Skills.group(&"speaker")==2 and Skills.COST[&"speaker"]==1,"rare single slot")
	check(Loot.recording(&"speaker",3).inspect_model != null and Strip.skill_bits[&"speaker"] != 0,"speaker art")
	var stage = load(Slots.DEBUG_MAP).instantiate()
	var p = stage.get_node("Player")
	p.build.skills = {&"speaker":1,&"wave":1}
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	await physics_frame
	var e = stage.get_node("PatrolEncounter")
	var s = e.speaker
	for channel in [s.rain,s.defeat,s.punch]:
		check(channel.bus == &"Speaker","dedicated speaker bus")
	var t = p.techniques
	t._strike(t.Move.PUNCH)
	check(not s.punch.stream,"rank one silent punch")
	s.advance(.1,true,false)
	check(s.defeat.stream == Speaker.Defeat and s.defeat.playing,"rank one defeat")
	var peak := db_to_linear(-12.0)
	check(s.defeat.volume_linear > 0 and s.defeat.volume_linear < peak,"defeat fades in")
	s.advance(.7,true,false)
	s.advance(.1,false,false)
	check(s.defeat.playing and s.defeat.volume_linear < peak,"defeat fades out")
	s.advance(.5,false,false)
	check(not s.defeat.playing,"custody complete")
	p.build.skills[&"speaker"] = 2
	t._strike(t.Move.KICK)
	check(not s.punch.stream,"kick excluded")
	t.ranged = true
	t._strike(t.Move.PUNCH)
	check(not s.punch.stream,"ranged excluded")
	t.ranged = false
	s.rng.seed = 123
	var heard := {}
	for i in 24:
		t._strike(t.Move.PUNCH)
		heard[s.punch.stream] = true
	check(heard.size()==4 and heard.has_all(Speaker.Elbows),"four elbow clips")
	p.stamina = p.stamina_limit * .25
	s.advance(.1,false,true)
	check(not s.rain.playing,"rank two no rain")
	p.build.skills[&"speaker"] = 3
	s.advance(.1,false,false)
	check(not s.rain.playing,"low outside combat")
	s.advance(.1,false,true)
	check(s.rain.stream == Speaker.Rain and s.rain.playing,"low in combat")
	var playback = s.rain.get_stream_playback()
	p.stamina += 1
	s.advance(7.9,false,true)
	check(s.rain.stream_paused,"pause after fade")
	p.stamina -= 1
	s.advance(.1,false,true)
	check(not s.rain.stream_paused and s.rain.get_stream_playback()==playback,"resume same stream")
	s.advance(8.0,false,false)
	check(not s.rain.stream,"timeout resets")
	s.advance(.7,false,true)
	s.advance(.1,false,false)
	var dipped: float = s.rain.volume_linear
	s.advance(.05,false,true)
	check(dipped > 0 and s.rain.volume_linear > dipped and s.rain.volume_linear < peak,"reverse fade without jump")
	s.advance(.1,true,true)
	check(s.rain.playing and s.defeat.playing and s.rain.volume_linear < dipped,"crossfade")
	check(s.defeat.stream==Speaker.Defeat and not s.defeat.stream_paused,"defeat supersedes rain")
	s.advance(.7,false,false)
	var drone = e._spawn(e.Patrol.Kind.DRONE)
	var box = e._spawn(e.Patrol.Kind.BOX)
	box.global_position = p.global_position + Vector2.RIGHT * 62
	drone.begin_chase(false)
	p.stamina = 5
	e._physics_process(.01)
	check(s.rain.stream == Speaker.Rain,"pursuit starts rain")
	drone.disengage()
	e._physics_process(.6)
	check(s.rain.stream_paused,"disengage pauses rain")
	drone.begin_chase(false)
	e.damage_player(drone.DRONE_HIT_DAMAGE)
	e._physics_process(.01)
	check(s.defeat.stream == Speaker.Defeat and not s.defeat.stream_paused,"dispatch interrupts paused rain")
	if e._dispatch:
		e._start_escort(e._dispatch)
		e._stage = e.Transfer.FITTING
		e._handover_left = .5
		e._physics_process(.1)
		check(s.defeat.playing,"defeat continues through fitting")
		e._physics_process(.5)
		check(e._stage == e.Transfer.LEAVE_CELL and not s.defeat.playing,"stop before locking door")
	else:
		check(false,"expected dispatch")
	playback = null
	await unload_fixture()
	print("SPEAKER ",checks," checks ",errors," errors")
	quit(int(errors>0))
