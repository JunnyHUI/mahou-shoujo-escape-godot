extends ColorRect
# Standalone pairing pages adapted from haimian667's PR #4 (065593e73648).
const Net := preload("res://factory/device/device_link.gd")
const Code := preload("res://third_party/qr/device_qr.gd")
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const W := 688
const H := 548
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
		"确认配对范围",
		"连接后，本机会访问郊狼官方服务，读取 App 上报的状态。请只用自己的 App 扫码，勿直播或分享二维码。",
		"游戏只读设备状态，不发送强度或波形。配对信息仅在本次运行中保留。",
		"我已读完并同意本次连接及只读配对"
	]
]

signal closed
@onready var net: Net = get_node("/root/DeviceLink")
var version := 4
var reading := false
var checked := false
var stale_phase := -1
var page: Control
var panel := Panel.new()
var buttons := {}
var labels := {}
var code: TextureRect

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
	theme = Style.make_theme(preload("res://factory/art/fonts/body.otf"), 19)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.add_child(panel)
	panel.add_theme_stylebox_override("panel", Style.box(Color("#191e36"),Style.Highlight,0,0,10))
	version = net.version
	_rebuild()

func close_view() -> void:
	if net.phase != Net.PAIRED:
		net.reset()
	hide()
	closed.emit()
	queue_free()

func _input(event: InputEvent) -> void:
	if not visible:return
	var back: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT
	var pad: bool = event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B,JOY_BUTTON_START]
	if back or pad or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_view()

func _btn(key, x, y, w, h, text, cb, tone = "normal", sz = 19):
	var b := Button.new()
	b.name = key
	b.text = text
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.add_theme_font_size_override("font_size",sz)
	Night.action(b,tone=="gold")
	if tone == "danger":
		b.add_theme_color_override("font_color",RED)
	Device.bind_menu_accept(b)
	b.pressed.connect(cb)
	page.add_child(b)
	buttons[key] = b
	if tone == "mint": _select(b,true)
	return b

func _select(button: Button, on: bool) -> void:
	Night.action(button)
	if on:
		button.add_theme_stylebox_override("normal",Style.box(Color("#1c464b"),MINT,12,5,6))
		button.add_theme_color_override("font_color",MINT)

func _text(key, x, y, w, h, text, sz = 19, color = TEXT):
	var label := Style.label(text,sz,color)
	label.position = Vector2(x,y)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_constant_override("outline_size", 0)
	label.clip_text = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override("line_spacing", 4)
	page.add_child(label)
	label.size = Vector2(w,h)
	labels[key] = label
	return label


func _rule(y):
	var b = ColorRect.new()
	page.add_child(b)
	b.color = Color("314360")
	b.size = Vector2(W - 60, 1)
	b.position = Vector2(30, y)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE



func _rebuild():
	if page:
		panel.remove_child(page)
		page.queue_free()
	buttons.clear()
	labels.clear()
	code = null
	page = Control.new()
	panel.add_child(page)
	panel.custom_minimum_size = Vector2(W,H if reading or net.phase in [Net.CONNECTING,Net.SCAN] else 332)
	page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text("title", 30, 12, 182, 54, "郊狼", 30, GOLD)
	_text("hint", 116, 17, 390, 48, "只读配对", 18, MUTED)
	_btn("close", W - 126, 16, 96, 44, "关闭", close_view)
	_rule(75)
	stale_phase = net.phase
	if reading:
		_safety()
	elif net.phase == Net.CONNECTING or net.phase == Net.SCAN:
		_scanning()
	else:
		_dashboard()
	_refresh(Time.get_ticks_msec())
	set_process(net.phase != Net.IDLE)
	if reading:buttons.confirm.grab_focus()
	elif buttons.has("read"):buttons.read.grab_focus()
	else:buttons.close.grab_focus()


func _dashboard():
	if net.phase == Net.PAIRED:
		_text("bound", 30, 88, 600, 44, "已配对  ·  DG-LAB App %d.0" % version, 24, MINT)
		_text("reported", 30, 136, 622, 46, "", 19)
		_text("danger", 30, 181, 625, 53, "实体输出请在 App 内操作。断开配对前，请先在设备上停止输出。", 18, RED)
		_btn("again", 30, 246, 302, 50, "重新绑定", _again)
		_btn("disconnect", 348, 246, 310, 50, "断开配对", _disconnect, "danger")
	else:
		_text("choose", 30, 85, 628, 47, "选择手机上的 DG-LAB App 版本", 21)
		for ver in [4, 3]:
			_btn(
				"v" + str(ver),
				30 if ver == 4 else 348,
				141,
				302 if ver == 4 else 310,
				52,
				("已选    " if ver == version else "") + "App %d.0" % ver,
				_pick.bind(ver),
				"mint" if ver == version else "normal"
			)
		_text(
			"notice",
			30,
			201,
			628,
			38,
			net.notice if net.notice else "确认安全说明后连接官方服务。",
			17,
			RED if net.notice else MUTED
		)
		_btn("read", 30, 246, 628, 50, "阅读安全说明并配对", _read, "gold")

func _read():
	if net.phase != Net.IDLE:
		return
	net.reset()
	reading = true
	checked = false
	_rebuild()


func _pick(ver):
	version = ver
	net.notice = ""
	_rebuild()


func _safety():
	var index = net.acknowledged
	var parts = SAFETY[index]
	_text("count", 30, 88, 628, 40, "安全说明   %d / 3       ·       App %d.0" % [index + 1, version], 18, MINT)
	_text("topic", 30, 133, 625, 46, parts[0], 25)
	_text("first", 30, 190, 625, 80, parts[1], 20)
	_text("second", 30, 274, 625, 80, parts[2], 20)
	_btn("confirm", 30, 368, 628, 56, "", _check, "normal", 18)
	_btn("cancel", 30, 468, 144, 52, "取消", _disconnect)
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
		net.start(version)
	_rebuild()


func _scanning():
	_text("scan", 30, 87, 628, 53, "使用 DG-LAB App %d.0 扫码" % version, 23)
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
	net.reset("请选择 App 版本并重新阅读安全说明。")
	_rebuild()


func _disconnect():
	reading = false
	checked = false
	net.reset()
	_rebuild()



func _refresh(now):
	if labels.has("timer"):
		labels.timer.text = "还剩 %d 秒" % maxi(0, ceili((net.deadline - now) / 1000.))
	if labels.has("reported"):
		labels.reported.text = net.summary()

func _process(_delta: float) -> void:
	if stale_phase != net.phase:
		_rebuild()
	else:
		_refresh(Time.get_ticks_msec())
