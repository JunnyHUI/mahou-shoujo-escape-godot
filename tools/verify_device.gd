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
	var fail_next := false
	func poll(): pass
	func get_ready_state(): return WebSocketPeer.STATE_OPEN
	func get_available_packet_count(): return 0
	func send_text(packet):
		if fail_next:
			fail_next = false
			return ERR_BUSY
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
				"channelA": {"intensityMax": 60, "isMuted": false, "comfortLimit": {"comfortMax": 65, "absoluteMax": 70, "overheat": false}},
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
	preload("res://factory/display_options.gd").shock_collar_enabled = true
	var slots := preload("res://player/player.gd").MOTOR_SLOTS
	check(link.TOY_BINDINGS.size() == slots.size()+2,"binding count includes strongest and shock_collar")
	for slot in slots:
		var index := link.toy_binding_index(slot)
		check(index > 0 and link._resolve_toy_band({String(slot):2},link.TOY_BINDINGS[index].id) == 2,"binding follows game slot "+String(slot))
	check(link.toy_binding_index(link.SHOCK_BINDING) > slots.size(), "binding includes shock_collar")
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
	check(link.device_configs.has("legacy_c30") and not link.device_configs["legacy_c30"].enabled and link.device_configs["legacy_c30"].duration_ms == 1500, "migrates legacy single-device config")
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
	check(link.channel_limit("c20", 0) == 0, "no output with unknown limit")

	# Deep merge slots.patch preserves intensityMax.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "c30", "props": {"intensityA": 15}},
	]}})
	await settle()
	check(link.devices["c30"].a == 15 and link.channel_limit("c30", 0) == 60, "deep merge preserves intensityMax")

	# Offline limits remain readable (matching official T-Rex Runner), while live output stays blocked.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "devices.snapshot", "devices": [
		{"slotId": "off", "name": "离线3.0", "type": "COYOTE_030",
			"props": {"power": 0, "connectState": "disconnected"},
			"slotState": {"hasDevice": false,
				"channelA": {"intensityMax": 0, "comfortLimit": {"comfortMax": null, "absoluteMax": 120}},
				"channelB": {"comfortLimit": {"absoluteMax": 90}}}},
	]}})
	check(link.devices["off"].confirmed == 0 and not link.device_ready("off"), "offline slot stays not ready for live output")
	check(link.channel_limit_reported("off", 0) == 120 and link.channel_limit("off", 1) == 90, "offline slot keeps readable absoluteMax and skips null comfortMax")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "off", "props": {"connectState": "disconnected"}},
	]}})
	check(link.channel_limit("off", 0) == 120, "repeated disconnected patch keeps offline limit")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "off", "slotState": {"channelA": {"comfortLimit": {"absoluteMax": 140}}}},
	]}})
	check(link.channel_limit("off", 0) == 140, "offline patch updates absoluteMax")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "off", "slotState": {"channelB": {"intensityMax": 55, "comfortLimit": null}}},
	]}})
	check(link.channel_limit("off", 1) == 55, "null comfortLimit does not discard intensityMax")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "off", "props": {"connectState": "connected"}},
	]}})
	check(link.devices["off"].confirmed == 0 and link.channel_limit("off", 0) == 140, "hasDevice=false still overrides connectState=connected while keeping readable offline limit")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "off", "props": {"connectState": "connected"}, "slotState": {"hasDevice": true}},
	]}})
	check(link.devices["off"].confirmed == 1 and link.channel_limit_reported("off", 0) == -1 and link.channel_limit("off", 0) == 0, "offline to online transition requires fresh limits")
	push_multi_devices()
	await settle()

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

	# Random strength (Option A: range [rand_min, max]) with deterministic seed.
	link.rng.seed = 12345
	check(not link.get_device_config("c30").channels[0].random and link.get_device_config("c30").channels[0].rand_min == 0, "random defaults off with min 0")
	link.set_channel_config("c30", 0, "random", true)
	link.set_channel_config("c30", 0, "rand_min", 20)
	var hit_vals := {}
	var hit_range_ok := true
	for _i in 12:
		link._hit_last_ms.clear()
		relay.sent.clear()
		if link.trigger_hit(25.0):
			var v := int(parsed_ops(relay)[0].data.v)
			hit_vals[v] = true
			if v < 20 or v > 60: hit_range_ok = false
		else:
			hit_range_ok = false
	check(hit_range_ok and hit_vals.size() >= 2, "c30 random hit stays in [20,60] and varies")
	# Hit mode scales by damage first (12.5/25 = 50% -> [10, 40]).
	var scaled_ok := true
	for _i in 12:
		link._hit_last_ms.clear()
		relay.sent.clear()
		if link.trigger_hit(12.5):
			var v := int(parsed_ops(relay)[0].data.v)
			if v < 10 or v > 40: scaled_ok = false
		else:
			scaled_ok = false
	check(scaled_ok, "c30 random hit scales range by damage first [10,40]")
	# Test button stays at full clamped upper bound (60) even with random enabled.
	relay.sent.clear()
	check(link.send_test_pulse("c30", 0) and parsed_ops(relay)[0].data.v == 60, "test button stays at upper bound when random enabled")
	# Capture random UI on COYOTE_030 hit mode & verify dual-thumb RangeSlider.
	link.set_editing_slot("c30")
	await settle()
	var rs = ui._ch_ui[0].slider
	check(rs.range_mode and rs.min_value == 20 and rs.max_value == 60, "dual-thumb slider reflects [20,60]")
	check(link.get_device_config("c30").channels[0].strength == 80, "slider configure preserves saved strength 80 above cap 60")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(rs._val_to_x(30), rs.size.y * 0.5)
	rs._gui_input(press)
	var rel := InputEventMouseButton.new()
	rel.button_index = MOUSE_BUTTON_LEFT
	rel.pressed = false
	rel.position = press.position
	rs._gui_input(rel)
	check(rs.min_value == 30 and link.get_device_config("c30").channels[0].rand_min == 30, "dragging min handle updates rand_min")
	link.set_channel_config("c30", 0, "rand_min", 20)
	link.set_channel_config("c30", 0, "strength", 80)
	await settle()
	check_page(ui)
	await capture("paired_coyote_random")
	# Empathy random on OVC_1: rerolls on band change, holds rolled value on refresh, always multiple of 10.
	link.set_editing_slot("ovc")
	link.set_channel_config("ovc", 0, "follow", false)
	link.set_channel_config("ovc", 0, "random", true)
	link.set_channel_config("ovc", 0, "rand_min", 20)
	link.sync_vibration({}) # clear first
	relay.sent.clear()
	link.sync_vibration({"wand": 2})
	var er_ops := parsed_ops(relay)
	var first_ovc_v := int(er_ops[0].data.v)
	check(first_ovc_v >= 20 and first_ovc_v <= 80 and first_ovc_v % 10 == 0, "OVC random empathy rolls multiple of 10 in [20,80]")
	link._empathy_state["ovc:0"].ms -= 1100
	relay.sent.clear()
	link.sync_vibration({"wand": 2})
	var refresh_v := int(parsed_ops(relay)[0].data.v)
	check(refresh_v == first_ovc_v, "OVC random empathy keeps rolled value on same-band refresh")
	var changed_vals := {first_ovc_v: true}
	for b in [3, 1, 2, 3, 1, 2]:
		relay.sent.clear()
		link.sync_vibration({"wand": b})
		var cv := int(parsed_ops(relay)[0].data.v)
		check(cv >= 20 and cv <= 80 and cv % 10 == 0, "OVC random empathy on band change valid multiple of 10")
		changed_vals[cv] = true
	check(changed_vals.size() >= 2, "OVC random empathy rerolls on band changes")
	await settle()
	check_page(ui)
	await capture("paired_ovc_random")
	# Restore deterministic settings for remaining persistence / damage checks.
	link.set_channel_config("c30", 0, "random", false)
	link.set_channel_config("ovc", 0, "random", false)
	link.set_channel_config("ovc", 0, "follow", true)

	# Persistence round-trip for BOTH devices simultaneously (including random fields).
	link.set_channel_config("c30", 0, "random", true)
	link.set_channel_config("c30", 0, "rand_min", 25)
	var reloaded := OfflineLink.new()
	reloaded.load_settings()
	check(reloaded.device_configs.has("c30") and reloaded.device_configs.has("ovc"), "persists both device configs")
	check(reloaded.device_configs["c30"].mode == reloaded.Mode.HIT and not reloaded.device_configs["c30"].enabled and reloaded.device_configs["c30"].channels[0].strength == 80, "persists c30 hit config")
	check(reloaded.device_configs["c30"].channels[0].random and reloaded.device_configs["c30"].channels[0].rand_min == 25, "persists random toggle and rand_min")
	check(reloaded.device_configs["ovc"].mode == reloaded.Mode.EMPATHY and not reloaded.device_configs["ovc"].enabled and reloaded.device_configs["ovc"].channels[1].binding == &"egg_1" and not reloaded.device_configs["ovc"].channels[1].follow, "persists ovc empathy config")
	reloaded.free()
	link.set_channel_config("c30", 0, "random", false)

	# A/B channel sync (Option A: merged A+B row, identical rolled values clamped per channel).
	check(not link.get_device_config("c30").ab_sync and not link.get_device_config("ovc").ab_sync, "ab_sync defaults off")
	link.set_editing_slot("c30")
	await settle()
	tap(ui.buttons.ab_sync)
	await settle()
	check(link.get_device_config("c30").ab_sync and ui._ch_ui.size() == 1 and ui.buttons.ch0_toggle.text.contains("A+B"), "ab_sync hides B row and shows A+B")
	check(link.get_device_config("c30").channels[1].waveform == &"pulsating" and link.get_device_config("c30").channels[1].strength == 80, "ab_sync mirrors A to B immediately")
	link.set_channel_config("c30", 1, "strength", 11)
	check(link.get_device_config("c30").channels[1].strength == 80, "direct B write ignored while synced")
	link.set_channel_config("c30", 0, "random", true)
	link.set_channel_config("c30", 0, "rand_min", 20)
	var sync_hit_ok := true
	for _i in 8:
		link._hit_last_ms.clear()
		relay.sent.clear()
		if link.trigger_hit(25.0):
			var sops := parsed_ops(relay)
			var va := -1
			var vb := -1
			for op in sops:
				if op.data.t == 4 and op.data.c == 0: va = int(op.data.v)
				if op.data.t == 4 and op.data.c == 1: vb = int(op.data.v)
			if va < 20 or vb != mini(va, 50): sync_hit_ok = false
		else:
			sync_hit_ok = false
	check(sync_hit_ok, "synced hit rolls one shared value clamped to B cap 50")
	relay.sent.clear()
	check(link.send_test_pulse("c30", 0), "synced test pulse succeeds")
	var t_ops := parsed_ops(relay)
	check(t_ops.size() == 4 and t_ops[0].data.c == 0 and t_ops[0].data.v == 60 and t_ops[2].data.c == 1 and t_ops[2].data.v == 50, "synced test pulse fires both A and B")
	await settle()
	check_page(ui)
	await capture("paired_coyote_ab_sync")

	# OVC_1 empathy sync: identical value on A (cap 80) and B (cap 100), dual clear on stop.
	link.set_editing_slot("ovc")
	await settle()
	tap(ui.buttons.ab_sync)
	await settle()
	link.set_channel_config("ovc", 0, "follow", false)
	link.set_channel_config("ovc", 0, "random", true)
	link.set_channel_config("ovc", 0, "rand_min", 20)
	link.sync_vibration({})
	relay.sent.clear()
	link.sync_vibration({"wand": 2})
	var oe_ops := parsed_ops(relay)
	var ova := -1
	var ovb := -1
	for op in oe_ops:
		if op.data.t == 4 and op.data.c == 0: ova = int(op.data.v)
		if op.data.t == 4 and op.data.c == 1: ovb = int(op.data.v)
	check(ova >= 20 and ova <= 80 and ova % 10 == 0 and ova == ovb, "synced OVC empathy sends identical multiple-of-10 value to A and B")
	relay.sent.clear()
	link.sync_vibration({})
	var oc_ops := parsed_ops(relay)
	check(oc_ops.size() >= 2 and oc_ops[0].m == "device.op.clear", "synced OVC stop clears device")
	await settle()
	check_page(ui)
	await capture("paired_ovc_ab_sync")

	# Persist ab_sync round-trip & restore independent state for remaining checks.
	var re_ab := OfflineLink.new()
	re_ab.load_settings()
	check(re_ab.device_configs["c30"].ab_sync and re_ab.device_configs["ovc"].ab_sync, "persists ab_sync flag")
	re_ab.free()
	link.set_ab_sync("c30", false)
	link.set_ab_sync("ovc", false)
	check(link.get_device_config("c30").channels[1].strength == 80, "disabling ab_sync retains mirrored B settings")
	link.set_channel_config("c30", 0, "random", false)
	link.set_channel_config("c30", 1, "enabled", false)
	link.set_channel_config("ovc", 0, "random", false)
	link.set_channel_config("ovc", 0, "follow", true)

	# Shock collar empathy binding (Option A: discrete pulse using game FLASH_TIME duration).
	var shock_ms := link.shock_pulse_ms()
	check(shock_ms == 350, "shock pulse duration follows ShockCollar.FLASH_TIME (350ms)")
	# Verify switching binding from active vibrating toy to shock_collar clears previous vibration.
	link.set_channel_config("ovc", 0, "binding", &"wand")
	link.set_channel_config("ovc", 0, "cap", 80)
	link.set_channel_config("ovc", 0, "follow", true)
	link.set_channel_config("ovc", 1, "enabled", false)
	link.sync_vibration({"wand": 2})
	relay.sent.clear()
	link.set_channel_config("ovc", 0, "binding", link.SHOCK_BINDING)
	var sw_clr := parsed_ops(relay)
	check(sw_clr.size() >= 1 and sw_clr[0].m == "device.op.clear", "switching binding to shock_collar clears prior vibration")
	# OVC_1 follow=true tiers 1/2/3 round to multiples of 10 with duration=shock_ms.
	link.set_channel_config("ovc", 0, "waveform", &"pinpoint")
	link.set_channel_config("ovc", 0, "random", false)
	relay.sent.clear()
	Options.shock_collar_enabled = false
	check(not link.trigger_shock(1) and parsed_ops(relay).is_empty(), "disabled module blocks collar pulses")
	Options.shock_collar_enabled = true
	check(link.trigger_shock(1), "OVC_1 shock tier 1 triggers")
	var sh1 := parsed_ops(relay)
	check(sh1.size() == 2 and sh1[0].data.s == "ovc" and sh1[0].data.v == 20 and sh1[0].data.d == shock_ms and sh1[1].data.v == OvcWaves.frames_of(&"pinpoint"), "OVC_1 shock tier 1 (80*0.28=22.4->20) uses 350ms")
	relay.sent.clear()
	check(link.trigger_shock(2) and parsed_ops(relay)[0].data.v == 50, "OVC_1 shock tier 2 (80*0.62=49.6->50)")
	relay.sent.clear()
	check(link.trigger_shock(3) and parsed_ops(relay)[0].data.v == 80, "OVC_1 shock tier 3 hits cap 80")
	# sync_vibration({}) must NOT clear shock_collar channel.
	relay.sent.clear()
	link.sync_vibration({})
	check(parsed_ops(relay).is_empty(), "sync_vibration({}) does not clear shock_collar pulse")
	# Option A: strongest channel ignores shock_collar discharges.
	link.set_channel_config("ovc", 1, "enabled", true)
	link.set_channel_config("ovc", 1, "binding", &"strongest")
	relay.sent.clear()
	check(link.trigger_shock(3), "trigger_shock ignores strongest-bound ch1")
	var only_ch0 := parsed_ops(relay)
	check(only_ch0.size() == 2 and only_ch0[0].data.c == 0, "only shock_collar-bound ch0 fires")
	# follow=false fixed cap + random multiple-of-10 on OVC_1.
	link.set_channel_config("ovc", 0, "follow", false)
	link.set_channel_config("ovc", 0, "random", true)
	link.set_channel_config("ovc", 0, "rand_min", 20)
	var sh_rand_ok := true
	for _i in 8:
		relay.sent.clear()
		if link.trigger_shock(2):
			var sv := int(parsed_ops(relay)[0].data.v)
			if sv < 20 or sv > 80 or sv % 10 != 0: sh_rand_ok = false
		else:
			sh_rand_ok = false
	check(sh_rand_ok, "OVC_1 random shock stays multiple of 10 in [20,80]")
	# ab_sync with shock_collar fires identical value to both channels (clamped per channel).
	link.set_ab_sync("ovc", true)
	relay.sent.clear()
	check(link.trigger_shock(2), "ab_sync shock triggers both channels")
	var sab := parsed_ops(relay)
	var sva := -1
	var svb := -1
	for op in sab:
		if op.data.t == 4 and op.data.c == 0: sva = int(op.data.v)
		if op.data.t == 4 and op.data.c == 1: svb = int(op.data.v)
	check(sva >= 20 and sva <= 80 and sva % 10 == 0 and sva == svb, "ab_sync shock sends identical value to A and B")
	link.set_ab_sync("ovc", false)
	link.set_channel_config("ovc", 1, "enabled", false)
	# COYOTE_030 in HIT mode must NOT respond to trigger_shock.
	link.set_channel_config("ovc", 0, "enabled", false)
	relay.sent.clear()
	check(not link.trigger_shock(2) and parsed_ops(relay).is_empty(), "HIT mode c30 does not respond to shock collar")
	# Persistence round-trip for shock_collar binding.
	link.set_channel_config("ovc", 0, "enabled", true)
	var re_sh := OfflineLink.new()
	re_sh.load_settings()
	check(re_sh.device_configs["ovc"].channels[0].binding == link.SHOCK_BINDING, "persists shock_collar binding")
	re_sh.free()
	# Mute / overheat block trigger_shock.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "ovc", "slotState": {"channelA": {"isMuted": true}}}]}})
	relay.sent.clear()
	check(not link.trigger_shock(2) and parsed_ops(relay).is_empty(), "muted channel blocks shock collar pulse")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "ovc", "slotState": {"channelA": {"isMuted": false, "comfortLimit": {"overheat": true}}}}]}})
	link.set_device_enabled("ovc", true)
	relay.sent.clear()
	check(not link.trigger_shock(2) and parsed_ops(relay).is_empty(), "overheat blocks shock collar pulse")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "ovc", "slotState": {"channelA": {"comfortLimit": {"overheat": false}}}}]}})
	link.set_device_enabled("ovc", true)
	# Restore OVC_1 defaults for remaining checks (keep ovc ch0 shock_collar ready for play-scene test).
	link.set_channel_config("ovc", 0, "random", false)
	link.set_channel_config("ovc", 0, "follow", true)
	link.set_channel_config("ovc", 1, "enabled", false)
	link.set_channel_config("ovc", 1, "binding", &"egg_1")
	link.set_channel_config("ovc", 1, "follow", false)

	# Capture empathy UI showing 电击项圈 binding.
	link.set_editing_slot("ovc")
	await settle()
	check_page(ui)
	await capture("paired_ovc_shock_collar")

	# Both mute and overheat block output.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "c30", "slotState": {"channelA": {"isMuted": true}}}]}})
	link._hit_last_ms.clear()
	relay.sent.clear()
	check(not link.trigger_hit(25.0) and not link.send_test_pulse("c30",0) and parsed_ops(relay).is_empty(), "muted channel blocks automatic and test output")
	check(not link.get_device_config("c30").enabled,"mute disarms device")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "c30", "slotState": {"channelA": {"isMuted": false,"comfortLimit": {"overheat": true}}}}]}})
	link._hit_last_ms.clear()
	relay.sent.clear()
	link.set_device_enabled("c30",true)
	check(not link.trigger_hit(25.0) and parsed_ops(relay).is_empty(), "overheat blocks output")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "c30", "slotState": {"channelA": {"comfortLimit": {"overheat": false}}}}]}})

	link.set_device_enabled("c30",true)
	check(not link.send_test_pulse("c30",1),"disabled channel cannot send tests")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","slotState":{"channelA":{"comfortLimit":{"comfortMax":31}}}}]}})
	check(link.channel_limit("c30",0) == 31,"lowest reported limit wins")
	relay.sent.clear()
	check(link.send_test_pulse("c30",0) and parsed_ops(relay)[0].data.v == 31,"test obeys comfort limit")
	# Raising limits via partial slots.patch follows upward instead of pinning to stale lower fields.
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","slotState":{"channelA":{"intensityMax":65}}}]}})
	check(link.channel_limit("c30",0) == 65,"raising intensityMax clears stale lower comfortMax")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","slotState":{"channelA":{"comfortLimit":{"comfortMax":40,"absoluteMax":40}}}}]}})
	check(link.channel_limit("c30",0) == 40,"lowering comfort+absolute updates limit down to 40")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","slotState":{"channelA":{"comfortLimit":{"absoluteMax":80}}}}]}})
	check(link.channel_limit("c30",0) == 80,"raising absoluteMax in simple/default mode follows upward to 80")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","slotState":{"channelA":{"comfortLimit":{"mode":"complex","comfortMax":35,"absoluteMax":90}}}}]}})
	check(link.channel_limit("c30",0) == 35,"complex mode respects comfortMax below absoluteMax")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","slotState":{"channelA":{"comfortLimit":{"absoluteMax":110}}}}]}})
	check(link.channel_limit("c30",0) == 35,"complex mode keeps comfortMax when only absoluteMax rises")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","slotState":{"channelA":{"intensityMax":60,"comfortLimit":{"comfortMax":65,"absoluteMax":70}}}}]}})
	check(link.channel_limit("c30",0) == 60,"restores c30 limit to 60")
	tap(ui.buttons.stop)
	await settle()
	relay.sent.clear()
	link.sync_vibration({"wand":3})
	check(not link.trigger_hit(25) and not link.send_test_pulse("c30",0) and parsed_ops(relay).is_empty(),"manual stop persists across empathy, hit and test")
	check(not link.get_device_config("c30").enabled and not link.get_device_config("ovc").enabled,"stop disables every device")
	link.set_device_enabled("c30",true)
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","props":{"connectState":"disconnected"},"slotState":{"hasDevice":true}}]}})
	link.set_device_enabled("c30",true)
	relay.sent.clear()
	check(not link.get_device_config("c30").enabled and not link.trigger_hit(25) and parsed_ops(relay).is_empty(),"disconnect wins over contradictory presence")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"c30","props":{"connectState":"connected"}}]}})
	link.set_device_enabled("c30",true)
	check(not link.trigger_hit(25) and not link.send_test_pulse("c30",0) and parsed_ops(relay).is_empty(),"reconnect needs fresh limits")
	push_multi_devices()
	check(not link.get_device_config("c30").enabled,"snapshot cannot rearm a slot")
	link.set_device_enabled("c30",true)

	relay.sent.clear()
	relay.fail_next = true
	check(not link.send_test_pulse("c30",0) and not link.get_device_config("c30").enabled,"failed send disarms slot")
	check(parsed_ops(relay).all(func(op): return op.m == "device.op.clear" or op.data.t == 7),"no waveform after failed intensity")
	link.set_device_enabled("c30",true)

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
	# Play scene shock collar integration -> ovc ch0 bound to shock_collar.
	link.set_device_enabled("ovc", true)
	var actor = current_scene.get_node("Player")
	actor.body.equip_binding(&"neck", actor.Body.Binding.Kind.SHOCK_COLLAR)
	relay.sent.clear()
	actor._collar_shock(2)
	var sc_ops := parsed_ops(relay)
	check(sc_ops.size() == 2 and sc_ops[0].data.s == "ovc" and sc_ops[0].data.c == 0 and sc_ops[0].data.v == 50 and sc_ops[0].data.d == shock_ms, "player _collar_shock(2) triggers OVC_1 empathy pulse 50/350ms")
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
