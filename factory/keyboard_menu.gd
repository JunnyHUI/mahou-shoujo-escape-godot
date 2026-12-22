extends VBoxContainer

const Keys := preload("res://factory/key_bindings.gd")
const Style := preload("res://factory/interface_finish.gd")
const Night := preload("res://factory/night_ui.gd")
const Device := preload("res://factory/input_device.gd")

var tabs := {}
var buttons := {}
var caps := {}
var page := "移动"
var listening: StringName = &""
var pending := {}
var status := Style.label("", 17, Style.Quiet)
var confirm := Button.new()
var cancel := Button.new()
var reset := Button.new()
var grid := GridContainer.new()
@onready var settings := get_node("/root/KeyboardBindings") as Keys

func _button(parent: Container, button: Button, caption: String, callback: Callable) -> void:
	button.text = caption
	button.custom_minimum_size = Vector2(90,45)
	Night.action(button)
	Device.bind_menu_accept(button)
	button.pressed.connect(callback)
	parent.add_child(button)

func _ready() -> void:
	add_theme_constant_override("separation", 16)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	for group in Keys.Groups:
		var tab := Button.new()
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		_button(bar,tab,group,select_page.bind(group))
		tab.toggle_mode = true
		tab.add_theme_color_override("font_pressed_color", Night.Gold)
		tabs[group] = tab
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 8)
	grid.custom_minimum_size = Vector2(694, 6*53+5*8)
	add_child(grid)
	for action in Keys.labels:
		var button := Button.new()
		_button(grid,button,Keys.labels[action],listen.bind(action))
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 53
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size",18)
		var cap := Style.label("",17,Night.Gold)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(cap)
		cap.set_anchors_preset(PRESET_CENTER_RIGHT)
		cap.offset_left = -115
		cap.offset_right = -10
		cap.offset_top = -17
		cap.offset_bottom = 17
		cap.add_theme_stylebox_override("normal",Style.box(Night.Ink,Night.Rim,4,0,5))
		caps[action] = cap
		buttons[action] = button
	add_child(HSeparator.new())
	var foot := HBoxContainer.new()
	add_child(foot)
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(status)
	_button(foot,confirm,"交换",_accept)
	_button(foot,cancel,"取消",stop)
	_button(foot,reset,"恢复默认",_reset)
	select_page(page)

func select_page(group: String) -> void:
	page = group
	for key in tabs:
		tabs[key].set_pressed_no_signal(key == group)
	for action in buttons:
		buttons[action].visible = Keys.Groups[group].has(action)
	stop()

func _refresh(message: String = "") -> void:
	for action in buttons:
		var waiting: bool = listening == action
		var label := Keys.label(action)
		var cap: Label = caps[action]
		cap.text = label
		if waiting:
			cap.text = "请按键" if pending.is_empty() else label + " → " + Keys.key_name(pending[action])
			if cap.text.length() > 10: cap.text = Keys.key_name(pending[action])
		cap.add_theme_color_override("font_color",Style.Ink if waiting else (Night.Gold if Keys.bindings[action] == Keys.defaults[action] else Style.Mint))
		cap.add_theme_stylebox_override("normal",Style.box(Night.Gold if waiting else Night.Ink,Night.Gold if waiting else Night.Rim,4,0,5))
		buttons[action].accessibility_name = Keys.labels[action] + "　" + cap.text
	confirm.visible = not pending.is_empty()
	cancel.visible = listening != &"" or confirm.visible
	reset.visible = not cancel.visible
	reset.disabled = Keys.bindings == Keys.defaults
	status.text = message
	if message.is_empty():
		match page:
			"移动": status.text = "方向键也可移动。防摔、挣扎和挂钩沿用移动键。"
			"法术栏": status.text = "快捷键跟随栏位，拖动法术可换位。"
			"小游戏": status.text = "撬锁也可用回车或鼠标左键。"
			_: status.text = "选中操作，再按新键。"

func stop() -> void:
	listening = &""
	pending = {}
	_refresh()

func listen(action: StringName) -> void:
	pending = {}
	listening = action
	_refresh("按下「%s」的新键，Esc 取消。" % Keys.labels[action])

func _reset() -> void:
	listening = &""
	pending = Keys.defaults
	confirm.text = "恢复"
	_refresh("恢复所有键盘按键的默认设置？")
	cancel.grab_focus()

func _accept() -> void:
	var saved := settings.save_layout(pending)
	var action := listening
	stop()
	if not saved: status.text = "已生效，暂未保存。"
	if action != &"": buttons[action].grab_focus()
	else: tabs[page].grab_focus()

func handle(event: InputEvent) -> bool:
	if not cancel.visible: return false
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		stop()
		return true
	if not pending.is_empty() or not event is InputEventKey: return false
	if not event.pressed or event.echo: return true
	var code := Keys.code_of(event)
	if not Keys.allowed(code) or event.alt_pressed or event.is_command_or_control_pressed() or event.meta_pressed:
		status.text = "这个键不可用，请按其他键。"
		return true
	if code == Keys.bindings[listening]:
		stop()
		return true
	var other := Keys.conflict(Keys.bindings, listening, code)
	var proposal := Keys.bindings.duplicate()
	proposal[listening] = code
	if other != &"": proposal[other] = Keys.bindings[listening]
	if not Keys.valid(proposal):
		status.text = "交换后仍有冲突，请按其他键。"
		return true
	pending = proposal
	if other == &"":
		_accept()
	else:
		confirm.text = "交换"
		_refresh("%s 已用于「%s」。与「%s」交换？" % [Keys.key_name(code),Keys.labels[other],Keys.labels[listening]])
		cancel.grab_focus()
	return true
