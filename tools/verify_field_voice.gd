extends "res://tools/verify_uncommon.gd"

const Barks := preload("res://factory/action_barks.gd")
var heard: Array[StringName] = []
var generic: Array[StringName] = []

func listen(hud) -> void:
	hud.hero_voice.event_spoken.connect(func(key,_take,_length): heard.append(key))
	hud.action_feed.spoken_action.connect(func(key,_tone,_take,_muted): generic.append(key))

func quiet(v) -> void:
	v.stop()
	v.clear_pending()
	heard.clear()
	generic.clear()

func check_hop_voice(p, v) -> void:
	quiet(v)
	v.muted_by_menu=true
	v.field_action(&"hop",0,0,false)
	v.muted_by_menu=false
	check(not v.playing and v.next_hop_ms==0,"muted hop keeps voice ready")
	var start := Time.get_ticks_msec()
	p.action_reported.emit("",&"hop")
	var deadline: int=v.next_hop_ms
	check(v.playing and v.stream.resource_path.contains("/field/hop") and deadline>=start+2000 and deadline<=Time.get_ticks_msec()+2000,"first hop starts two-second cooldown")
	quiet(v)
	v.field_action(&"hop_bound",0,0,false)
	check(not v.playing and not v.pending_line.is_valid(),"silent repeat is not queued")
	v.field_action(&"punch",0,0,false)
	var attack=v.stream
	p.action_reported.emit("",&"hop")
	v.field_action(&"hop_ankle",0,0,false)
	v.field_action(&"hop",0,0,true)
	check(v.playing and attack.resource_path.contains("/field/punch") and v.stream==attack and v.next_hop_ms==deadline,"hop variants preserve other speech and share the original deadline")
	v.next_hop_ms=Time.get_ticks_msec()
	v.field_action(&"hop",0,0,true)
	check(v.playing and v.stream.resource_path.contains("/field/hop_muffled/") and v.next_hop_ms>Time.get_ticks_msec(),"hop resumes at expiry")
	quiet(v)

func check_hook(stage, hud) -> void:
	var p=stage.player
	var hook=p.hook_sources[0]
	var at:Vector2=hook.global_position+hook.inward*17.0
	p.apply_fitted_posture(p.Posture.SUPINE,at)
	p.marker.global_rotation=Vector2.DOWN.angle_to(-hook.inward)
	hook.mount_height=hook.Height.LOW
	p.body.equip_binding(&"toes")
	p.body.binding_at(&"toes").set_fit(0.5)
	quiet(hud.hero_voice)
	check(stage.try_interact(hook,&"interact"),"hook interaction")
	var trial=hud.hook_trial
	if trial:
		var target=trial.points[&"toes"]
		trial.advance(0,0,0)
		for i in 850:
			if trial.finished: break
			var delta:Vector2=trial.pin-target.aim
			trial.advance(0.016,clampf(delta.x/3,-1,1),clampf(-delta.y/3,-1,1))
		check(trial.finished and heard==[&"hooked"],"say once after hook contact")
		if not trial.finished: trial._close()
	hook.release()
	p.body._remove_binding(&"toes")
	p.apply_fitted_posture(p.Posture.STANDING,at)

func run() -> void:
	var prefix := "user://field_voice_%d_" % OS.get_process_id()
	Progress.storage_path=prefix+"progress.cfg"
	Build.storage_path=prefix+"talents.cfg"
	var s=stage_with(3)
	await physics_frame
	var p=s.player
	var hud=s.get_node("Overlay/Location")
	var v=hud.hero_voice
	listen(hud)
	check_hop_voice(p,v)
	for cue in Barks.MOMENTS:
		for tier in [1,2]:
			var clip=load(v.ROOT+"field/%s/%d-01.wav"%[cue,tier])
			check(clip is AudioStreamWAV and clip.get_length()>0.35 and clip.get_length()<4.0,"recording "+str(cue))
	v.moment(&"hooked")
	check(v.first_pickup(&"rare_tape") and v.pending_line.is_valid(),"pickup waits for a previous line")
	v.stop()
	v._finish_line()
	check(heard==[&"hooked",&"rare_tape"],"deferred pickup still announces")
	v.pickup_lines.clear()
	var t=p.techniques
	for strong in [false,true]:
		quiet(v)
		t.ranged=true
		t.empowered=strong
		t.punch_held=true
		t.advance(0.01,true)
		t.cancel_input()
		var key := &"hadouken_power" if strong else &"hadouken"
		check(heard==[key] and generic.is_empty() and v.playing and v.stream.resource_path.contains("/%s/"%key),"ranged attack "+str(key))
		t.advance(3.0,false)
	quiet(v)
	t.ranged=false
	t.punch_held=true
	t.advance(0.01,true)
	t.cancel_input()
	check(heard.is_empty() and generic==[&"punch"],"melee keeps original punch")
	quiet(v)
	p.casting=p.PERCEPTION
	p._finish_cast(Spell.Result.INTERRUPTED,Spell.Method.HANDS)
	check(heard.is_empty(),"interruption is not a failed cast")
	for i in 2:
		p.casting=p.PERCEPTION
		p._finish_cast(Spell.Result.FAILED,Spell.Method.HANDS)
		v.stop()
	check(heard==[&"spell_failed"] and v.next_failure_ms>Time.get_ticks_msec()+14000,"failure cooldown")
	var bag=p.inventory
	var slot=bag.Slot.LEFT_HAND
	var card=bag.remove_at(bag.Slot.MOUTH)
	for item in [Loot.access_card("监控室",s.card_rooms["监控室"]),card,Loot.recording(&"luck",3)]:
		quiet(v)
		var key := &"exit_pass" if item==card else (&"rare_tape" if item.recording_id else &"monitor_pass")
		check(bag.receive(item,slot,1,1),"receipt")
		p.action_reported.emit("拾取",&"take")
		check(heard==[key] and generic.is_empty() and v.playing,"exclusive pickup "+str(key))
		bag.remove_at(slot)
		quiet(v)
		bag.receive(item,slot,1,1)
		check(heard.is_empty(),"no repeat "+str(key))
		bag.remove_at(slot)
		await process_frame
	quiet(v)
	bag.receive(Loot.recording(&"home",1),slot,1,1)
	p.action_reported.emit("普通录像带",&"take")
	check(heard.is_empty() and generic==[&"take"],"ordinary pickup")
	bag.remove_at(slot)
	var gate=s.exit_gate
	p.global_position=gate.front.to_global(Vector2(0,12))
	p.marker.global_rotation=gate.front.global_rotation
	bag.receive(card,bag.Slot.MOUTH,p.held_height(bag.Slot.MOUTH),p.held_height(bag.Slot.MOUTH))
	quiet(v)
	for tick in 200: gate.advance(1.0/60,p)
	check(gate.opened and heard==[&"gate_open"] and generic.is_empty(),"exit scan")
	quiet(v)
	var data=State.capture(s)
	check(Slots.load_run(self,bytes_to_var(var_to_bytes(data))),"save and load")
	await scene_changed
	await physics_frame
	s=current_scene
	p=s.player
	hud=s.get_node("Overlay/Location")
	v=hud.hero_voice
	listen(hud)
	check(v.pickup_lines.size()==3 and not v.first_pickup(&"rare_tape"),"pickup flags restored")
	check_hook(s,hud)
	quiet(v)
	var plate=next_plate(s.traps,s.traps.Kind.ALARM)
	p.global_position=Vector2(plate)*s.traps.GRID
	s.traps._physics_process(0.01)
	check(not heard.has(&"alarm_trap"),"alarm leads voice")
	await create_timer(0.32).timeout
	check(heard.has(&"alarm_trap"),"alarm voice")
	p.body.equip_binding(&"mouth")
	quiet(v)
	check(v.moment(&"hooked") and v.stream.resource_path.contains("/reaction/gag_"),"muffled reaction")
	p.body._remove_binding(&"mouth")
	quiet(v)
	s._finish_escape()
	s._finish_escape()
	check(s.report.visible and v.playing and heard==[&"escaped"] and s.report.exit_line==Barks.MOMENTS[&"escaped"],"one exit line over paused report")
	paused=false
	await unload_fixture()
	print("FIELD VOICE ",checks," checks ",errors," errors")
	quit(int(errors>0))
