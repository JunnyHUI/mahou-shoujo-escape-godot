extends ColorRect
# DG-LAB 4 pairing and hit-mode output configuration UI.
const Net := preload("res://factory/device/device_link.gd")
const Waveforms := preload("res://factory/device/coyote_waveforms.gd")
const Code := preload("res://third_party/qr/device_qr.gd")
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")

const W := 688
const H := 548
const PW := 800
const PH := 700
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
		"开启启用开关并选择受击模式后，受击时会向郊狼 3.0 发送受上限保护的强度与波形。配置会保存在本机。",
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

func _make_button(key: String, text: String, cb: Callable, tone := "normal", sz := 17) -> Button:
	var b := Button.new()
	b.name = key
	b.text = text
	b.add_theme_font_size_override("font_size", sz)
	Night.action(b, tone == "gold")
	if tone == "danger":
		b.add_theme_color_override("font_color", RED)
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
	return "|".join(parts) + "#" + net.target_slot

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
	elif buttons.has("toggle_enabled"): buttons.toggle_enabled.grab_focus()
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
	root_box.size = Vector2(PW - 60, PH - 110)
	root_box.add_theme_constant_override("separation", 10)
	page.add_child(root_box)

	# Row 1: status + action buttons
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

	# Row 2: summary + master enable toggle
	var enable_row := HBoxContainer.new()
	enable_row.add_theme_constant_override("separation", 10)
	root_box.add_child(enable_row)
	var reported := Style.label("", 16, TEXT)
	reported.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reported.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	enable_row.add_child(reported)
	labels["reported"] = reported
	var toggle := _make_button("toggle_enabled", "", _toggle_enabled, "mint" if net.output_enabled else "normal", 16)
	toggle.custom_minimum_size = Vector2(156, 38)
	enable_row.add_child(toggle)

	# Row 3: mode selector
	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	root_box.add_child(mode_row)
	var emp := _make_button("mode_empathy", "共感模式（暂未开放）", func(): pass, "normal", 16)
	emp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emp.custom_minimum_size = Vector2(0, 42)
	emp.disabled = true
	mode_row.add_child(emp)
	var hit := _make_button("mode_hit", "受击模式", _pick_hit_mode, "mint" if net.mode == Net.Mode.HIT else "normal", 16)
	hit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hit.custom_minimum_size = Vector2(0, 42)
	mode_row.add_child(hit)

	# Device list section
	var dev_head := Style.label("已连接设备", 15, MUTED)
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
			var ca := int(net.is_hit_controllable(str(a)))
			var cb := int(net.is_hit_controllable(str(b)))
			if ca != cb:
				return ca > cb
			return str(a) < str(b)
		)
		for slot_id in keys:
			var row: Dictionary = net.devices[slot_id]
			var card := PanelContainer.new()
			var selectable := net.is_hit_controllable(slot_id)
			var selected: bool = selectable and slot_id == net.target_slot
			card.add_theme_stylebox_override("panel", Style.box(Color("#1c3244" if selected else "#222944"), MINT if selected else Color("314360"), 10, 6, 6))
			dev_list.add_child(card)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			card.add_child(h)
			var info := Style.label("", 15, TEXT)
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			info.clip_text = true
			h.add_child(info)
			if selectable:
				var pick := _make_button("pick_" + str(slot_id), "当前目标" if selected else "设为目标", _pick_slot.bind(str(slot_id)), "mint" if selected else "normal", 14)
				pick.custom_minimum_size = Vector2(96, 30)
				pick.disabled = selected
				h.add_child(pick)
			else:
				var tag := Style.label("仅显示状态", 14, MUTED)
				tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				h.add_child(tag)
			_device_rows[slot_id] = info

	# Hit mode config section
	var cfg_panel := PanelContainer.new()
	cfg_panel.add_theme_stylebox_override("panel", Style.box(Color("#151a30"), Color("314360"), 12, 10, 8))
	cfg_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(cfg_panel)
	var cfg_box := VBoxContainer.new()
	cfg_box.add_theme_constant_override("separation", 10)
	cfg_panel.add_child(cfg_box)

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
	_dur_slider.value = net.hit_duration_ms
	_dur_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dur_slider.custom_minimum_size = Vector2(0, 26)
	_dur_slider.value_changed.connect(func(v: float): net.set_hit_duration_ms(int(v)); _sync_controls())
	dur_row.add_child(_dur_slider)
	_dur_label = Style.label("", 15, TEXT)
	_dur_label.custom_minimum_size = Vector2(180, 0)
	_dur_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dur_row.add_child(_dur_label)

	for ch in 2:
		_build_channel_row(cfg_box, ch)

	_error_label = Style.label("", 14, RED)
	_error_label.clip_text = true
	cfg_box.add_child(_error_label)
	var warn := Style.label("按单次伤害占比缩放（默认上限 100，受 App 上限钳制）。不适请立即在实体设备上停机。", 14, RED)
	warn.clip_text = true
	root_box.add_child(warn)
	labels["warn"] = warn

func _build_channel_row(parent: VBoxContainer, ch: int) -> void:
	var ch_name := "A" if ch == 0 else "B"
	var cfg: Dictionary = net.hit_channels[ch]
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	row.add_child(top)
	var en := _make_button("ch%d_toggle" % ch, "", _toggle_channel.bind(ch), "mint" if cfg.enabled else "normal", 15)
	en.custom_minimum_size = Vector2(118, 34)
	top.add_child(en)

	var wave_opt := OptionButton.new()
	wave_opt.name = "ch%d_wave" % ch
	wave_opt.custom_minimum_size = Vector2(150, 34)
	for preset: Dictionary in Waveforms.PRESETS:
		wave_opt.add_item(preset.name)
	wave_opt.select(Waveforms.index_of(cfg.waveform))
	wave_opt.item_selected.connect(func(idx: int):
		net.set_channel_config(ch, "waveform", Waveforms.PRESETS[idx].id)
	)
	top.add_child(wave_opt)

	var minus := _make_button("ch%d_minus" % ch, "-", _nudge_strength.bind(ch, -5), "normal", 16)
	minus.custom_minimum_size = Vector2(36, 34)
	top.add_child(minus)
	var plus := _make_button("ch%d_plus" % ch, "+", _nudge_strength.bind(ch, 5), "normal", 16)
	plus.custom_minimum_size = Vector2(36, 34)
	top.add_child(plus)

	var value_lbl := Style.label("", 15, TEXT)
	value_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(value_lbl)

	var test_btn := _make_button("ch%d_test" % ch, "测试 1 秒", _test_channel.bind(ch), "gold", 15)
	test_btn.add_theme_color_override("font_color", Color("#181c30"))
	test_btn.add_theme_color_override("font_hover_color", Color("#181c30"))
	test_btn.add_theme_color_override("font_pressed_color", Color("#181c30"))
	test_btn.custom_minimum_size = Vector2(96, 34)
	top.add_child(test_btn)

	var slider := HSlider.new()
	slider.name = "ch%d_strength" % ch
	slider.min_value = 0
	slider.max_value = Net.DEFAULT_LIMIT
	slider.step = 1
	slider.value = int(cfg.strength)
	slider.custom_minimum_size = Vector2(0, 22)
	slider.value_changed.connect(func(v: float):
		net.set_channel_config(ch, "strength", int(v))
		_sync_controls()
	)
	row.add_child(slider)

	_ch_ui.append({
		"name": ch_name,
		"toggle": en,
		"wave": wave_opt,
		"slider": slider,
		"value": value_lbl,
		"test": test_btn,
	})

func _toggle_enabled() -> void:
	net.set_output_enabled(not net.output_enabled)
	_sync_controls()

func _pick_hit_mode() -> void:
	net.set_mode(Net.Mode.NONE if net.mode == Net.Mode.HIT else Net.Mode.HIT)
	_sync_controls()

func _pick_slot(slot_id: String) -> void:
	net.set_target_slot(slot_id)
	_rebuild()

func _toggle_channel(ch: int) -> void:
	net.set_channel_config(ch, "enabled", not bool(net.hit_channels[ch].enabled))
	_sync_controls()

func _nudge_strength(ch: int, delta: int) -> void:
	var cap := _active_limit(ch)
	var next := clampi(int(net.hit_channels[ch].strength) + delta, 0, cap)
	net.set_channel_config(ch, "strength", next)
	if ch < _ch_ui.size():
		_ch_ui[ch].slider.set_value_no_signal(next)
	_sync_controls()

func _test_channel(ch: int) -> void:
	if not net.send_test_pulse(ch):
		if _error_label:
			_error_label.text = "当前无法测试：请先开启启用开关、选择郊狼 3.0 并设强度 > 0。"

func _stop() -> void:
	net.stop_output()
	if _error_label:
		_error_label.text = "已发送停止输出指令。"

func _active_limit(ch: int) -> int:
	if net.is_hit_controllable(net.target_slot):
		return net.channel_limit(net.target_slot, ch)
	return Net.DEFAULT_LIMIT

func _sync_controls() -> void:
	if buttons.has("toggle_enabled"):
		var has_mode: bool = net.mode != Net.Mode.NONE
		buttons.toggle_enabled.disabled = not has_mode
		buttons.toggle_enabled.tooltip_text = "" if has_mode else "请先选择模式"
		buttons.toggle_enabled.text = "输出已启用" if net.output_enabled else "输出已关闭"
		_select(buttons.toggle_enabled, net.output_enabled)
	if buttons.has("mode_hit"):
		buttons.mode_hit.text = "✓  受击模式" if net.mode == Net.Mode.HIT else "受击模式"
		_select(buttons.mode_hit, net.mode == Net.Mode.HIT)
	if _dur_label:
		_dur_label.text = "%.1f 秒" % (net.hit_duration_ms / 1000.0)
	var can_control: bool = net.output_enabled and net.is_hit_controllable(net.target_slot)
	for ch in _ch_ui.size():
		var ui: Dictionary = _ch_ui[ch]
		var cfg: Dictionary = net.hit_channels[ch]
		var cap := _active_limit(ch)
		var reported := net.channel_limit_reported(net.target_slot, ch) if net.is_hit_controllable(net.target_slot) else -1
		var cap_tag := "上限 %d" % cap if reported >= 0 else "默认上限 %d" % cap
		var strength := clampi(int(cfg.strength), 0, cap)
		ui.toggle.text = ("✓ %s 通道" if cfg.enabled else "%s 通道") % ui.name
		_select(ui.toggle, bool(cfg.enabled))
		ui.slider.max_value = maxi(1, cap)
		ui.slider.editable = cap > 0
		ui.slider.set_value_no_signal(strength)
		if not ui.wave.get_popup().visible:
			ui.wave.select(Waveforms.index_of(cfg.waveform))
		var flags := ""
		if net.is_hit_controllable(net.target_slot):
			if net.channel_muted(net.target_slot, ch): flags += "  [静音]"
			if net.channel_overheat(net.target_slot, ch): flags += "  [过热]"
		var raw_s := int(cfg.strength)
		var val_txt := "强度 %d / %s" % [strength, cap_tag]
		if raw_s > cap:
			val_txt += " (设 %d)" % raw_s
		ui.value.text = val_txt + flags
		var blocked: bool = net.is_hit_controllable(net.target_slot) and net.channel_overheat(net.target_slot, ch)
		ui.test.disabled = not (can_control and strength > 0 and cap > 0 and not blocked)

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
	_text("count", 30, 88, 628, 40, "安全说明   %d / 3       ·       DG-LAB 4" % [index + 1], 18, MINT)
	_text("topic", 30, 133, 625, 46, parts[0], 25)
	_text("first", 30, 190, 625, 80, parts[1], 20)
	_text("second", 30, 274, 625, 80, parts[2], 20)
	_btn("confirm", 30, 368, 628, 56, "", _check, "normal", 18)
	_btn("cancel", 30, 468, 144, 52, "取消", close_view)
	_btn("continue", 190, 468, 468, 52, "同意并连接官方服务" if index == Net.SAFETY_PAGES - 1 else "下一页", _advance, "gold")
	_sync_check()

func _sync_check():
	buttons.confirm.text = ("已确认    " if checked else "未确认    ") + SAFETY[net.acknowledged][3]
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

func _format_device(slot_id: String) -> String:
	var row: Dictionary = net.devices[slot_id]
	var conn := "已连接" if row.confirmed == 1 else ("未连接" if row.confirmed == 0 else "待确认")
	var power := net.device_power(slot_id)
	var p_txt := ("  电量 %d%%" % power) if power >= 0 else ""
	var text := "%s  ·  %s  ·  %s%s" % [row.name, net.device_label(row), conn, p_txt]
	if row.type in ["COYOTE_030", "COYOTE_020", "OVC_1"]:
		var a_val := str(row.a) if row.a >= 0 else "-"
		var b_val := str(row.b) if row.b >= 0 else "-"
		if row.type == "COYOTE_030":
			var lim_a := net.channel_limit(slot_id, 0)
			var lim_b := net.channel_limit(slot_id, 1)
			text += "    A %s/%d  B %s/%d" % [a_val, lim_a, b_val, lim_b]
			if net.channel_muted(slot_id, 0) or net.channel_muted(slot_id, 1):
				text += "  [静音]"
			if net.channel_overheat(slot_id, 0) or net.channel_overheat(slot_id, 1):
				text += "  [过热]"
		else:
			text += "    A %s  B %s" % [a_val, b_val]
	elif row.type == "PANTHER_1":
		text += "    强度 %s" % (str(row.a) if row.a >= 0 else "-")
	elif row.type == "BMTR_1":
		var pres = row.props.get("pressure")
		if pres is int or pres is float:
			text += "    压力 %s" % str(int(pres))
	return text

func _refresh(now):
	if labels.has("timer"):
		labels.timer.text = "还剩 %d 秒" % maxi(0, ceili((net.deadline - now) / 1000.))
	if labels.has("reported"):
		labels.reported.text = net.summary()
	for slot_id: String in _device_rows:
		if net.devices.has(slot_id):
			_device_rows[slot_id].text = _format_device(slot_id)
	if not _ch_ui.is_empty():
		_sync_controls()
	if _error_label and not net.last_op_error.is_empty():
		_error_label.text = net.last_op_error

func _process(_delta: float) -> void:
	if stale_phase != net.phase:
		_rebuild()
	else:
		_refresh(Time.get_ticks_msec())
