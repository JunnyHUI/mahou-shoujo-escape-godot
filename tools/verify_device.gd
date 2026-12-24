extends "res://tools/touch_input.gd"

# Exercise the real UI, V4 protocol, persistence, and hit-mode output without contacting a relay or hardware.
const Options := preload("res://factory/display_options.gd")
const Waveforms := preload("res://factory/device/coyote_waveforms.gd")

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
	# V3 frames must be ignored on the V4-only link.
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
		{"slotId": "c20", "name": "旧款2.0", "type": "COYOTE_020",
			"props": {"power": 40, "intensityA": 0, "intensityB": 0, "connectState": "connected"},
			"slotState": {"hasDevice": true}},
		{"slotId": "ovc", "name": "负鼠", "type": "OVC_1",
			"props": {"intensityA": 12, "intensityB": 0, "connectState": "connected"},
			"slotState": {"hasDevice": true}},
		{"slotId": "bmtr", "name": "灵猫", "type": "BMTR_1",
			"props": {"pressure": 35, "connectState": "connected"},
			"slotState": {"hasDevice": true}},
	]}})

func run():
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
	check(not link.output_enabled and link.mode == link.Mode.NONE, "safe defaults before setup")
	tap(entry)
	await settle()
	var ui = title.get_node("DeviceMenu")
	check(not title.get_node("Menu").visible and link.attempts == 0, "title opens offline")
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
	# V3 status frames must be ignored even while paired.
	frame({"type": "msg", "clientId": "phone", "targetId": ID, "message": "strength-4+8+30+40"})
	check(link.devices.is_empty(), "ignore v3 status message")
	push_multi_devices()
	await settle()
	check(ui.buttons.has("mode_empathy") and ui.buttons.mode_empathy.disabled, "empathy mode placeholder disabled")
	check(ui.buttons.has("mode_hit") and ui.buttons.has("toggle_enabled") and ui.buttons.has("stop"), "hit mode controls present")
	check(ui._device_rows.size() == 4, "all 4 device types listed")
	check(ui.buttons.has("pick_c30") and not ui.buttons.has("pick_c20") and not ui.buttons.has("pick_ovc"), "only COYOTE_030 selectable")
	check(link.channel_limit("c30", 0) == 60 and link.channel_limit("c30", 1) == 50, "reads reported intensityMax")
	check(link.channel_limit("c20", 0) == link.DEFAULT_LIMIT, "default limit 100 when unreported")
	# Partial slots.patch must deep-merge without dropping channelA.intensityMax.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "c30", "props": {"intensityA": 15}},
	]}})
	await settle()
	check(link.devices["c30"].a == 15 and link.channel_limit("c30", 0) == 60, "deep merge preserves intensityMax")
	check(not link.trigger_hit(20.0) and parsed_ops(relay).is_empty(), "disabled default emits no device.op")

	# Must select a mode before enabling output.
	check(ui.buttons.toggle_enabled.disabled, "enable toggle disabled until mode selected")
	link.set_output_enabled(true)
	check(not link.output_enabled, "cannot enable output without mode")

	# Select hit mode + enable switch + configure channel A (strength 80 > cap 60 -> clamped to 60).
	check(ui.labels.bound.text == "已配对", "paired label omits DG-LAB 4 suffix")
	tap(ui.buttons.mode_hit)
	await settle()
	check(not ui.buttons.toggle_enabled.disabled, "enable toggle unlocked after selecting mode")
	tap(ui.buttons.toggle_enabled)
	tap(ui.buttons.ch0_toggle)
	link.set_channel_config(0, "waveform", &"pulsating")
	link.set_channel_config(0, "strength", 80)
	link.set_hit_duration_ms(1200)
	await settle()
	check_page(ui)
	await capture("paired")

	# Unselecting mode automatically disables output.
	tap(ui.buttons.mode_hit)
	await settle()
	check(link.mode == link.Mode.NONE and not link.output_enabled and ui.buttons.toggle_enabled.disabled, "clearing mode disables output")
	tap(ui.buttons.mode_hit)
	tap(ui.buttons.toggle_enabled)
	await settle()

	# 100% hit (damage 25) -> clamped to cap 60.
	relay.sent.clear()
	check(link.trigger_hit(25.0), "hit triggers output")
	var ops := parsed_ops(relay)
	check(ops.size() == 2, "sends temp intensity + waveform for enabled ch0 only")
	check(ops[0].m == "device.op" and ops[0].data.t == 4 and ops[0].data.c == 0 and ops[0].data.v == 60 and ops[0].data.d == 1200 and ops[0].data.im == true, "clamped SetTempIntensity payload")
	check(ops[1].m == "device.op" and ops[1].data.t == 0 and ops[1].data.c == 0 and ops[1].data.v == Waveforms.frames_of(&"pulsating") and ops[1].data.im == true, "AppendPulseData waveform payload")
	# Throttling blocks rapid repeat (e.g. continuous box ticks).
	check(not link.trigger_hit(25.0), "throttle blocks repeat inside duration")
	# Test button bypasses throttle and sends 1000ms at full clamped strength.
	relay.sent.clear()
	check(link.send_test_pulse(0), "test button sends pulse")
	var test_ops := parsed_ops(relay)
	check(test_ops.size() == 2 and test_ops[0].data.d == 1000 and test_ops[0].data.v == 60, "test pulse uses 1000ms clamped strength")

	# Damage scaling: 50% (12.5 / 25) of 80 = 40 (<= cap 60); tiny damage 1 -> min scale 0.25 -> 20.
	link.last_hit_ms = -100000
	relay.sent.clear()
	check(link.trigger_hit(12.5), "scaled medium hit")
	check(parsed_ops(relay)[0].data.v == 40, "proportional scaling 50%")
	link.last_hit_ms = -100000
	relay.sent.clear()
	check(link.trigger_hit(1.0), "scaled tiny hit")
	check(parsed_ops(relay)[0].data.v == 20, "min damage scale 25%")

	# Muted channel stays labelled [静音] but does not block sending (App handles mute state during testing).
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "c30", "slotState": {"channelA": {"isMuted": true}}},
	]}})
	await settle()
	check(ui._ch_ui[0].value.text.contains("[静音]") and not ui._ch_ui[0].test.disabled, "muted channel shows tag and stays testable")
	link.last_hit_ms = -100000
	relay.sent.clear()
	check(link.trigger_hit(25.0) and parsed_ops(relay).size() == 2, "muted channel still emits for app testing")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "c30", "slotState": {"channelA": {"isMuted": false}}},
	]}})
	# Overheat still blocks output for hardware safety.
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "c30", "slotState": {"channelA": {"comfortLimit": {"overheat": true}}}},
	]}})
	link.last_hit_ms = -100000
	relay.sent.clear()
	check(not link.trigger_hit(25.0) and parsed_ops(relay).is_empty(), "overheat channel blocked")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [
		{"slotId": "c30", "slotState": {"channelA": {"comfortLimit": {"overheat": false}}}},
	]}})

	# Persistence round-trip check.
	var reloaded := OfflineLink.new()
	reloaded.load_settings()
	check(reloaded.output_enabled and reloaded.mode == reloaded.Mode.HIT and reloaded.target_slot == "c30" and reloaded.hit_duration_ms == 1200, "persists enabled, mode, target, duration")
	check(reloaded.hit_channels[0].enabled and reloaded.hit_channels[0].strength == 80 and reloaded.hit_channels[0].waveform == &"pulsating", "persists channel config")
	reloaded.free()

	# Stop button sends clear + SetIntensity 0.
	relay.sent.clear()
	tap(ui.buttons.stop)
	var stop_ops := parsed_ops(relay)
	check(stop_ops.size() == 3 and stop_ops[0].m == "device.op.clear" and stop_ops[1].data.t == 7 and stop_ops[1].data.v == 0 and stop_ops[2].data.t == 7 and stop_ops[2].data.v == 0, "stop_output clears and zeroes A/B")

	# Enter play scene and confirm damage_player() triggers DeviceLink and pausing calls stop_output().
	await back()
	check(entry.is_visible_in_tree() and entry.text.contains("✓") and link.phase == link.PAIRED, "retain paired session")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await settle()
	var encounter = current_scene.get_node("PatrolEncounter")
	link.last_hit_ms = -100000
	relay.sent.clear()
	var lost: float = encounter.damage_player(14.0)
	check(lost > 0.0 and parsed_ops(relay).size() == 2, "damage_player triggers V4 hit output")
	check(parsed_ops(relay)[0].data.v == 45, "drone 14 damage scales strength 80 -> 45")
	relay.sent.clear()
	await back()
	var pause = current_scene.get_node("Overlay/Location/PauseMenu")
	entry = pause.home.get_node("DevicePair")
	check(paused and entry.is_visible_in_tree() and entry.text.contains("✓"), "paired pause entry")
	check(parsed_ops(relay).size() >= 1 and parsed_ops(relay)[0].m == "device.op.clear", "opening pause menu clears active output")
	var stamp = current_scene.run_seconds
	tap(entry)
	await settle()
	ui = pause.get_node("DeviceMenu")
	frame({"type": "message", "clientId": "phone", "data": {"t": "ev", "ev": "slots.patch", "slots": [{"slotId": "c30", "slotState": {"hasDevice": false}}]}})
	await settle()
	check(ui._device_rows["c30"].text.contains("未连接"), "disconnected device marked in list")
	check(not ui._ch_ui[0].test.disabled, "test button stays enabled when device disconnected for app testing")
	link.last_hit_ms = -100000
	relay.sent.clear()
	check(link.send_test_pulse(0) and parsed_ops(relay).size() == 2, "allows test pulse when device disconnected")
	link.last_hit_ms = -100000
	relay.sent.clear()
	check(link.trigger_hit(25.0) and parsed_ops(relay).size() == 2, "allows hit output when device disconnected")
	relay.sent.clear()
	tap(ui.buttons.disconnect)
	check(link.phase == link.IDLE and link.devices.is_empty() and link.peer_id.is_empty() and link.local_id.is_empty() and not link.is_processing(), "disconnect clears session")
	check(relay.sent.all(func(packet):
		var p = JSON.parse_string(packet)
		if p.get("type") == "ping": return true
		return p.get("type") == "message" and p.data.m in ["device.op.clear", "device.op"] and (p.data.m == "device.op.clear" or p.data.data.t == 7)
	), "no active shock frames on disconnect")
	await back()
	check(paused and pause.panel.visible and entry.text == "郊狼" and current_scene.run_seconds == stamp, "back stays paused")
	tap(entry)
	await settle()
	ui = pause.get_node("DeviceMenu")
	await connect_menu(ui)
	for i in 3: link.poll(link.next_ping)
	check(link.expired(link.next_ping) and link.qr_value().is_empty(), "missing pong clears session")
	await settle()
	await connect_menu(ui)
	await back()
	check(paused and link.phase == link.IDLE and link.qr_value().is_empty(), "back cancels pending QR")
	await back()
	check(not paused, "resume")
	unload_current_scene()
	await settle()
	_cleanup_cfg()
	print("DEVICE ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
