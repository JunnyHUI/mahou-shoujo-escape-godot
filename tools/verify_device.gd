extends "res://tools/touch_input.gd"

# Exercise the real UI and protocol without contacting a relay or a physical device.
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
const ID := "00000000-0000-4000-8000-000000000000"

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	checks += 1
	if not ok:
		errors += 1
		push_error("Device: " + message)

func frame(data: Dictionary):
	link.receive_frame(JSON.stringify(data).to_utf8_buffer(),Time.get_ticks_msec())

func settle():
	for i in 4: await process_frame

func check_page(ui):
	for label in ui.labels.values():
		check(ui.panel.get_global_rect().encloses(label.get_global_rect()),"label fits panel: "+label.name)
		check(label.get_line_count()<=label.get_visible_line_count(),"text fits: "+label.text.left(8))

func back():
	current_scene.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()

func capture(name: String):
	if DisplayServer.get_name() == "headless" or not OS.has_environment("DEVICE_TEST_DIR"): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("DEVICE_TEST_DIR").path_join(name+".png"))

func connect_menu(ui):
	var before := link.attempts
	check(not ui.buttons.has("v3") and not ui.buttons.has("v4"), "no version selector buttons")
	if not ui.reading:
		tap(ui.buttons.read)
	for i in 3:
		await settle()
		check_page(ui)
		check(link.attempts==before and ui.buttons["continue"].disabled, "confirmation required")
		check(link.acknowledged==i and not link.accept_page(i+1),"ordered confirmation")
		if i==1: await capture("safety")
		tap(ui.buttons.confirm)
		tap(ui.buttons["continue"])
	check(link.attempts==before+1 and link.phase==link.CONNECTING, "connect after consent")
	link.connection = Relay.new()
	# V3 frames must be ignored on the V4-only link.
	frame({"type":"bind","clientId":ID,"targetId":""})
	check(link.phase==link.CONNECTING and link.local_id.is_empty(), "ignore v3 bind handshake")
	frame({"type":"hello","clientId":ID})
	await settle()
	check(link.phase==link.SCAN and ui.code and ui.code.texture and ui.labels.has("timer"), "visible QR with timeout")
	check_page(ui)
	await capture("qr4")
	var qr: String = link.qr_value()
	check(qr.contains(ID),"QR session identifier")
	var expected_url := (link.RELAY + "?tid=" + ID).uri_encode()
	check(qr.contains("url=" + expected_url) and not qr.contains("/v4/?") and not qr.contains("DGLAB-SOCKET"), "v4 QR avoids trailing slash 404")

func run():
	var original := root.get_node("DeviceLink")
	root.remove_child(original)
	original.free()
	link.name="DeviceLink"
	root.add_child(link)
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await settle()
	var title = current_scene
	var entry = title.get_node("Menu/DevicePair")
	check(not link.start() and not link.attempts and not link.is_processing(),"idle on startup")
	tap(entry)
	await settle()
	var ui = title.get_node("DeviceMenu")
	check(not title.get_node("Menu").visible and link.attempts==0,"title opens offline")
	check(ui.reading and ui.labels.title.text=="郊狼" and not ui.labels.has("hint"),"unpaired opens directly to safety with clean title")
	check_page(ui)
	tap(ui.buttons.confirm)
	tap(ui.buttons["continue"])
	await back()
	check(entry.is_visible_in_tree() and link.acknowledged==0 and link.attempts==0,"back cancels consent")
	tap(entry)
	await settle()
	ui = title.get_node("DeviceMenu")
	await connect_menu(ui)
	var old_relay = link.connection
	check(link.expired(link.deadline) and link.qr_value().is_empty(),"expired session deleted")
	check(old_relay.sent.is_empty(),"no outbound frames before ping")
	await settle()
	check(not ui.reading and ui.labels.has("notice") and ui.buttons.has("read"),"expiry shows notice panel")
	check_page(ui)
	await connect_menu(ui)
	var relay = link.connection
	link.poll(link.next_ping)
	check(not relay.sent.is_empty(),"v4 heartbeat")
	frame({"type":"pong"})
	frame({"type":"client_attached","clientId":"phone"})
	# V3 status frames must be ignored even while paired.
	frame({"type":"msg","clientId":"phone","targetId":ID,"message":"strength-4+8+30+40"})
	check(link.devices.is_empty(),"ignore v3 status message")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"devices.snapshot","devices":[{"slotId":"test","type":"COYOTE_030","props":{"intensityA":7,"intensityB":9,"connectState":"connected"}}]}})
	await settle()
	check(ui.labels.reported.text.contains("A 7  /  B 9"),"v4 reports")
	check_page(ui)
	await capture("paired")
	tap(ui.buttons.again)
	await settle()
	check(ui.reading and link.phase==link.IDLE and link.acknowledged==0,"again enters safety directly")
	await connect_menu(ui)
	relay = link.connection
	frame({"type":"client_attached","clientId":"phone"})
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"devices.snapshot","devices":[{"slotId":"test","type":"COYOTE_030","props":{"intensityA":7,"intensityB":9,"connectState":"connected"}}]}})
	await settle()
	await back()
	check(entry.is_visible_in_tree() and entry.text.contains("✓") and link.phase==link.PAIRED,"retain paired session")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await settle()
	await back()
	var pause = current_scene.get_node("Overlay/Location/PauseMenu")
	entry = pause.home.get_node("DevicePair")
	check(paused and entry.is_visible_in_tree() and entry.text.contains("✓"),"paired pause entry")
	var stamp = current_scene.run_seconds
	tap(entry)
	await settle()
	ui = pause.get_node("DeviceMenu")
	frame({"type":"message","clientId":"phone","data":{"t":"ev","ev":"slots.patch","slots":[{"slotId":"test","slotState":{"hasDevice":false}}]}})
	await settle()
	check(ui.labels.reported.text.contains("设备未连接") and not ui.labels.reported.text.contains("A 7"),"stale values cleared while paused")
	tap(ui.buttons.disconnect)
	check(link.phase==link.IDLE and link.devices.is_empty() and link.peer_id.is_empty() and link.local_id.is_empty() and not link.is_processing(),"disconnect clears state")
	check(relay.sent.all(func(packet):return packet=='{"type":"ping"}'),"no control messages")
	await back()
	check(paused and pause.panel.visible and entry.text=="郊狼" and current_scene.run_seconds==stamp,"back stays paused")
	tap(entry)
	await settle()
	ui = pause.get_node("DeviceMenu")
	await connect_menu(ui)
	for i in 3:link.poll(link.next_ping)
	check(link.expired(link.next_ping) and link.qr_value().is_empty(),"missing pong clears session")
	await settle()
	await connect_menu(ui)
	await back()
	check(paused and link.phase==link.IDLE and link.qr_value().is_empty(),"back cancels pending QR")
	await back()
	check(not paused,"resume")
	unload_current_scene()
	await settle()
	print("DEVICE ", checks, " checks ", errors, " errors")
	quit(int(errors>0))
