# SPDX-License-Identifier: GPL-3.0-only
extends Node

var host
var _layout := ConfigFile.new()
var _layout_path: String
var _drag_button: Button
var _drag_key := ""
var _drag_start := Vector2.ZERO
var _drag_origin := Vector2.ZERO
var _dragging := false
var _drag_delta := Vector2.ZERO
var _pause_home: Control
var _hidden_maps: Array[CanvasLayer] = []

func setup(owner: Node) -> void:
	host = owner
	process_priority = 1000
	_layout_path = host.data.path_join("layout.cfg")
	if host.archive.regular(_layout_path) and FileAccess.file_exists(_layout_path):
		_layout.load(_layout_path)
	get_tree().scene_changed.connect(_connect_scene)
	_connect_scene()

func _connect_scene() -> void:
	var scene := get_tree().current_scene
	if not scene:
		return
	if scene.scene_file_path == "res://factory/title_screen.tscn":
		var menu := scene.get_node_or_null("Menu") as Control
		if menu and menu.has_node("Actions/Start"):
			_shortcut(menu)
	var pause := scene.get_node_or_null("Overlay/Location/PauseMenu") as Control
	if pause:
		var watch := _attach_pause.bind(pause)
		if not pause.visibility_changed.is_connected(watch):
			pause.visibility_changed.connect(watch)
		_attach_pause(pause)

func _attach_pause(pause: Control) -> void:
	var sound := pause.find_child("Audio", true, false)
	if sound and sound.has_node("../Resolution"):
		_pause_home = sound.get_parent() as Control
		_shortcut(pause)

func _shortcut(parent: Control) -> void:
	if parent.has_node("ModForgeShortcut"):
		return
	var button := Button.new()
	button.name = "ModForgeShortcut"
	button.text = "月光工坊  F10"
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.focus_mode = Control.FOCUS_NONE
	button.size = Vector2(240, 44)
	button.pressed.connect(host.P.show)
	parent.add_child(button)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse and is_instance_valid(_drag_button):
		_drag_event(event)

func _screen_size() -> Vector2:
	return get_viewport().get_visible_rect().size

func _button_span(button: Button) -> Vector2:
	return (button.get_global_transform_with_canvas().get_scale() * button.size).abs()

func _screen_origin(button: Button) -> Vector2:
	return button.get_global_transform_with_canvas().origin

func _put(button: Button, target: Vector2) -> void:
	var limit := (_screen_size() - _button_span(button)).max(Vector2.ZERO)
	var at := target.clamp(Vector2.ZERO, limit)
	var parent := button.get_parent() as Control
	button.position = parent.get_global_transform_with_canvas().affine_inverse() * at

func _arrange_shortcut(button: Button, key: String, fallback: Vector2) -> void:
	if not is_instance_valid(button) or not button.is_inside_tree():
		return
	if not button.has_meta(&"_mf_drag"):
		button.set_meta(&"_mf_drag", true)
		button.gui_input.connect(_press_shortcut.bind(button, key))
	if button == _drag_button and _dragging:
		_put(button, _drag_origin + _drag_delta)
		return
	var point = _layout.get_value("buttons", key, fallback) if _layout.has_section_key("buttons", key) else null
	if point is Vector2 and point.is_finite():
		fallback = point * (_screen_size() - _button_span(button)).max(Vector2.ZERO)
	_put(button, fallback)

func _press_shortcut(event: InputEvent, button: Button, key: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not button.disabled:
		_drag_button = button
		_drag_key = key
		_drag_start = button.get_global_transform_with_canvas() * event.position
		_drag_origin = _screen_origin(button)
		_drag_delta = Vector2.ZERO
		_dragging = false

func _drag_event(event: InputEventMouse) -> void:
	if not is_instance_valid(_drag_button) or not _drag_button.is_visible_in_tree():
		_drag_button = null
		return
	var release: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed
	if not release and not event is InputEventMouseMotion:
		return
	_drag_delta = event.position - _drag_start
	if not _dragging and _drag_delta.length() >= 6.0:
		_dragging = true
		# 取消按钮刚才的按下状态，让松手只结束拖动。普通单击仍交给原按钮。
		_drag_button.disabled = true
		_drag_button.disabled = false
	if _dragging:
		_put(_drag_button, _drag_origin + _drag_delta)
		if release:
			var area := (_screen_size() - _button_span(_drag_button)).max(Vector2.ONE)
			_layout.set_value("buttons", _drag_key, _screen_origin(_drag_button) / area)
			if not host.archive.store(_layout_path, _layout.encode_to_text().to_utf8_buffer()):
				host.toast("无法保存按钮位置，请检查 data 目录。")
	if release:
		_drag_button = null
		_dragging = false

func _map_visibility(title: bool) -> void:
	# 只隐藏小地图所在的画布层。面板自身的显示开关仍由小地图模组管理。
	if not title:
		for layer in _hidden_maps:
			if is_instance_valid(layer):
				layer.show()
		_hidden_maps.clear()
		return
	for rec in host.records:
		if not is_instance_valid(rec.node):
			continue
		var layer := (rec.node as Node).get_node_or_null("MinimapLayer") as CanvasLayer
		if layer and layer.visible and layer.has_node("MinimapPanel"):
			if layer not in _hidden_maps:
				_hidden_maps.append(layer)
			layer.hide()

func _title_layout(menu: Control) -> void:
	var origin := (menu.get_node("Actions") as Control).position
	var alert := menu.get_node_or_null("AlertSummary") as Button
	var back := menu.get_node_or_null("Return") as Button
	var offset := -70.0 if alert and alert.button_pressed else (266.0 if back and back.visible else 210.0)
	var anchor := origin + Vector2(0, offset)
	var xf := menu.get_global_transform_with_canvas()
	var workshop := menu.get_node_or_null("ModForgeShortcut") as Button
	if workshop:
		workshop.size = Vector2(240, 56)
		_arrange_shortcut(workshop, "title", xf * anchor)
	# 联机模组会在每帧重新定位。只按它持有的对象识别按钮，原版也有名为 DevicePair 的按钮。
	var room := get_node_or_null("/root/OnlineRoom")
	if room == null:
		return
	for key in ["entry", "device_entry"]:
		var button = room.get(key)
		if not is_instance_valid(button) or not button is Button or button.get_parent() != menu:
			continue
		var first: bool = key == "entry"
		button.size = Vector2(196 if first else 168, 56)
		_arrange_shortcut(button, key, xf * (anchor + Vector2(252 if first else 460, 0)))

func _process(_dt: float) -> void:
	var scene := get_tree().current_scene
	var title := scene != null and scene.scene_file_path == "res://factory/title_screen.tscn"
	_map_visibility(title)
	if title:
		var menu := scene.get_node_or_null("Menu") as Control
		if menu and menu.has_node("Actions/Start"):
			_title_layout(menu)
	elif is_instance_valid(_pause_home):
		var pause := scene.get_node_or_null("Overlay/Location/PauseMenu") if scene else null
		var button := pause.get_node_or_null("ModForgeShortcut") as Button if pause else null
		if button:
			button.visible = _pause_home.is_visible_in_tree()
			if button.visible:
				_arrange_shortcut(button, "pause", Vector2(_screen_size().x - _button_span(button).x - 28, 28))
