extends ColorRect
## The title owns this view. No transfer can run during gameplay.
const Progress := preload("progress.gd")
const Files := preload("files.gd")
const Night := preload("res://factory/night_ui.gd")
const Finish := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const OUT := "user://portable_progress_export.json"

var menu: Control
var entry := Button.new()
var picker := Files.new()
var vault: Progress
var heading: Label
var summary: Label
var information: Label
var message: Label
var back: Button
var undo: Button
var write: Button
var read: Button
var dirty := false
var transferring := false

static func mount(title: Control) -> void:
	if title.has_node("PortableProgress"):
		return
	var view := new()
	view.name = "PortableProgress"
	title.add_child(view)

func _ready() -> void:
	hide()
	color = Color("#060920cd")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var title = get_parent()
	menu = title.get_node("Menu")
	entry.name = "Transfer"
	entry.text = "进度导入与导出"
	entry.position = Vector2(226,426)
	entry.size = Vector2(280,64)
	entry.add_theme_font_override("font",menu.get_node("Location").get_theme_font("font"))
	entry.add_theme_font_size_override("font_size",22)
	title._style_button(entry, false)
	menu.add_child(entry)
	title.utility_controls.append(entry)
	entry.visible = title.back_button.visible
	entry.pressed.connect(_open)
	var recovering := FileAccess.file_exists("user://moon_progress/pending")
	vault = Progress.new()
	if recovering and vault.startup_error().is_empty():
		# Cached profile and preset objects may predate the recovered files.
		menu.hide()
		get_tree().reload_current_scene.call_deferred()
		return
	_build()
	add_child(picker)
	picker.completed.connect(_picked)
	if not vault.startup_error().is_empty():
		_open()

func _build() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	Night.frame(panel)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 752
	column.add_theme_constant_override("separation",18)
	panel.add_child(column)
	heading = Finish.label("",34,Night.Gold,true)
	column.add_child(heading)
	summary = Finish.label("",23,Finish.Paper)
	column.add_child(summary)
	information = Finish.label("",21,Night.Violet)
	information.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	information.custom_minimum_size.y = 62
	column.add_child(information)
	message = Finish.label("",21,Finish.Mint)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.y = 36
	column.add_child(message)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",16)
	column.add_child(actions)
	back = _button(actions,"Back","返回",_close)
	undo = _button(actions,"Undo","撤销上一步",_undo)
	read = _button(actions,"Import","导入进度",_transfer.bind("progress"))
	write = _button(actions,"Export","导出进度",_transfer.bind("export"),true)

func _button(row: HBoxContainer, id: String, caption: String, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 68
	button.add_theme_font_size_override("font_size",22)
	Device.bind_menu_accept(button)
	Night.action(button,primary)
	button.pressed.connect(action)
	row.add_child(button)
	return button

func _open() -> void:
	if visible or transferring:
		return
	menu.hide()
	show()
	_refresh(vault.startup_error(),not vault.startup_error().is_empty())
	back.grab_focus()

func _refresh(text := "", failed := false) -> void:
	var blocked := not vault.startup_error().is_empty()
	var info := vault.summary()
	heading.text = "进度导入与导出"
	summary.text = "%s　·　%s\n%s" % [info.points, info.detail, info.time] if info.exists else "暂无进度"
	information.text = "导出可将当前进度保存为 JSON 文件。导入会替换当前进度，包含个人档、预设档、天赋与局内存档。"
	back.text = "退出游戏" if blocked else "返回"
	read.visible = not blocked
	write.visible = read.visible
	write.disabled = not info.exists or transferring
	read.disabled = transferring
	undo.visible = read.visible and not transferring and vault.can_undo()
	back.disabled = transferring
	message.text = text
	message.add_theme_color_override("font_color",Color("#ffb7c7") if failed else Finish.Mint)

func _close() -> void:
	if not visible or transferring:
		return
	if not vault.startup_error().is_empty():
		get_tree().quit()
		return
	if dirty:
		# Discard the old title's cached profile and presets before returning control.
		if get_tree().reload_current_scene() != OK:
			_refresh("刷新进度失败，请退出并重启游戏。",true)
		return
	hide()
	menu.show()
	if entry.visible:
		entry.grab_focus()
	else:
		get_parent().start_button.grab_focus()

func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _undo() -> void:
	if not visible or transferring:
		return
	var error := vault.undo()
	if error.is_empty():
		dirty = true
	_refresh("已撤销上一步。" if error.is_empty() else error,not error.is_empty())
	back.grab_focus()

func _transfer(kind: String) -> void:
	if not visible or transferring:
		return
	transferring = true
	_refresh("请在系统文件选择器中完成操作。")
	if kind == "progress":
		picker.request_import("progress")
	elif kind == "export":
		var error := vault.export_file(OUT)
		if error.is_empty():
			picker.request_export(OUT)
		else:
			_picked(kind,"",error)

func _picked(kind: String, path: String, error: String) -> void:
	if not transferring:
		return
	var importing := kind == "progress"
	if importing and error.is_empty():
		error = vault.import_file(path)
		if error.is_empty():
			dirty = true
	for temporary in [OUT,Files.STAGING.path_join("incoming.json")]:
		if FileAccess.file_exists(temporary):
			DirAccess.remove_absolute(temporary)
	transferring = false
	var success := "进度已导入，返回后生效。" if importing else "进度已导出。"
	_refresh(success if error.is_empty() else error,not error.is_empty() and error != "已取消")
	back.grab_focus()
