extends "res://tools/touch_input.gd"

# Exercise the real UI, V4 protocol, per-device configs, Hit mode (COYOTE_030), and Empathy mode (OVC_1).
const Options := preload("res://factory/display_options.gd")
const CoyoteWaves := preload("res://factory/device/coyote_waveforms.gd")
const OvcWaves := preload("res://factory/device/ovc_waveforms.gd")

class OfflineLink extends "res://factory/device/device_link.gd":
	var attempts := 0
	func _connect_relay() -> Error:
		attempts += 1
		return OK

class Relay:
	var sent := []
	func poll(): pass
	func get_ready_state(): return WebSocketPeer.STATE_OPEN
	func get_available_packet_count(): return 0
	func send_text(packet):
		sent.append(packet)
		return OK
	func close(_code): pass

var errors := 0
var checks := 0
var link := OfflineLink.new()
var saved_settings_path := ""
const TEST_CFG := "user://verify_device_tmp.cfg"
const ID := "00000000-0000-4000-8000-000000000000"

func _initialize():
	saved_settings_path = Options.settings_path
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	Options.settings_path = TEST_CFG
	run.call_deferred()

func _cleanup_cfg():
	Options.settings_path = saved_settings_path
	if FileAccess.file_exists(TEST_CFG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		errors += 1
		push_error("Device: " + message)

func frame(data: Dictionary):
	link.receive_frame(JSON.stringify(data).to_utf8_buffer(), Time.get_ticks_msec())

func parsed_ops(relay: Relay) -> Array:
	var out := []
	for pkt in relay.sent:
		var p = JSON.parse_string(pkt)
		if p is Dictionary and p.get("type") == "message" and p.get("data") is Dictionary:
			out.append(p.data)
	return out

func settle():
	for i in 4: await process_frame

func check_page(ui):
	for label in ui.labels.values():
		check(ui.panel.get_global_rect().encloses(label.get_global_rect()), "label fits panel: " + label.name)
		check(label.get_line_count() <= label.get_visible_line_count(), "text fits: " + label.text.left(10))

func back():
	current_scene.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()

func capture(name: String):
	if DisplayServer.get_name() == "headless" or not OS.has_environment("DEVICE_TEST_DIR"): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("DEVICE_TEST_DIR").path_join(name + ".png"))

func connect_menu(ui):
	var before := link.attempts
	check(not ui.buttons.has("v3") and not ui.buttons.has("v4"), "no version selector buttons")
	if not ui.reading:
		tap(ui.buttons.read)
	for i in 3:
		await settle()
		check_page(ui)
		check(link.attempts == before and ui.buttons["continue"].disabled, "confirmation required")
		check(link.acknowledged == i and not link.accept_page(i + 1), "ordered confirmation")
		if i == 1: await capture("safety")
		tap(ui.buttons.confirm)
		tap(ui.buttons["continue"])
	check(link.attempts == before + 1 and link.phase == link.CONNECTING, "connect after consent")
	link.connection = Relay.new()
	frame({"type": "bind", "clientId": ID, "targetId": ""})
	check(link.phase == link.CONNECTING and link.local_id.is_empty(), "ignore v3 bind handshake")
	frame({"type": "hello", "clientId": ID})
	await settle()
	check(link.phase == link.SCAN and ui.code and ui.code.texture and ui.labels.has("timer"), "visible QR with timeout")
	check_page(ui)
	await capture("qr4")
	var qr: String = link.qr_value()
	check(qr.contains(ID), "QR session identifier")
	var expected_url := (link.RELAY + "?tid=" + ID).uri_encode()
	check(qr.contains("url=" + expected_url) and not qr.contains("/v4/?") and not qr.contains("DGLAB-SOCKET"), "v4 QR avoids trailing slash 404")

func push_multi_devices():
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "devices.snapshot", "devices": [
		{"slotId": "c30", "name": "主力3.0", "type": "COYOTE_030",
			"props": {"power": 82, "intensityA": 7, "intensityB": 9, "connectState": "connected"},
			"slotState": {"hasDevice": true,
				"channelA": {"intensityMax": 60, "isMuted": false, "comfortLimit": {"comfortMax": 55, "absoluteMax": 70, "overheat": false}},
				"channelB": {"intensityMax": 50, "isMuted": false, "comfortLimit": {"overheat": false}}}},
		{"slotId": "ovc", "name": "负鼠", "type": "OVC_1",
			"props": {"power": 65, "intensityA": 20, "intensityB": 0, "connectState": "connected"},
			"slotState": {"hasDevice": true,
				"channelA": {"intensityMax": 80, "isMuted": false},
				"channelB": {"intensityMax": 100, "isMuted": false}}},
		{"slotId": "c20", "name": "旧款2.0", "type": "COYOTE_020",
			"props": {"power": 40, "intensityA": 0, "intensityB": 0, "connectState": "connected"},
			"slotState": {"hasDevice": true}},
		{"slotId": "bmtr", "name": "灵猫", "type": "BMTR_1",
			"props": {"pressure": 35, "connectState": "connected"},
			"slotState": {"hasDevice": true}},
	]}})

func run():
	# Verify legacy global config migration before starting.
	var legacy_cfg := ConfigFile.new()
	legacy_cfg.set_value("device", "config", {
		"target_slot": "legacy_c30",
		"enabled": true,
		"mode": OfflineLink.Mode.HIT,
		"duration_ms": 1500,
		"channels": [{"enabled": true, "strength": 35, "waveform": "bubble"}, {"enabled": false, "strength": 0, "waveform": "pulse"}],
	})
	legacy_cfg.save(TEST_CFG)
	link.load_settings()
	check(link.device_configs.has("legacy_c30") and link.device_configs["legacy_c30"].enabled and link.device_configs["legacy_c30"].duration_ms == 1500, "migrates legacy single-device config")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	link.load_settings()

	var original := root.get_node("DeviceLink")
	root.remove_child(original)
	original.free()
	link.name = "DeviceLink"
	root.add_child(link)
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await settle()
	var title = current_scene
	var entry = title.get_node("Menu/DevicePair")
	check(not link.start() and not link.attempts and not link.is_processing(), "idle on startup")
	tap(entry)
	await settle()
	var ui = title.get_node("DeviceMenu")
	check(ui.reading and ui.labels.title.text == "郊狼" and not ui.labels.has("hint"), "unpaired opens directly to safety with clean title")
	check_page(ui)
	tap(ui.buttons.confirm)
	tap(ui.buttons["continue"])
	await back()
	check(entry.is_visible_in_tree() and link.acknowledged == 0 and link.attempts == 0, "back cancels consent")
	tap(entry)
	await settle()
	ui = title.get_node("DeviceMenu")
	await connect_menu(ui)
	var old_relay = link.connection
	check(link.expired(link.deadline) and link.qr_value().is_empty(), "expired session deleted")
	check(old_relay.sent.is_empty(), "no outbound frames before ping")
	await settle()
	check(not ui.reading and ui.labels.has("notice") and ui.buttons.has("read"), "expiry shows notice panel")
	check_page(ui)
	await connect_menu(ui)
	var relay: Relay = link.connection
	link.poll(link.next_ping)
	check(not relay.sent.is_empty(), "v4 heartbeat")
	frame({"type": "pong"})
	frame({"type": "client_attached", "clientId": "phone"})
	frame({"type": "msg", "clientId": "phone", "targetId": ID, "message": "strength-4+8+30+40"})
	check(link.devices.is_empty(), "ignore v3 status message")
	push_multi_devices()
	await settle()

	check(ui._device_rows.size() == 4, "all 4 device types listed")
	check(ui.labels.bound.text == "已配对", "paired label omits DG-LAB 4 suffix")
	check(link.editing_slot == "c30", "selects COYOTE_030 initially")
	check(link.channel_limit("c30", 0) == 60 and link.channel_limit("ovc", 0) == 80, "reads reported intensityMax for both devices")
	check(link.channel_limit("c20", 0) == link.DEFAULT_LIMIT, "default limit 100 when unreported")

	# Deep merge slots.patch preserves intensityMax.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "c30", "props": {"intensityA": 15}},
	]}})
	await settle()
	check(link.devices["c30"].a == 15 and link.channel_limit("c30", 0) == 60, "deep merge preserves intensityMax")

	# Configure COYOTE_030 (supports both HIT and EMPATHY).
	check(not ui.buttons.mode_empathy.disabled and not ui.buttons.mode_hit.disabled, "COYOTE_030 enables both EMPATHY and HIT buttons")
	check(ui.buttons.toggle_enabled.disabled, "enable toggle disabled until mode selected")
	link.set_device_enabled("c30", true)
	check(not link.get_device_config("c30").enabled, "cannot enable c30 without mode")
	# Test COYOTE_030 in EMPATHY mode (1-step precision, Coyote waveforms).
	tap(ui.buttons.mode_empathy)
	await settle()
	tap(ui.buttons.toggle_enabled)
	tap(ui.buttons.ch0_toggle)
	link.set_channel_config("c30", 0, "binding", &"strongest")
	link.set_channel_config("c30", 0, "cap", 60)
	link.set_channel_config("c30", 0, "follow", true)
	link.set_channel_config("c30", 0, "waveform", &"bubble")
	await settle()
	check_page(ui)
	await capture("paired_coyote_empathy")
	relay.sent.clear()
	link.sync_vibration({"wand": 2})
	var ce_ops := parsed_ops(relay)
	check(ce_ops.size() == 2 and ce_ops[0].data.s == "c30" and ce_ops[0].data.v == 37 and ce_ops[1].data.v == CoyoteWaves.frames_of(&"bubble"), "COYOTE_030 empathy uses 1-step precision (60*0.62=37) and Coyote wave")
	# Switch COYOTE_030 directly to HIT mode -> clears old output and shows HIT controls.
	relay.sent.clear()
	tap(ui.buttons.mode_hit)
	await settle()
	check(parsed_ops(relay).size() >= 1 and parsed_ops(relay)[0].m == "device.op.clear", "switching mode directly clears previous output")
	check(not ui.buttons.toggle_enabled.disabled, "enable toggle stays active after switching mode")
	link.set_channel_config("c30", 0, "waveform", &"pulsating")
	link.set_channel_config("c30", 0, "strength", 80)
	link.set_hit_duration_ms("c30", 1200)
	await settle()
	check_page(ui)
	await capture("paired_coyote")

	# Hit output clamped to 60 and scaled proportionally.
	relay.sent.clear()
	check(link.trigger_hit(25.0), "c30 hit triggers output")
	var ops := parsed_ops(relay)
	check(ops.size() == 2 and ops[0].data.s == "c30" and ops[0].data.t == 4 and ops[0].data.v == 60 and ops[0].data.d == 1200, "c30 clamped SetTempIntensity")
	check(ops[1].data.t == 0 and ops[1].data.v == CoyoteWaves.frames_of(&"pulsating"), "c30 waveform payload")
	check(not link.trigger_hit(25.0), "throttle blocks repeat inside duration")
	link._hit_last_ms.clear()
	relay.sent.clear()
	check(link.trigger_hit(12.5) and parsed_ops(relay)[0].data.v == 40, "proportional hit scaling 50%")
	link._hit_last_ms.clear()
	relay.sent.clear()
	check(link.trigger_hit(1.0) and parsed_ops(relay)[0].data.v == 20, "min hit damage scale 25%")

	# Unselecting mode disables device output.
	tap(ui.buttons.mode_hit)
	await settle()
	check(not link.get_device_config("c30").enabled and link.get_device_config("c30").mode == link.Mode.NONE, "clearing mode disables c30")
	tap(ui.buttons.mode_hit)
	await settle()
	tap(ui.buttons.toggle_enabled)
	await settle()

	# Switch editing to OVC_1 (supports both HIT and EMPATHY) without affecting COYOTE_030!
	tap(ui.buttons["pick_ovc"])
	await settle()
	check(link.editing_slot == "ovc", "switched editing slot to OVC_1")
	check(link.get_device_config("c30").enabled and link.get_device_config("c30").mode == link.Mode.HIT, "c30 config remains active independently")
	check(not ui.buttons.mode_empathy.disabled and not ui.buttons.mode_hit.disabled, "OVC_1 enables both EMPATHY and HIT buttons")
	# Test OVC_1 in HIT mode (10-step rounding, OVC waveforms).
	tap(ui.buttons.mode_hit)
	await settle()
	tap(ui.buttons.toggle_enabled)
	await settle()
	tap(ui.buttons.ch0_toggle)
	link.set_channel_config("ovc", 0, "waveform", &"pinpoint")
	link.set_channel_config("ovc", 0, "strength", 70)
	await settle()
	check_page(ui)
	await capture("paired_ovc_hit")
	link._hit_last_ms.clear()
	relay.sent.clear()
	check(link.trigger_hit(14.0), "both c30 and ovc respond in HIT mode")
	var multi_hit := parsed_ops(relay)
	var ovc_hit_v := -1
	var ovc_wave_ok := false
	for op in multi_hit:
		if op.data.get("s") == "ovc" and op.data.get("t") == 4: ovc_hit_v = int(op.data.v)
		if op.data.get("s") == "ovc" and op.data.get("t") == 0: ovc_wave_ok = op.data.v == OvcWaves.frames_of(&"pinpoint")
	# 70 * (14/25) = 39.2 -> 39 -> rounded to multiple of 10 = 40.
	check(ovc_hit_v == 40 and ovc_wave_ok, "OVC_1 hit mode rounds to multiple of 10 (40) and uses OVC waveform")
	# Switch OVC_1 to EMPATHY mode.
	tap(ui.buttons.mode_empathy)
	await settle()
	tap(ui.buttons.ch1_toggle)
	# ch0: strongest toy, follow=true, cap=100 (clamped to device 80)
	link.set_channel_config("ovc", 0, "binding", &"strongest")
	link.set_channel_config("ovc", 0, "waveform", &"trapezoid")
	link.set_channel_config("ovc", 0, "cap", 100)
	link.set_channel_config("ovc", 0, "follow", true)
	# ch1: specific egg_1, follow=false (fixed cap), cap=50
	link.set_channel_config("ovc", 1, "binding", &"egg_1")
	link.set_channel_config("ovc", 1, "waveform", &"pinpoint")
	link.set_channel_config("ovc", 1, "cap", 50)
	link.set_channel_config("ovc", 1, "follow", false)
	await settle()
	check_page(ui)
	await capture("paired_ovc")

	# Empathy sync: nipples=1, wand=2 (strongest=2 -> 80*0.62=49.6 -> 50); egg_1=0 -> ch1 silent.
	relay.sent.clear()
	link.sync_vibration({"nipples": 1, "wand": 2})
	var eops := parsed_ops(relay)
	check(eops.size() == 2 and eops[0].data.s == "ovc" and eops[0].data.c == 0 and eops[0].data.v == 50 and eops[0].data.d == 1500, "OVC strongest follow band 2 -> rounded 50")
	check(eops[1].data.t == 0 and eops[1].data.v == OvcWaves.frames_of(&"trapezoid"), "OVC trapezoid waveform")

	# Repeat same tier within 1000ms -> no spam.
	relay.sent.clear()
	link.sync_vibration({"nipples": 1, "wand": 2})
	check(parsed_ops(relay).is_empty(), "OVC skips duplicate sync within refresh window")

	# Refresh after 1000ms -> resends cleanly.
	link._empathy_state["ovc:0"].ms -= 1100
	relay.sent.clear()
	link.sync_vibration({"nipples": 1, "wand": 2})
	check(parsed_ops(relay).size() == 2, "OVC refreshes after 1000ms")

	# egg_1 activates -> ch1 fixed cap 50; wand goes to 3 -> ch0=80.
	relay.sent.clear()
	link.sync_vibration({"nipples": 1, "wand": 3, "egg_1": 1})
	var both := parsed_ops(relay)
	check(both.size() == 4, "both OVC channels update independently")
	check(both[0].data.c == 0 and both[0].data.v == 80, "ch0 band 3 hits clamped device cap 80")
	check(both[2].data.c == 1 and both[2].data.v == 50, "ch1 fixed cap ignores band 1 and outputs 50")

	# Stop egg_1 only -> ch1 clears immediately, ch0 unchanged.
	relay.sent.clear()
	link.sync_vibration({"nipples": 1, "wand": 3})
	var clr := parsed_ops(relay)
	check(clr.size() == 2 and clr[0].m == "device.op.clear" and clr[0].data.s == "ovc" and clr[0].data.c == 1 and clr[1].data.t == 7 and clr[1].data.v == 0, "OVC clears stopped channel immediately")

	# Test buttons work for both COYOTE_030 and OVC_1.
	relay.sent.clear()
	check(link.send_test_pulse("ovc", 0) and parsed_ops(relay)[0].data.v == 80, "OVC test pulse uses clamped multiple-of-10 cap")
	relay.sent.clear()
	check(link.send_test_pulse("c30", 0) and parsed_ops(relay)[0].data.v == 60, "COYOTE_030 test pulse works while editing OVC")

	# Persistence round-trip for BOTH devices simultaneously.
	var reloaded := OfflineLink.new()
	reloaded.load_settings()
	check(reloaded.device_configs.has("c30") and reloaded.device_configs.has("ovc"), "persists both device configs")
	check(reloaded.device_configs["c30"].mode == reloaded.Mode.HIT and reloaded.device_configs["c30"].enabled and reloaded.device_configs["c30"].channels[0].strength == 80, "persists c30 hit config")
	check(reloaded.device_configs["ovc"].mode == reloaded.Mode.EMPATHY and reloaded.device_configs["ovc"].enabled and reloaded.device_configs["ovc"].channels[1].binding == &"egg_1" and not reloaded.device_configs["ovc"].channels[1].follow, "persists ovc empathy config")
	reloaded.free()

	# Muted channel stays labelled & testable; overheat blocks output.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "c30", "slotState": {"channelA": {"isMuted": true}}}]}})
	link._hit_last_ms.clear()
	relay.sent.clear()
	check(link.trigger_hit(25.0) and parsed_ops(relay).size() == 2, "muted channel still emits for app testing")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "c30", "slotState": {"channelA": {"comfortLimit": {"overheat": true}}}}]}})
	link._hit_last_ms.clear()
	relay.sent.clear()
	check(not link.trigger_hit(25.0) and parsed_ops(relay).is_empty(), "overheat blocks output")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "c30", "slotState": {"channelA": {"comfortLimit": {"overheat": false}}}}]}})

	# Play scene integration: damage_player -> c30, pause -> stop_output clears both.
	await back()
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await settle()
	var encounter = current_scene.get_node("PatrolEncounter")
	link._hit_last_ms.clear()
	relay.sent.clear()
	var lost: float = encounter.damage_player(14.0)
	check(lost > 0.0 and parsed_ops(relay).size() == 2 and parsed_ops(relay)[0].data.s == "c30" and parsed_ops(relay)[0].data.v == 45, "damage_player triggers c30 hit output scaled to 45")
	relay.sent.clear()
	await back()
	var pause = current_scene.get_node("Overlay/Location/PauseMenu")
	entry = pause.home.get_node("DevicePair")
	var pops := parsed_ops(relay)
	check(paused and pops.size() >= 1 and pops[0].m == "device.op.clear", "opening pause menu clears all active outputs")
	var stamp = current_scene.run_seconds
	tap(entry)
	await settle()
	ui = pause.get_node("DeviceMenu")
	relay.sent.clear()
	tap(ui.buttons.disconnect)
	check(link.phase == link.IDLE and link.devices.is_empty(), "disconnect clears session")
	check(relay.sent.all(func(packet):
		var p = JSON.parse_string(packet)
		if p.get("type") == "ping": return true
		return p.get("type") == "message" and p.data.m in ["device.op.clear", "device.op"] and (p.data.m == "device.op.clear" or p.data.data.t == 7)
	), "no active output frames on disconnect")
	await back()
	check(paused and pause.panel.visible and entry.text == "郊狼" and current_scene.run_seconds == stamp, "back stays paused")
	await back()
	check(not paused, "resume")
	unload_current_scene()
	await settle()
	_cleanup_cfg()
	print("DEVICE ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
