extends Node
# Adapted from haimian667's PR #4 (065593e73648), multiplayer/device/device_link.gd.
# Extended to DG-LAB 4 (V4) device listing, persistent output settings, and clamped COYOTE_030 hit output.
signal pairing_changed(paired: bool)
signal devices_changed

const Options := preload("res://factory/display_options.gd")
const Waveforms := preload("res://factory/device/coyote_waveforms.gd")

const RELAY = "wss://trex.dungeon-lab.cn/v4"
const SAFETY_PAGES = 3
const SCAN_MS = 90000
const MAX_FRAME = 32768
const DEFAULT_LIMIT = 100
const MAX_LIMIT = 200
const REF_DAMAGE = 25.0
const MIN_DAMAGE_SCALE = 0.25
const MIN_DURATION_MS = 500
const MAX_DURATION_MS = 3000
const TEST_DURATION_MS = 1000
const LOST = "配对已断开，请检查网络或 App 后重新扫码。"
const DEVICE_LABELS := {
	"COYOTE_030": "郊狼 3.0",
	"COYOTE_020": "郊狼 2.0",
	"OVC_1": "负鼠 1.0",
	"PANTHER_1": "豹走棒 1.0",
	"BMTR_1": "灵猫 1.0",
}

enum { IDLE, CONNECTING, SCAN, PAIRED }
enum Mode { NONE, EMPATHY, HIT }

var phase = IDLE
var acknowledged = 0
var connection
var local_id = ""
var peer_id = ""
var notice = ""
var deadline = 0
var last_packet = 0
var next_ping = 0
var missed = 0
var devices = {}
var last_status = 0

# Persisted user output configuration (saved via display_options.gd, separate from ephemeral pairing IDs).
var output_enabled := false
var mode: int = Mode.NONE
var target_slot := ""
var hit_duration_ms := 1000
var hit_channels: Array[Dictionary] = [
	{"enabled": false, "strength": 0, "waveform": &"pulse"},
	{"enabled": false, "strength": 0, "waveform": &"pulse"},
]
var last_hit_ms := -100000
var last_op_error := ""
var output_active := false
var _req_counter := 0
var _loaded_path := ""


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)
	load_settings()


func _process(_delta: float) -> void:
	poll(Time.get_ticks_msec())


func _exit_tree() -> void:
	reset()


func load_settings() -> void:
	_loaded_path = Options.settings_path
	var cfg := ConfigFile.new()
	if cfg.load(_loaded_path) != OK:
		return
	var saved = cfg.get_value("device", "config", {})
	if not saved is Dictionary:
		return
	var m := int(saved.get("mode", Mode.NONE))
	mode = m if m in [Mode.NONE, Mode.HIT] else Mode.NONE
	output_enabled = bool(saved.get("enabled", false)) and mode != Mode.NONE
	var slot = saved.get("target_slot", "")
	target_slot = slot if slot is String and slot.length() <= 96 else ""
	hit_duration_ms = clampi(int(saved.get("duration_ms", 1000)), MIN_DURATION_MS, MAX_DURATION_MS)
	var chans = saved.get("channels", [])
	if chans is Array:
		for ch in mini(2, chans.size()):
			var row = chans[ch]
			if not row is Dictionary:
				continue
			hit_channels[ch] = {
				"enabled": bool(row.get("enabled", false)),
				"strength": clampi(int(row.get("strength", 0)), 0, MAX_LIMIT),
				"waveform": Waveforms.find(StringName(str(row.get("waveform", "pulse")))).id,
			}


func save_settings() -> bool:
	var chans := []
	for ch in 2:
		chans.append({
			"enabled": bool(hit_channels[ch].enabled),
			"strength": clampi(int(hit_channels[ch].strength), 0, MAX_LIMIT),
			"waveform": String(hit_channels[ch].waveform),
		})
	return Options.store_option("device", "config", {
		"enabled": output_enabled,
		"mode": mode,
		"target_slot": target_slot,
		"duration_ms": hit_duration_ms,
		"channels": chans,
	})


func set_output_enabled(on: bool) -> void:
	if on and mode == Mode.NONE:
		return
	if output_enabled == on:
		return
	output_enabled = on
	if not on:
		stop_output()
	save_settings()


func set_mode(next_mode: int) -> void:
	if not next_mode in [Mode.NONE, Mode.HIT]:
		return
	if mode == next_mode:
		return
	if mode == Mode.HIT and next_mode != Mode.HIT:
		output_enabled = false
		stop_output()
	mode = next_mode
	save_settings()


func set_target_slot(slot_id: String) -> void:
	if target_slot == slot_id:
		return
	if not devices.has(slot_id) or not is_hit_controllable(slot_id):
		return
	stop_output()
	target_slot = slot_id
	save_settings()
	devices_changed.emit()


func set_hit_duration_ms(ms: int) -> void:
	var clamped := clampi(ms, MIN_DURATION_MS, MAX_DURATION_MS)
	if hit_duration_ms == clamped:
		return
	hit_duration_ms = clamped
	save_settings()


func set_channel_config(ch: int, key: String, value: Variant) -> void:
	if ch not in [0, 1]:
		return
	match key:
		"enabled":
			hit_channels[ch].enabled = bool(value)
			if not hit_channels[ch].enabled:
				_clear_channel(target_slot, ch)
		"strength":
			hit_channels[ch].strength = clampi(int(value), 0, MAX_LIMIT)
		"waveform":
			hit_channels[ch].waveform = Waveforms.find(StringName(str(value))).id
		_:
			return
	save_settings()


func accept_page(page):
	if phase != IDLE or page != acknowledged or page >= SAFETY_PAGES:
		return false
	acknowledged += 1
	return true


func start():
	if phase != IDLE or acknowledged != SAFETY_PAGES:
		return false
	acknowledged = 0
	notice = ""
	last_op_error = ""
	if _connect_relay() != OK:
		reset("无法连接官方服务，请检查网络和系统日期。")
		return false
	phase = CONNECTING
	set_process(true)
	last_packet = Time.get_ticks_msec()
	deadline = last_packet + 15000
	return true


func _connect_relay() -> Error:
	connection = WebSocketPeer.new()
	connection.inbound_buffer_size = MAX_FRAME * 2
	connection.outbound_buffer_size = 16384
	connection.max_queued_packets = 32
	return connection.connect_to_url(RELAY, TLSOptions.client())


func reset(why = ""):
	var was_paired = phase == PAIRED
	if was_paired and output_active:
		_send_clear_all()
	set_process(false)
	if connection != null:
		if connection.get_ready_state() == WebSocketPeer.STATE_OPEN:
			connection.close(1000)
		connection = null
	phase = IDLE
	acknowledged = 0
	local_id = ""
	peer_id = ""
	deadline = 0
	last_packet = 0
	next_ping = 0
	missed = 0
	devices.clear()
	last_status = 0
	last_hit_ms = -100000
	last_op_error = ""
	output_active = false
	notice = why
	devices_changed.emit()
	if was_paired:
		pairing_changed.emit(false)


func _valid_id(s):
	if not s is String or s.length() < 1 or s.length() > 96:
		return false
	for i in s.length():
		var n = s.unicode_at(i)
		if not ((n >= 48 and n <= 57) or (n >= 65 and n <= 90) or (n >= 97 and n <= 122) or n == 45 or n == 95):
			return false
	return true


func qr_value():
	if phase != SCAN or not _valid_id(local_id):
		return ""
	return "https://dungeon-lab.cn/s/?v=1&action=socket&url=" + (RELAY + "?tid=" + local_id).uri_encode()


func _hello(id, now):
	if phase != CONNECTING or not _valid_id(id):
		reset("配对码无效，请确认使用 DG-LAB 4 后再试。")
		return
	local_id = id
	phase = SCAN
	deadline = now + SCAN_MS
	next_ping = now + 2000


func _joined(id):
	if phase == PAIRED and peer_id == id:
		return
	if phase != SCAN or not _valid_id(id) or id == local_id:
		reset("检测到重复或异常配对，连接已关闭。")
		return
	peer_id = id
	phase = PAIRED
	deadline = 0
	pairing_changed.emit(true)


func _deep_merge(base: Dictionary, patch: Dictionary) -> Dictionary:
	var out := base.duplicate(true)
	for key in patch:
		var val = patch[key]
		if val is Dictionary and out.get(key) is Dictionary:
			out[key] = _deep_merge(out[key], val)
		else:
			out[key] = val.duplicate(true) if val is Dictionary else val
	return out


func _sync_target_slot() -> void:
	if not target_slot.is_empty() and is_hit_controllable(target_slot):
		return
	var first := ""
	for slot_id: String in devices:
		if is_hit_controllable(slot_id):
			if devices[slot_id].confirmed == 1:
				target_slot = slot_id
				return
			if first.is_empty():
				first = slot_id
	if not first.is_empty():
		target_slot = first


func _update_slot(d, now, create):
	if not d is Dictionary:
		return
	var slot = d.get("slotId")
	if not slot is String or slot.is_empty() or slot.length() > 96:
		return
	if create:
		if devices.size() >= 16 and not devices.has(slot):
			return
		var dev_type := str(d.get("type", ""))
		var dev_name := str(d.get("name", ""))
		if dev_name.is_empty():
			dev_name = DEVICE_LABELS.get(dev_type, dev_type if not dev_type.is_empty() else slot)
		devices[slot] = {
			"slotId": slot,
			"name": dev_name,
			"type": dev_type,
			"a": -1,
			"b": -1,
			"confirmed": -1,
			"props": {},
			"slotState": {},
		}
	if not devices.has(slot):
		return
	var row: Dictionary = devices[slot]
	if d.get("type") is String and not str(d.type).is_empty():
		row.type = str(d.type)
	if d.get("name") is String and not str(d.name).is_empty():
		row.name = str(d.name)
	var props = d.get("props")
	var state = d.get("slotState")
	if props is Dictionary:
		row.props = _deep_merge(row.props, props)
		for key in ["a", "b"]:
			var n = props.get("intensity" + key.to_upper())
			if (n is int or n is float) and n >= 0 and n <= MAX_LIMIT:
				row[key] = int(n)
		if row.type == "PANTHER_1":
			var p_int = props.get("intensity")
			if (p_int is int or p_int is float) and p_int >= 0 and p_int <= MAX_LIMIT:
				row.a = int(p_int)
		if props.get("connectState") in ["connected", "disconnected"]:
			row.confirmed = int(props.connectState == "connected")
	if state is Dictionary:
		row.slotState = _deep_merge(row.slotState, state)
		if state.get("hasDevice") is bool:
			row.confirmed = int(state.hasDevice)
	if row.confirmed == 0:
		row.a = -1
		row.b = -1
	last_status = now
	_sync_target_slot()


func _v4(f, now):
	var id = f.get("clientId", "")
	match f.get("type"):
		"hello":
			_hello(id, now)
		"client_attached":
			_joined(id)
		"client_disconnected", "error", "idle_timeout":
			reset(LOST)
		"pong":
			missed = 0
		"message":
			if phase != PAIRED or id != peer_id:
				return
			var d = f.get("data")
			if not d is Dictionary:
				return
			if d.get("t") == "resp":
				var err = d.get("error")
				if err is String and not err.is_empty():
					last_op_error = "指令错误：" + err
				return
			if d.get("t") != "ev":
				return
			var event = d.get("ev")
			if not event in ["devices.snapshot", "devices.patch", "slots.patch"]:
				return
			var rows = d.get(
				{"devices.snapshot": "devices", "devices.patch": "added", "slots.patch": "slots"}[event], []
			)
			if not rows is Array or rows.size() > 64:
				return
			if event == "devices.snapshot":
				devices.clear()
				last_status = now
			elif event == "devices.patch":
				var gone = d.get("removed", [])
				if gone is Array and gone.size() <= 64:
					for slot in gone:
						if slot is String:
							devices.erase(slot)
			for row in rows:
				_update_slot(row, now, event != "slots.patch")
			_sync_target_slot()
			devices_changed.emit()


func is_hit_controllable(slot_id: String) -> bool:
	return devices.has(slot_id) and devices[slot_id].type == "COYOTE_030"


func device_label(row: Dictionary) -> String:
	return DEVICE_LABELS.get(row.type, row.type if not str(row.type).is_empty() else "未知设备")


func device_power(slot_id: String) -> int:
	if not devices.has(slot_id):
		return -1
	var p = devices[slot_id].props.get("power")
	if (p is int or p is float) and p >= 0 and p <= 100:
		return int(p)
	return -1


func _channel_state(slot_id: String, ch: int) -> Dictionary:
	if not devices.has(slot_id):
		return {}
	var key := "channelA" if ch == 0 else "channelB"
	var st = devices[slot_id].slotState.get(key)
	return st if st is Dictionary else {}


func channel_limit_reported(slot_id: String, ch: int) -> int:
	var st := _channel_state(slot_id, ch)
	if st.is_empty():
		return -1
	var max_v = st.get("intensityMax")
	if (max_v is int or max_v is float) and max_v >= 0:
		return clampi(int(max_v), 0, MAX_LIMIT)
	var comfort = st.get("comfortLimit")
	if comfort is Dictionary:
		var cmax = comfort.get("comfortMax")
		if (cmax is int or cmax is float) and cmax >= 0:
			return clampi(int(cmax), 0, MAX_LIMIT)
		var amax = comfort.get("absoluteMax")
		if (amax is int or amax is float) and amax >= 0:
			return clampi(int(amax), 0, MAX_LIMIT)
	return -1


func channel_limit(slot_id: String, ch: int) -> int:
	var reported := channel_limit_reported(slot_id, ch)
	return reported if reported >= 0 else DEFAULT_LIMIT


func channel_muted(slot_id: String, ch: int) -> bool:
	return _channel_state(slot_id, ch).get("isMuted", false) == true


func channel_overheat(slot_id: String, ch: int) -> bool:
	var comfort = _channel_state(slot_id, ch).get("comfortLimit")
	return comfort is Dictionary and comfort.get("overheat", false) == true


func channel_status(slot_id: String, ch: int) -> int:
	if not devices.has(slot_id):
		return -1
	var key := "channelAStatus" if ch == 0 else "channelBStatus"
	var v = devices[slot_id].props.get(key)
	if v is int or v is float:
		return int(v)
	return -1


func _next_req_id() -> String:
	_req_counter += 1
	return "g" + str(_req_counter)


func _send_message(payload: Dictionary) -> bool:
	if phase != PAIRED or connection == null or peer_id.is_empty():
		return false
	if connection.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return false
	var text := JSON.stringify({"type": "message", "clientId": peer_id, "data": payload})
	if text.to_utf8_buffer().size() > MAX_FRAME:
		return false
	if connection.send_text(text) != OK:
		return false
	return true


func _send_channel_pulse(slot_id: String, ch: int, intensity: int, duration_ms: int, waveform_id: StringName) -> bool:
	var cap := channel_limit(slot_id, ch)
	var safe_v := clampi(intensity, 0, cap)
	if safe_v <= 0 or channel_overheat(slot_id, ch):
		return false
	var dur := clampi(duration_ms, MIN_DURATION_MS, MAX_DURATION_MS)
	var ok_int := _send_message({
		"t": "req",
		"reqId": _next_req_id(),
		"m": "device.op",
		"data": {"s": slot_id, "t": 4, "c": ch, "p": 1, "d": dur, "v": safe_v, "im": true},
	})
	var ok_wave := _send_message({
		"t": "req",
		"reqId": _next_req_id(),
		"m": "device.op",
		"data": {"s": slot_id, "t": 0, "c": ch, "p": 1, "d": dur, "v": Waveforms.frames_of(waveform_id), "im": true},
	})
	if ok_int or ok_wave:
		output_active = true
		last_op_error = ""
	return ok_int and ok_wave


func _scaled_strength(base_strength: int, damage: float, cap: int) -> int:
	if base_strength <= 0 or cap <= 0:
		return 0
	var ratio := clampf(damage / REF_DAMAGE, MIN_DAMAGE_SCALE, 1.0)
	return clampi(roundi(float(base_strength) * ratio), 1, cap)


func trigger_hit(damage: float) -> bool:
	if phase != PAIRED or not output_enabled or mode != Mode.HIT:
		return false
	if damage <= 0.0 or not is_hit_controllable(target_slot):
		return false
	var now := Time.get_ticks_msec()
	if now - last_hit_ms < hit_duration_ms:
		return false
	var sent := false
	for ch in 2:
		var cfg: Dictionary = hit_channels[ch]
		if not cfg.enabled:
			continue
		var cap := channel_limit(target_slot, ch)
		var strength := _scaled_strength(int(cfg.strength), damage, cap)
		if strength <= 0:
			continue
		if _send_channel_pulse(target_slot, ch, strength, hit_duration_ms, cfg.waveform):
			sent = true
	if sent:
		last_hit_ms = now
	return sent


func send_test_pulse(ch: int) -> bool:
	if ch not in [0, 1] or phase != PAIRED or not output_enabled or mode != Mode.HIT:
		return false
	if not is_hit_controllable(target_slot):
		return false
	var cfg: Dictionary = hit_channels[ch]
	return _send_channel_pulse(target_slot, ch, int(cfg.strength), TEST_DURATION_MS, cfg.waveform)


func _clear_channel(slot_id: String, ch: int) -> void:
	if phase != PAIRED or slot_id.is_empty() or not devices.has(slot_id):
		return
	_send_message({"t": "req", "reqId": _next_req_id(), "m": "device.op.clear", "data": {"s": slot_id, "c": ch}})
	_send_message({
		"t": "req",
		"reqId": _next_req_id(),
		"m": "device.op",
		"data": {"s": slot_id, "t": 7, "c": ch, "p": 1, "v": 0},
	})


func _send_clear_all() -> void:
	_send_message({"t": "req", "reqId": _next_req_id(), "m": "device.op.clear"})
	for slot_id: String in devices:
		if is_hit_controllable(slot_id):
			for ch in 2:
				_send_message({
					"t": "req",
					"reqId": _next_req_id(),
					"m": "device.op",
					"data": {"s": slot_id, "t": 7, "c": ch, "p": 1, "v": 0},
				})


func stop_output() -> void:
	if phase == PAIRED and connection != null and connection.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send_clear_all()
	last_hit_ms = -100000
	output_active = false


func receive_frame(raw, now):
	if phase == IDLE or raw.size() > MAX_FRAME:
		return
	var parsed = JSON.new()
	if parsed.parse(raw.get_string_from_utf8()) != OK:
		return
	var f = parsed.data
	if not f is Dictionary or not f.get("type") is String:
		return
	last_packet = now
	_v4(f, now)


func expired(now):
	if phase == SCAN and now >= deadline:
		reset("二维码已过期，请重新阅读提示后连接。")
	elif phase == CONNECTING and now >= deadline:
		reset("连接超时，请检查网络和时间。请确认使用 DG-LAB 4 后再试。")
	elif phase in [SCAN, PAIRED] and now >= next_ping and missed >= 3:
		reset(LOST)
	return phase == IDLE


func poll(now):
	if phase == IDLE or expired(now) or connection == null:
		return
	connection.poll()
	var ready = connection.get_ready_state()
	if ready == WebSocketPeer.STATE_CONNECTING:
		return
	if ready != WebSocketPeer.STATE_OPEN:
		reset("连接失败，请检查网络和系统时间。" if phase == CONNECTING else LOST)
		return
	for i in mini(connection.get_available_packet_count(), 12):
		var packet = connection.get_packet()
		if connection.was_string_packet():
			receive_frame(packet, now)
		if phase == IDLE:
			return
	if phase in [SCAN, PAIRED] and now >= next_ping:
		if connection.send_text('{"type":"ping"}') != OK:
			reset(LOST)
			return
		missed += 1
		next_ping = now + 2000


func summary():
	if phase != PAIRED:
		return ""
	if devices.is_empty():
		return "App 未上报设备" if last_status else "等待 App 上报设备状态"
	var active = 0
	for row in devices.values():
		if row.confirmed == 1:
			active += 1
	if devices.size() > 1:
		return "已上报设备 %d 台，已确认连接 %d 台" % [devices.size(), active]
	var d = devices.values()[0]
	if d.confirmed == 0:
		return "设备未连接，请检查 App 和蓝牙"
	var label = "设备已连接" if active else "设备连接请在 App 内确认"
	if d.a >= 0 and d.b >= 0:
		label += "    当前  A %d  /  B %d" % [d.a, d.b]
	return label
