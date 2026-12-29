extends ColorRect
# DG-LAB 4 pairing and per-device output configuration UI (Hit: COYOTE_030, Empathy: OVC_1).
const Net := preload("res://factory/device/device_link.gd")
const CoyoteWaves := preload("res://factory/device/coyote_waveforms.gd")
const OvcWaves := preload("res://factory/device/ovc_waveforms.gd")
const Code := preload("res://third_party/qr/device_qr.gd")
const RangeSlider := preload("res://factory/device/range_slider.gd")
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")

const W := 688
const H := 548
const PW := 840
const PH := 744
const TEXT := Style.Paper
const GOLD := Style.Gold
const MINT := Style.Mint
const MUTED := Style.Quiet
const RED := Color("#ffaca3")
const SAFETY = [
	[
		"先确认是否适合使用",
		"电刺激可能导致疼痛、皮肤刺激或灼伤。装有心脏起搏器等植入式电子设备时，请勿使用。",
		"只限成年人本人自愿操作。请先阅读设备说明书，如有健康疑问，请先咨询医生。",
		"我已成年，已阅读说明并了解使用风险"
	],
	[
		"始终能自行停止",
		"不要在头部、颈部、胸部或受损皮肤上使用。请保持双手可自由操作，随时可以关停设备。",
		"感到不适立即在实体设备上停止使用，必要时就医。退出游戏、断网或取消配对都不能代替停机。",
		"我能随时自行关停设备，了解紧急停止方法"
	],
	[
		"确认配对与输出范围",
		"连接后，本机会访问 DG-LAB 4 官方服务读取设备状态。请只用自己的 App 扫码，勿直播或分享二维码。",
		"启用后，游戏会向郊狼 3.0 或负鼠 1.0 发送强度和波形。暂停或停止输出后，需手动重新启用。",
		"我已读完并同意本次连接与设备输出规则"
	]
]

signal closed
@onready var net: Net = get_node("/root/DeviceLink")
var reading := false
var checked := false
var stale_phase := -1
var _device_sig := ""
var page: Control
var panel := Panel.new()
var buttons := {}
var labels := {}
var code: TextureRect
var _device_rows := {}
var _device_badges := {}
var _ch_ui: Array[Dictionary] = []
var _dur_slider: HSlider
var _dur_label: Label
var _error_label: Label

static func bind_entry(button: Button) -> void:
	var link: Net = button.get_node("/root/DeviceLink")
	var refresh := func(paired: bool):
		button.text = "郊狼  ✓" if paired else "郊狼"
		button.accessibility_name = "郊狼已配对" if paired else "郊狼配对"
	link.pairing_changed.connect(refresh)
	button.tree_exiting.connect(link.pairing_changed.disconnect.bind(refresh), CONNECT_ONE_SHOT)
	refresh.call(link.phase == Net.PAIRED)

func _ready() -> void:
	name = "DeviceMenu"
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color.TRANSPARENT if get_parent() is ColorRect else Color("#0c1023ba")
	theme = Style.make_theme(preload("res://factory/art/fonts/body.otf"), 18)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(panel)
	panel.add_theme_stylebox_override("panel", Style.box(Color("#191e36"), Style.Highlight, 0, 0, 10))
	reading = net.phase == Net.IDLE
	net.devices_changed.connect(_on_devices_changed)
	_rebuild()

func _exit_tree() -> void:
	if is_instance_valid(net) and net.devices_changed.is_connected(_on_devices_changed):
		net.devices_changed.disconnect(_on_devices_changed)

func close_view() -> void:
	if net.phase != Net.PAIRED:
		net.reset()
	hide()
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if not visible: return
	var back: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	var pad: bool = event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]
	if back or pad or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_view()

func _make_button(key: String, text: String, cb: Callable, tone := "normal", sz := 16) -> Button:
	var b := Button.new()
	b.name = key
	b.text = text
	b.add_theme_font_size_override("font_size", sz)
	Night.action(b, tone == "gold")
	if tone == "danger":
		b.add_theme_color_override("font_color", RED)
	elif tone == "gold":
		b.add_theme_color_override("font_color", Color("#181c30"))
		b.add_theme_color_override("font_hover_color", Color("#181c30"))
		b.add_theme_color_override("font_pressed_color", Color("#181c30"))
	elif tone == "mint":
		_select(b, true)
	Device.bind_menu_accept(b)
	b.pressed.connect(cb)
	buttons[key] = b
	return b

func _btn(key, x, y, w, h, text, cb, tone = "normal", sz = 19):
	var b := _make_button(key, text, cb, tone, sz)
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	page.add_child(b)
	return b

func _select(button: Button, on: bool) -> void:
	Night.action(button)
	if on:
		button.add_theme_stylebox_override("normal", Style.box(Color("#1c464b"), MINT, 12, 5, 6))
		button.add_theme_color_override("font_color", MINT)

func _text(key, x, y, w, h, text, sz = 19, color = TEXT):
	var label := Style.label(text, sz, color)
	label.position = Vector2(x, y)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 0)
	label.clip_text = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", 4)
	page.add_child(label)
	label.size = Vector2(w, h)
	labels[key] = label
	return label

func _rule(y, width = W):
	var b = ColorRect.new()
	page.add_child(b)
	b.color = Color("314360")
	b.size = Vector2(width - 60, 1)
	b.position = Vector2(30, y)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _compute_device_sig() -> String:
	var parts: PackedStringArray = []
	var keys := net.devices.keys()
	keys.sort()
	for slot_id in keys:
		var row: Dictionary = net.devices[slot_id]
		parts.append(str(slot_id) + ":" + str(row.type))
	return "|".join(parts) + "#" + net.editing_slot

func _on_devices_changed() -> void:
	if net.phase == Net.PAIRED and not reading:
		var sig := _compute_device_sig()
		if sig != _device_sig:
			_rebuild()
		else:
			_refresh(Time.get_ticks_msec())

func _rebuild():
	if page:
		panel.remove_child(page)
		page.queue_free()
	buttons.clear()
	labels.clear()
	_device_rows.clear()
	_device_badges.clear()
	_ch_ui.clear()
	_dur_slider = null
	_dur_label = null
	_error_label = null
	code = null
	page = Control.new()
	panel.add_child(page)
	var is_paired := not reading and net.phase == Net.PAIRED
	var pw := PW if is_paired else W
	var ph := PH if is_paired else (H if reading or net.phase in [Net.CONNECTING, Net.SCAN] else 276)
	panel.custom_minimum_size = Vector2(pw, ph)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text("title", 30, 12, 182, 54, "郊狼", 30, GOLD)
	_btn("close", pw - 126, 16, 96, 44, "关闭", close_view)
	_rule(75, pw)
	stale_phase = net.phase
	_device_sig = _compute_device_sig()
	if reading:
		_safety()
	elif net.phase == Net.CONNECTING or net.phase == Net.SCAN:
		_scanning()
	elif is_paired:
		_paired_panel()
	else:
		_idle_panel()
	_refresh(Time.get_ticks_msec())
	set_process(net.phase != Net.IDLE)
	if reading: buttons.confirm.grab_focus()
	elif buttons.has("read"): buttons.read.grab_focus()
	elif buttons.has("mode_hit") and not buttons.mode_hit.disabled: buttons.mode_hit.grab_focus()
	elif buttons.has("mode_empathy") and not buttons.mode_empathy.disabled: buttons.mode_empathy.grab_focus()
	else: buttons.close.grab_focus()

func _idle_panel() -> void:
	_text(
		"notice",
		30,
		96,
		628,
		76,
		net.notice if net.notice else "确认安全说明后连接官方服务。",
		18,
		RED if net.notice else MUTED
	)
	_btn("read", 30, 194, 628, 52, "阅读安全说明并配对", _read, "gold")

func _paired_panel() -> void:
	var root_box := VBoxContainer.new()
	root_box.position = Vector2(30, 88)
	root_box.size = Vector2(PW - 60, PH - 108)
	root_box.add_theme_constant_override("separation", 10)
	page.add_child(root_box)

	# Top status row
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	root_box.add_child(top)
	var bound := Style.label("已配对", 20, MINT)
	bound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bound.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(bound)
	labels["bound"] = bound
	var stop_btn := _make_button("stop", "停止输出", _stop, "danger", 16)
	stop_btn.custom_minimum_size = Vector2(104, 38)
	top.add_child(stop_btn)
	var again_btn := _make_button("again", "重新绑定", _again, "normal", 16)
	again_btn.custom_minimum_size = Vector2(104, 38)
	top.add_child(again_btn)
	var disc_btn := _make_button("disconnect", "断开配对", _disconnect, "danger", 16)
	disc_btn.custom_minimum_size = Vector2(104, 38)
	top.add_child(disc_btn)

	# Summary row
	var reported := Style.label("", 16, TEXT)
	reported.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root_box.add_child(reported)
	labels["reported"] = reported

	# Device list section (controllable devices sorted first)
	var dev_head := Style.label("已连接设备（点击选择要配置的设备）", 15, MUTED)
	root_box.add_child(dev_head)
	var dev_scroll := ScrollContainer.new()
	dev_scroll.custom_minimum_size = Vector2(0, 152)
	dev_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_box.add_child(dev_scroll)
	var dev_list := VBoxContainer.new()
	dev_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dev_list.add_theme_constant_override("separation", 6)
	dev_scroll.add_child(dev_list)
	if net.devices.is_empty():
		var empty := Style.label("等待 App 上报设备…", 16, MUTED)
		dev_list.add_child(empty)
	else:
		var keys := net.devices.keys()
		keys.sort_custom(func(a, b):
			var ca := int(net.is_controllable(str(a)))
			var cb := int(net.is_controllable(str(b)))
			if ca != cb:
				return ca > cb
			return str(a) < str(b)
		)
		for slot_id in keys:
			var sid := str(slot_id)
			var selected: bool = sid == net.editing_slot
			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", Style.box(Color("#1c3244" if selected else "#222944"), MINT if selected else Color("314360"), 10, 6, 6))
			dev_list.add_child(card)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 8)
			card.add_child(h)
			var info := Style.label("", 15, TEXT)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			info.clip_text = true
			h.add_child(info)
			var badge := Style.label("", 13, MUTED)
			badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			h.add_child(badge)
			_device_badges[sid] = badge
			var pick := _make_button("pick_" + sid, "正在编辑" if selected else "配置", _pick_slot.bind(sid), "mint" if selected else "normal", 14)
			pick.custom_minimum_size = Vector2(88, 30)
			pick.disabled = selected
			h.add_child(pick)
			_device_rows[sid] = info

	# Per-device configuration section
	var cfg_panel := PanelContainer.new()
	cfg_panel.add_theme_stylebox_override("panel", Style.box(Color("#151a30"), Color("314360"), 12, 12, 10))
	cfg_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(cfg_panel)
	var cfg_box := VBoxContainer.new()
	cfg_box.add_theme_constant_override("separation", 10)
	cfg_panel.add_child(cfg_box)

	var sid := net.editing_slot
	if sid.is_empty() or not net.devices.has(sid):
		var none := Style.label("暂无可配置设备", 16, MUTED)
		none.size_flags_vertical = Control.SIZE_EXPAND_FILL
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cfg_box.add_child(none)
	elif not net.is_controllable(sid):
		var row: Dictionary = net.devices[sid]
		var ro := Style.label(tr("%s（%s）暂仅支持查看状态") % [row.name, net.device_label(row)], 16, MUTED)
		ro.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cfg_box.add_child(ro)
	else:
		var dev_row: Dictionary = net.devices[sid]
		var cfg: Dictionary = net.get_device_config(sid)
		var dev_type := str(dev_row.type)
		var cur_mode := int(cfg.mode)
		var head_row := HBoxContainer.new()
		head_row.add_theme_constant_override("separation", 10)
		cfg_box.add_child(head_row)
		var editing_lbl := Style.label("%s  ·  %s" % [dev_row.name, tr(net.device_label(dev_row))], 17, GOLD)
		editing_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		editing_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head_row.add_child(editing_lbl)
		var ab_btn := _make_button("ab_sync", "", _toggle_ab_sync, "mint" if bool(cfg.get("ab_sync", false)) else "normal", 15)
		ab_btn.custom_minimum_size = Vector2(118, 36)
		head_row.add_child(ab_btn)
		var toggle := _make_button("toggle_enabled", "", _toggle_enabled, "mint" if cfg.enabled else "normal", 15)
		toggle.custom_minimum_size = Vector2(148, 36)
		head_row.add_child(toggle)

		var mode_row := HBoxContainer.new()
		mode_row.add_theme_constant_override("separation", 10)
		cfg_box.add_child(mode_row)
		var emp := _make_button("mode_empathy", "共感模式", _toggle_mode.bind(Net.Mode.EMPATHY), "mint" if cur_mode == Net.Mode.EMPATHY else "normal", 15)
		emp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		emp.custom_minimum_size = Vector2(0, 38)
		mode_row.add_child(emp)
		var hit := _make_button("mode_hit", "受击模式", _toggle_mode.bind(Net.Mode.HIT), "mint" if cur_mode == Net.Mode.HIT else "normal", 15)
		hit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hit.custom_minimum_size = Vector2(0, 38)
		mode_row.add_child(hit)

		if cur_mode == Net.Mode.HIT:
			var dur_row := HBoxContainer.new()
			dur_row.add_theme_constant_override("separation", 10)
			cfg_box.add_child(dur_row)
			var dur_title := Style.label("受击持续", 16, GOLD)
			dur_title.custom_minimum_size = Vector2(88, 0)
			dur_row.add_child(dur_title)
			_dur_slider = HSlider.new()
			_dur_slider.name = "DurationSlider"
			_dur_slider.min_value = Net.MIN_DURATION_MS
			_dur_slider.max_value = Net.MAX_DURATION_MS
			_dur_slider.step = 100
			_dur_slider.value = int(cfg.duration_ms)
			_dur_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_dur_slider.custom_minimum_size = Vector2(0, 24)
			_dur_slider.value_changed.connect(func(v: float): net.set_hit_duration_ms(net.editing_slot, int(v)); _sync_controls())
			dur_row.add_child(_dur_slider)
			_dur_label = Style.label("", 15, TEXT)
			_dur_label.custom_minimum_size = Vector2(90, 0)
			_dur_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			dur_row.add_child(_dur_label)
			for ch in (1 if bool(cfg.get("ab_sync", false)) else 2):
				_build_hit_channel_row(cfg_box, sid, dev_type, ch)
		elif cur_mode == Net.Mode.EMPATHY:
			for ch in (1 if bool(cfg.get("ab_sync", false)) else 2):
				_build_empathy_channel_row(cfg_box, sid, dev_type, ch)
		else:
			var hint := Style.label("请选择「共感模式」或「受击模式」以配置该设备", 16, MUTED)
			hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
			hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cfg_box.add_child(hint)

	_error_label = Style.label("", 14, RED)
	_error_label.clip_text = true
	cfg_box.add_child(_error_label)
	var warn := Style.label("暂停或停止后需重新启用。App 未上报上限时无法输出。感到不适请在设备上停机。", 14, RED)
	warn.clip_text = true
	root_box.add_child(warn)
	labels["warn"] = warn

func _wave_presets(dev_type: String) -> Array:
	return OvcWaves.PRESETS if dev_type == "OVC_1" else CoyoteWaves.PRESETS

func _wave_index(dev_type: String, id: StringName) -> int:
	return OvcWaves.index_of(id) if dev_type == "OVC_1" else CoyoteWaves.index_of(id)

func _build_hit_channel_row(parent: VBoxContainer, sid: String, dev_type: String, ch: int) -> void:
	var ch_name := "A" if ch == 0 else "B"
	var cfg: Dictionary = net.get_device_config(sid).channels[ch]
	var step_val := 10 if dev_type == "OVC_1" else 1
	var nudge_val := 10 if dev_type == "OVC_1" else 5
	var presets := _wave_presets(dev_type)
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	row.add_child(top)
	var en := _make_button("ch%d_toggle" % ch, "", _toggle_channel.bind(ch), "mint" if cfg.enabled else "normal", 15)
	en.custom_minimum_size = Vector2(114, 34)
	top.add_child(en)

	var wave_opt := OptionButton.new()
	wave_opt.name = "ch%d_wave" % ch
	wave_opt.custom_minimum_size = Vector2(150, 34)
	for preset: Dictionary in presets:
		wave_opt.add_item(preset.name)
	wave_opt.select(_wave_index(dev_type, cfg.waveform))
	wave_opt.item_selected.connect(func(idx: int):
		net.set_channel_config(net.editing_slot, ch, "waveform", presets[idx].id)
	)
	top.add_child(wave_opt)

	var minus := _make_button("ch%d_minus" % ch, "-", _nudge_value.bind(ch, -nudge_val, "strength"), "normal", 16)
	minus.custom_minimum_size = Vector2(34, 34)
	top.add_child(minus)
	var plus := _make_button("ch%d_plus" % ch, "+", _nudge_value.bind(ch, nudge_val, "strength"), "normal", 16)
	plus.custom_minimum_size = Vector2(34, 34)
	top.add_child(plus)

	var value_lbl := Style.label("", 14, TEXT)
	value_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(value_lbl)

	var test_btn := _make_button("ch%d_test" % ch, "测试 1 秒", _test_channel.bind(ch), "gold", 15)
	test_btn.custom_minimum_size = Vector2(96, 34)
	top.add_child(test_btn)

	var slider_row := HBoxContainer.new()
	slider_row.add_theme_constant_override("separation", 8)
	row.add_child(slider_row)
	var rand_btn := _make_button("ch%d_random" % ch, "随机", _toggle_random.bind(ch), "mint" if cfg.random else "normal", 13)
	rand_btn.custom_minimum_size = Vector2(64, 26)
	slider_row.add_child(rand_btn)
	var slider := RangeSlider.new()
	slider.name = "ch%d_strength" % ch
	slider.range_changed.connect(func(lo: int, hi: int):
		if bool(net.get_device_config(net.editing_slot).channels[ch].random):
			net.set_channel_config(net.editing_slot, ch, "rand_min", lo)
		net.set_channel_config(net.editing_slot, ch, "strength", hi)
		_sync_controls()
	)
	slider_row.add_child(slider)

	_ch_ui.append({
		"mode": Net.Mode.HIT,
		"dev_type": dev_type,
		"name": ch_name,
		"step": step_val,
		"toggle": en,
		"wave": wave_opt,
		"rand_btn": rand_btn,
		"slider": slider,
		"value": value_lbl,
		"test": test_btn,
	})

func _build_empathy_channel_row(parent: VBoxContainer, sid: String, dev_type: String, ch: int) -> void:
	var ch_name := "A" if ch == 0 else "B"
	var cfg: Dictionary = net.get_device_config(sid).channels[ch]
	var step_val := 10 if dev_type == "OVC_1" else 1
	var nudge_val := 10 if dev_type == "OVC_1" else 5
	var presets := _wave_presets(dev_type)
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	row.add_child(top)
	var en := _make_button("ch%d_toggle" % ch, "", _toggle_channel.bind(ch), "mint" if cfg.enabled else "normal", 15)
	en.custom_minimum_size = Vector2(114, 34)
	top.add_child(en)

	var bind_opt := OptionButton.new()
	bind_opt.name = "ch%d_binding" % ch
	bind_opt.custom_minimum_size = Vector2(170, 34)
	for entry: Dictionary in Net.TOY_BINDINGS:
		bind_opt.add_item(entry.name)
		if entry.id == Net.SHOCK_BINDING and not Net.Options.shock_collar_enabled:
			bind_opt.set_item_disabled(bind_opt.item_count - 1,true)
	bind_opt.select(Net.toy_binding_index(cfg.binding))
	bind_opt.item_selected.connect(func(idx: int):
		net.set_channel_config(net.editing_slot, ch, "binding", Net.TOY_BINDINGS[idx].id)
	)
	top.add_child(bind_opt)

	var wave_opt := OptionButton.new()
	wave_opt.name = "ch%d_wave" % ch
	wave_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wave_opt.custom_minimum_size = Vector2(150, 34)
	for preset: Dictionary in presets:
		wave_opt.add_item(preset.name)
	wave_opt.select(_wave_index(dev_type, cfg.waveform))
	wave_opt.item_selected.connect(func(idx: int):
		net.set_channel_config(net.editing_slot, ch, "waveform", presets[idx].id)
	)
	top.add_child(wave_opt)

	var follow_btn := _make_button("ch%d_follow" % ch, "", _toggle_follow.bind(ch), "mint" if cfg.follow else "normal", 14)
	follow_btn.custom_minimum_size = Vector2(102, 34)
	top.add_child(follow_btn)

	var test_btn := _make_button("ch%d_test" % ch, "测试 1 秒", _test_channel.bind(ch), "gold", 15)
	test_btn.custom_minimum_size = Vector2(96, 34)
	top.add_child(test_btn)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	row.add_child(bottom)
	var rand_btn := _make_button("ch%d_random" % ch, "随机", _toggle_random.bind(ch), "mint" if cfg.random else "normal", 13)
	rand_btn.custom_minimum_size = Vector2(64, 26)
	bottom.add_child(rand_btn)
	var minus := _make_button("ch%d_minus" % ch, "-", _nudge_value.bind(ch, -nudge_val, "cap"), "normal", 15)
	minus.custom_minimum_size = Vector2(32, 26)
	bottom.add_child(minus)
	var slider := RangeSlider.new()
	slider.name = "ch%d_cap" % ch
	slider.range_changed.connect(func(lo: int, hi: int):
		if bool(net.get_device_config(net.editing_slot).channels[ch].random):
			net.set_channel_config(net.editing_slot, ch, "rand_min", lo)
		net.set_channel_config(net.editing_slot, ch, "cap", hi)
		_sync_controls()
	)
	bottom.add_child(slider)
	var plus := _make_button("ch%d_plus" % ch, "+", _nudge_value.bind(ch, nudge_val, "cap"), "normal", 15)
	plus.custom_minimum_size = Vector2(32, 26)
	bottom.add_child(plus)
	var value_lbl := Style.label("", 14, TEXT)
	value_lbl.custom_minimum_size = Vector2(215, 0)
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bottom.add_child(value_lbl)

	_ch_ui.append({
		"mode": Net.Mode.EMPATHY,
		"dev_type": dev_type,
		"name": ch_name,
		"step": step_val,
		"toggle": en,
		"binding": bind_opt,
		"wave": wave_opt,
		"follow": follow_btn,
		"rand_btn": rand_btn,
		"slider": slider,
		"value": value_lbl,
		"test": test_btn,
	})

func _toggle_ab_sync() -> void:
	var sid := net.editing_slot
	var cfg := net.get_device_config(sid)
	if cfg.is_empty(): return
	net.set_ab_sync(sid, not bool(cfg.get("ab_sync", false)))
	_rebuild()

func _toggle_enabled() -> void:
	var sid := net.editing_slot
	var cfg := net.get_device_config(sid)
	if cfg.is_empty(): return
	net.set_device_enabled(sid, not bool(cfg.enabled))
	_sync_controls()

func _toggle_mode(target_mode: int) -> void:
	var sid := net.editing_slot
	var cfg := net.get_device_config(sid)
	if cfg.is_empty(): return
	net.set_device_mode(sid, Net.Mode.NONE if int(cfg.mode) == target_mode else target_mode)
	_rebuild()

func _pick_slot(slot_id: String) -> void:
	net.set_editing_slot(slot_id)
	_rebuild()

func _toggle_channel(ch: int) -> void:
	var sid := net.editing_slot
	var cfg := net.get_device_config(sid)
	if cfg.is_empty(): return
	net.set_channel_config(sid, ch, "enabled", not bool(cfg.channels[ch].enabled))
	_sync_controls()

func _toggle_follow(ch: int) -> void:
	var sid := net.editing_slot
	var cfg := net.get_device_config(sid)
	if cfg.is_empty(): return
	net.set_channel_config(sid, ch, "follow", not bool(cfg.channels[ch].follow))
	_sync_controls()

func _toggle_random(ch: int) -> void:
	var sid := net.editing_slot
	var cfg := net.get_device_config(sid)
	if cfg.is_empty(): return
	net.set_channel_config(sid, ch, "random", not bool(cfg.channels[ch].random))
	_sync_controls()

func _nudge_value(ch: int, delta: int, field: String) -> void:
	var sid := net.editing_slot
	var cfg := net.get_device_config(sid)
	if cfg.is_empty(): return
	var cap := net.channel_limit(sid, ch)
	var cur := int(cfg.channels[ch].get(field, 0))
	var next := clampi(cur + delta, 0, cap)
	net.set_channel_config(sid, ch, field, next)
	_sync_controls()

func _test_channel(ch: int) -> void:
	if not net.send_test_pulse(net.editing_slot, ch):
		if _error_label:
			_error_label.text = "无法测试，请检查通道状态和强度。"

func _stop() -> void:
	net.stop_output()
	if _error_label:
		_error_label.text = "已关闭所有设备的联动。"

func _sync_controls() -> void:
	var sid := net.editing_slot
	if not net.is_controllable(sid):
		return
	var cfg := net.get_device_config(sid)
	var has_mode: bool = int(cfg.mode) != Net.Mode.NONE
	var synced := bool(cfg.get("ab_sync", false))
	if buttons.has("ab_sync"):
		buttons.ab_sync.text = "✓ AB 同步" if synced else "AB 同步"
		_select(buttons.ab_sync, synced)
	if buttons.has("toggle_enabled"):
		buttons.toggle_enabled.disabled = not has_mode or not net.device_ready(sid)
		buttons.toggle_enabled.tooltip_text = "" if has_mode else "请先选择模式"
		buttons.toggle_enabled.text = "输出已启用" if cfg.enabled else "输出已关闭"
		_select(buttons.toggle_enabled, bool(cfg.enabled))
	if buttons.has("mode_hit"):
		buttons.mode_hit.text = "✓  受击模式" if cfg.mode == Net.Mode.HIT else "受击模式"
		_select(buttons.mode_hit, cfg.mode == Net.Mode.HIT)
	if buttons.has("mode_empathy"):
		buttons.mode_empathy.text = "✓  共感模式" if cfg.mode == Net.Mode.EMPATHY else "共感模式"
		_select(buttons.mode_empathy, cfg.mode == Net.Mode.EMPATHY)
	if _dur_label and cfg.mode == Net.Mode.HIT:
		_dur_label.text = tr("%.1f 秒") % (int(cfg.duration_ms) / 1000.0)
	var can_control: bool = bool(cfg.enabled) and has_mode
	for ch in _ch_ui.size():
		var ui: Dictionary = _ch_ui[ch]
		var ch_cfg: Dictionary = cfg.channels[ch]
		var cap := net.channel_limit(sid, ch)
		var reported := net.channel_limit_reported(sid, ch)
		var cap_tag := tr("上限 %d") % cap if reported >= 0 else tr("等待上限")
		var flags := ""
		if net.channel_muted(sid, ch): flags += tr("  [静音]")
		if net.channel_overheat(sid, ch): flags += tr("  [过热]")
		var ch_label: String = "A+B" if (synced and ch == 0) else str(ui.name)
		ui.toggle.text = tr("✓ %s 通道" if ch_cfg.enabled else "%s 通道") % ch_label
		_select(ui.toggle, bool(ch_cfg.enabled))
		var can_test: bool = can_control and ch_cfg.enabled and net.channel_ready(sid,ch)
		var rand_on := bool(ch_cfg.random)
		if not ui.wave.get_popup().visible:
			ui.wave.select(_wave_index(ui.dev_type, ch_cfg.waveform))
		ui.rand_btn.text = "✓ 随机" if rand_on else "随机"
		_select(ui.rand_btn, rand_on)
		if ui.mode == Net.Mode.HIT:
			var raw_s := int(ch_cfg.strength)
			var val := clampi(raw_s, 0, cap)
			var rmin := clampi(int(ch_cfg.rand_min), 0, val)
			ui.slider.configure(cap, int(ui.step), rand_on, rmin, val, cap > 0)
			var txt := (tr("强度 %d–%d / %s") % [rmin, val, cap_tag]) if rand_on else (tr("强度 %d / %s") % [val, cap_tag])
			if raw_s > cap: txt += tr(" (设 %d)") % raw_s
			ui.value.text = txt + flags
			ui.test.disabled = not (can_test and val > 0)
		else:
			var raw_c := int(ch_cfg.cap)
			var eff_cap := clampi(raw_c, 0, cap)
			var rmin := clampi(int(ch_cfg.rand_min), 0, eff_cap)
			ui.slider.configure(cap, int(ui.step), rand_on, rmin, eff_cap, cap > 0)
			if not ui.binding.get_popup().visible:
				ui.binding.select(Net.toy_binding_index(ch_cfg.binding))
			ui.follow.text = "跟随强度" if ch_cfg.follow else "固定上限"
			_select(ui.follow, bool(ch_cfg.follow))
			var txt := (tr("上限 %d–%d / %s") % [rmin, eff_cap, cap_tag]) if rand_on else (tr("上限 %d / %s") % [eff_cap, cap_tag])
			if raw_c > cap: txt += tr(" (设 %d)") % raw_c
			ui.value.text = txt + flags
			ui.test.disabled = not (can_test and eff_cap > 0)

func _read():
	if net.phase != Net.IDLE:
		return
	net.reset()
	reading = true
	checked = false
	_rebuild()

func _safety():
	var index = net.acknowledged
	var parts = SAFETY[index]
	_text("count", 30, 88, 628, 40, tr("安全说明   %d / 3") % [index + 1], 18, MINT)
	_text("topic", 30, 133, 625, 46, parts[0], 25)
	_text("first", 30, 190, 625, 80, parts[1], 20)
	_text("second", 30, 274, 625, 80, parts[2], 20)
	_btn("confirm", 30, 368, 628, 56, "", _check, "normal", 15 if TranslationServer.get_locale().begins_with("en") else 18)
	_btn("cancel", 30, 468, 144, 52, "取消", close_view)
	_btn("continue", 190, 468, 468, 52, "同意并连接官方服务" if index == Net.SAFETY_PAGES - 1 else "下一页", _advance, "gold")
	_sync_check()

func _sync_check():
	buttons.confirm.text = tr("已确认    " if checked else "未确认    ") + tr(SAFETY[net.acknowledged][3])
	_select(buttons.confirm, checked)
	buttons["continue"].disabled = not checked

func _check():
	checked = not checked
	_sync_check()

func _advance():
	if not reading or not checked or not net.accept_page(net.acknowledged):
		return
	checked = false
	if net.acknowledged == Net.SAFETY_PAGES:
		reading = false
		net.start()
	_rebuild()

func _scanning():
	_text("scan", 30, 87, 628, 53, "使用 DG-LAB 4 扫码", 23)
	if net.phase == Net.SCAN:
		var tex = Code.new().get_texture(net.qr_value())
		code = TextureRect.new()
		page.add_child(code)
		code.texture = tex
		code.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		code.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var pixels = tex.get_width() * maxi(1, floori(286. / tex.get_width()))
		code.size = Vector2(pixels, pixels)
		code.position = Vector2(30 + (286 - pixels) * .5, 149 + (286 - pixels) * .5).round()
		_text("timer", 338, 151, 319, 53, "", 23, GOLD)
		_text("details", 338, 208, 310, 119, "用自己的 App 扫描左侧二维码。\n手机端请用另一台设备扫码。", 19)
		_text("privacy", 338, 339, 315, 88, "本次配对专用。\n请勿转发或直播。", 18, MUTED)
	else:
		_text("wait", 30, 201, 628, 96, "正在连接郊狼官方服务…", 22, MINT)
	_btn("cancel", 30, 468, 628, 52, "取消连接", _disconnect)

func _again():
	net.reset()
	reading = true
	checked = false
	_rebuild()

func _disconnect():
	reading = false
	checked = false
	net.reset()
	_rebuild()

func _device_badge(slot_id: String) -> String:
	if not net.is_controllable(slot_id):
		return "仅显示状态"
	var cfg := net.get_device_config(slot_id)
	var m := int(cfg.mode)
	if m == Net.Mode.NONE:
		return "未选模式"
	var m_name := "受击" if m == Net.Mode.HIT else "共感"
	return "%s · %s" % [tr(m_name), tr("已启用" if cfg.enabled else "已关闭")]

func _format_device(slot_id: String) -> String:
	var row: Dictionary = net.devices[slot_id]
	var conn := "已连接" if row.confirmed == 1 else ("未连接" if row.confirmed == 0 else "待确认")
	var power := net.device_power(slot_id)
	var p_txt := (tr("  电量 %d%%") % power) if power >= 0 else ""
	var text := "%s  ·  %s  ·  %s%s" % [row.name, tr(net.device_label(row)), tr(conn), p_txt]
	if row.type in ["COYOTE_030", "OVC_1"]:
		var a_val := str(row.a) if row.a >= 0 else "-"
		var b_val := str(row.b) if row.b >= 0 else "-"
		var lim_a := net.channel_limit(slot_id, 0)
		var lim_b := net.channel_limit(slot_id, 1)
		text += "    A %s/%d  B %s/%d" % [a_val, lim_a, b_val, lim_b]
		if net.channel_muted(slot_id, 0) or net.channel_muted(slot_id, 1):
			text += tr("  [静音]")
		if net.channel_overheat(slot_id, 0) or net.channel_overheat(slot_id, 1):
			text += tr("  [过热]")
	elif row.type == "COYOTE_020":
		var a_val := str(row.a) if row.a >= 0 else "-"
		var b_val := str(row.b) if row.b >= 0 else "-"
		text += "    A %s  B %s" % [a_val, b_val]
	elif row.type == "PANTHER_1":
		text += tr("    强度 %s") % (str(row.a) if row.a >= 0 else "-")
	elif row.type == "BMTR_1":
		var pres = row.props.get("pressure")
		if pres is int or pres is float:
			text += tr("    压力 %s") % str(int(pres))
	return text

func _refresh(now):
	if labels.has("timer"):
		labels.timer.text = tr("还剩 %d 秒") % maxi(0, ceili((net.deadline - now) / 1000.))
	if labels.has("reported"):
		labels.reported.text = net.summary()
	for slot_id: String in _device_rows:
		if net.devices.has(slot_id):
			_device_rows[slot_id].text = _format_device(slot_id)
	for slot_id: String in _device_badges:
		if net.devices.has(slot_id):
			var b: Label = _device_badges[slot_id]
			b.text = _device_badge(slot_id)
			var cfg := net.get_device_config(slot_id)
			b.add_theme_color_override("font_color", MINT if (not cfg.is_empty() and cfg.enabled) else MUTED)
	if not reading and net.phase == Net.PAIRED and net.is_controllable(net.editing_slot):
		_sync_controls()
	if _error_label and not net.last_op_error.is_empty():
		_error_label.text = net.last_op_error

func _process(_delta: float) -> void:
	if stale_phase != net.phase:
		_rebuild()
	else:
		_refresh(Time.get_ticks_msec())
