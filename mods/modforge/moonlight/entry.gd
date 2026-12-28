# SPDX-License-Identifier: GPL-3.0-only
extends Node

const Mode = preload("res://factory/build_mode.gd")
var archive
var api_type: GDScript
var market
var base: String
var bundled := false
var mods: String
var data: String
var cache: String
var storage: String
var config: String
var address := "http://127.0.0.1:8899"
var order := []
var disabled := []
var records := []
var mounts := {}
var errors := PackedStringArray()
var P: PanelContainer
var tabs: TabContainer
var installed: VBoxContainer
var status: Label
var confirm: ConfirmationDialog
var removing := {}
var busy := false
var ready_to_load := false

func _script(file: String) -> GDScript:
	if bundled: return load("res://mods/modforge/moonlight/" + file)
	var path := base.path_join(file)
	var source := GDScript.new()
	source.source_code = FileAccess.get_file_as_string(path).trim_prefix("\uFEFF")
	if source.reload() != OK or not source.can_instantiate():
		push_error("月光工坊无法载入 " + file)
		return null
	return source

func _ready() -> void:
	if not Mode.allows_tools() or not get_parent().has_signal("session_changed"):
		return
	# EscapeModBridge 按文本编译入口。用同一个显式参数定位配套文件。
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--modforge="):
			base = argument.trim_prefix("--modforge=").replace("\\", "/").get_base_dir()
			break
	if base.is_empty():
		bundled = true
		base = ProjectSettings.globalize_path("user://moonlight")
		if DirAccess.make_dir_recursive_absolute(base) != OK:
			push_error("无法建立月光工坊目录")
			return
	else:
		if not base.is_absolute_path(): return
		for name in ["archive.gd", "api.gd", "market.gd", "shortcuts.gd"]:
			if not FileAccess.file_exists(base.path_join(name)) or DirAccess.open(base).is_link(name):
				push_error("月光工坊缺少本地文件 " + name)
				return
	var parser := _script("archive.gd")
	api_type = _script("api.gd")
	var shop := _script("market.gd")
	var layout := _script("shortcuts.gd")
	if not parser or not api_type or not shop or not layout:
		return
	archive = parser.new()
	mods = archive.folder(base, "mods")
	data = archive.folder(base, "data")
	if not data.is_empty():
		cache = archive.folder(data, "cache")
		storage = archive.folder(data, "plugins")
	if "" in [mods, cache, storage]:
		push_error("无法建立框架目录，请检查权限及链接。")
		return
	config = data.path_join("config.json")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	market = shop.new()
	add_child(market)
	market.setup(self, page("模组市场"))
	var shortcuts = layout.new()
	add_child(shortcuts)
	shortcuts.setup(self)
	scan()

func log_line(message: String) -> void:
	print("[Moonlight] ", message)

func toast(message: String) -> void:
	log_line(message)
	if status:
		status.text = message.get_slice("\n", 0)
		status.tooltip_text = message

func _read_config() -> bool:
	if not archive.regular(config):
		return false
	if not FileAccess.file_exists(config):
		order.clear()
		disabled.clear()
		return true
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(config)) != OK or not json.data is Dictionary:
		return false
	var settings: Dictionary = json.data
	for key in ["disabled", "order"]:
		if not settings.get(key, []) is Array:
			return false
		for id in settings.get(key, []):
			if not archive.valid_id(id):
				return false
	if not settings.get("market", address) is String:
		return false
	order = settings.get("order", []).map(func(id): return id.to_lower())
	disabled = settings.get("disabled", []).map(func(id): return id.to_lower())
	address = settings.get("market", address)
	return true

func save_options() -> bool:
	if ready_to_load and _directories_ok() and archive.write_json(config, {"order":order, "disabled":disabled, "market":address}):
		return true
	toast("配置未保存，请检查 data/config.json。")
	return false

func _gather(path: String, grouped: Dictionary, outer := "") -> void:
	var pack: Dictionary = archive.inspect(path)
	if pack.is_empty():
		errors.append(path.get_file() + " · " + archive.error)
		return
	if pack.has("children"):
		if not outer.is_empty():
			errors.append("只允许一层合集 · " + path.get_file())
			return
		for name in pack.children:
			var nested: PackedByteArray = pack.children[name]
			var temp := cache.path_join(archive.sha(nested) + ".mfmod")
			if archive.store(temp, nested):
				_gather(temp, grouped, path)
			else:
				errors.append("无法缓存合集中的 " + name)
		return
	var id: String = pack.meta.id.to_lower()
	if grouped.has(id):
		errors.append("已跳过重复编号 %s · %s" % [id, path.get_file()])
		return
	grouped[id] = {"key":id, "path":path, "meta":pack.meta, "state":"待加载",
		"bundle":outer, "digest":pack.digest, "node":null, "api":null, "pages":[]}

func scan() -> void:
	if busy:
		return
	busy = true
	errors.clear()
	ready_to_load = _directories_ok() and _read_config()
	if not ready_to_load:
		for row in records:
			_stop(row)
		records.clear()
		toast("配置损坏或目录不可用，已暂停加载。")
		_refresh()
		busy = false
		return
	var grouped := {}
	var files := DirAccess.get_files_at(mods)
	files.sort()
	for name in files:
		if name.get_extension().to_lower() in ["zip", "mfmod"]:
			_gather(mods.path_join(name), grouped)
	var next := []
	for id in order + grouped.keys():
		if grouped.has(id) and not next.has(id):
			next.append(id)
	order = next
	market.address.text = address
	if save_options():
		# Godot 不会卸载已经挂载的资源。保留未改动的实例，避免二次初始化。
		for prior in records:
			var fresh: Dictionary = grouped.get(prior.key, {})
			if prior.api and is_instance_valid(prior.node) and prior.key not in disabled and _mounted(prior.key) and fresh.get("digest") == prior.digest:
				prior.path = fresh.path
				prior.bundle = fresh.bundle
				grouped[prior.key] = prior
			else:
				_stop(prior)
		records.clear()
		for id in order:
			var row: Dictionary = grouped[id]
			records.append(row)
			if id in disabled:
				row.state = "已禁用"
			elif not row.api:
				_start(row)
		var summary := "已识别 %d 个模组，跳过 %d 项。" % [records.size(), errors.size()]
		if not mounts.is_empty():
			summary += "资源包及其顺序变更需重启生效。"
		toast(summary)
	else:
		for row in records:
			_stop(row)
		records.clear()
		ready_to_load = false
	_refresh()
	busy = false

func _directories_ok() -> bool:
	return archive.folder(base, "mods") == mods and archive.folder(base, "data") == data and archive.folder(data, "cache") == cache and archive.folder(data, "plugins") == storage

func _mounted(key: String) -> bool:
	for resource in mounts.values():
		if resource.owner.to_lower() == key:
			return true
	return false

class StartupReport extends Logger:
	var failure := ""
	func _log_error(_fn: String, _file: String, _line: int, code: String, message: String,
			_notify: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind != Logger.ERROR_TYPE_WARNING and failure.is_empty():
			failure = message if not message.is_empty() else code

func _start(row: Dictionary, reread := false) -> void:
	if _mounted(row.key):
		row.state = "资源已挂载，请重启"
		return
	if not _directories_ok():
		row.state = "请检查目录"
		return
	var pack: Dictionary = archive.inspect(row.path)
	if pack.is_empty():
		row.state = archive.error
		return
	if not pack.has("meta") or pack.meta.id.to_lower() != row.key or (not reread and pack.digest != row.digest):
		row.state = "文件已变化，请重新扫描"
		return
	var root: String = archive.unpack(pack, cache)
	if root.is_empty():
		row.state = "无法写入缓存"
		return
	row.meta = pack.meta
	row.digest = pack.digest
	var monitor := StartupReport.new()
	OS.add_logger(monitor)
	var why := _initialize(row, pack, root)
	OS.remove_logger(monitor)
	if not monitor.failure.is_empty():
		why = monitor.failure
	if not why.is_empty() or not is_instance_valid(row.node) or row.node.is_queued_for_deletion():
		row.state = "初始化失败 " + why
		_stop(row)
		log_line(row.key + " " + row.state)
		return
	row.state = "已启用"
	log_line("已启动 " + row.key)

func _initialize(row: Dictionary, pack: Dictionary, root: String) -> String:
	var script := GDScript.new()
	script.source_code = pack.files[pack.entry].get_string_from_utf8().trim_prefix("\uFEFF")
	if script.reload() != OK or not script.can_instantiate() or not ClassDB.is_parent_class(script.get_instance_base_type(), "Node"):
		return "入口必须能实例化为 Node"
	row.api = api_type.new(self, pack, root)
	for path in pack.packs:
		if not row.api.load_pck(path, pack.meta.get("pck_replace", false)):
			return "无法挂载 " + path
	row.node = script.new()
	if not is_instance_valid(row.node) or not row.node.has_method("mod_init") or row.node.get_method_argument_count("mod_init") != 1:
		return "缺少 mod_init(api)"
	add_child(row.node)
	var result = row.node.call("mod_init", row.api)
	return "模组拒绝启动" if result is bool and not result else ""

func _stop(row: Dictionary) -> void:
	if is_instance_valid(row.node):
		if row.node.has_method("mod_shutdown") and row.node.is_inside_tree():
			row.node.call("mod_shutdown")
		if is_instance_valid(row.node):
			if row.node.get_parent() == self:
				remove_child(row.node)
			row.node.queue_free()
	if row.api:
		row.api.active = false
	for view in row.pages:
		if is_instance_valid(view):
			tabs.remove_child(view)
			view.queue_free()
	row.pages.clear()
	row.node = null
	row.api = null

func register_tab(api, title: String, build: Callable) -> void:
	for row in records:
		if row.api == api:
			var content := page(title)
			row.pages.append(content.get_parent())
			build.call(content)
			return

func _toggle(row: Dictionary) -> void:
	if busy or row not in records:
		return
	var previous := disabled.duplicate()
	var enable: bool = row.key in disabled
	if enable:
		disabled.erase(row.key)
	else:
		disabled.append(row.key)
	if not save_options():
		disabled = previous
		return
	busy = true
	if enable:
		_start(row)
	else:
		_stop(row)
		row.state = "已禁用"
	busy = false
	_refresh()
	if not mounts.is_empty():
		toast("已挂载的资源包将在重启后更新。")

func _reload(row: Dictionary) -> void:
	if busy or row not in records or row.key in disabled:
		return
	if _mounted(row.key):
		toast("已挂载的资源包无法单独重载，请重启游戏。")
		return
	busy = true
	_stop(row)
	_start(row, true)
	busy = false
	_refresh()

func _move(row: Dictionary, step: int) -> void:
	var from := records.find(row)
	var target := from + step
	if busy or from < 0 or target < 0 or target >= records.size():
		return
	order.remove_at(from)
	order.insert(target, row.key)
	if not save_options():
		order.remove_at(target)
		order.insert(from, row.key)
		return
	records.remove_at(from)
	records.insert(target, row)
	_refresh()
	toast("已保存顺序。重新扫描或重启后生效。" if mounts.is_empty() else "已保存顺序。已挂载资源，请重启游戏。")

func _ask(row: Dictionary) -> void:
	removing = row
	confirm.dialog_text = "删除 mods 中的 %s？模组数据将保留。" % row.path.get_file()
	confirm.popup_centered()

func _remove() -> void:
	if busy or removing not in records or not removing.bundle.is_empty():
		return
	var path: String = removing.path
	if path.get_base_dir() != mods or archive.folder(base, "mods") != mods or not archive.regular(path) or FileAccess.get_sha256(path) != removing.digest:
		toast("文件已改变，请重新扫描。")
		return
	if DirAccess.remove_absolute(path) != OK:
		toast("无法删除模组。")
		return
	_stop(removing)
	order.erase(removing.key)
	records.erase(removing)
	removing = {}
	save_options()
	_refresh()

func _exit_tree() -> void:
	for row in records:
		if row.api:
			row.api.active = false

func _build() -> void:
	var overlay := CanvasLayer.new()
	overlay.layer = 105
	add_child(overlay)
	P = PanelContainer.new()
	overlay.add_child(P)
	P.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	P.anchor_left = 0.06
	P.anchor_top = 0.065
	P.anchor_right = 0.94
	P.anchor_bottom = 0.935
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("10192afc")
	skin.border_color = Color("7acac5")
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(12)
	skin.set_content_margin_all(18)
	P.add_theme_stylebox_override("panel", skin)
	if ResourceLoader.exists("res://factory/art/fonts/body.otf"):
		P.theme = Theme.new()
		P.theme.default_font = load("res://factory/art/fonts/body.otf")
	P.hide()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	P.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := label(header, "月光工坊  ·  ModForge")
	title.add_theme_font_size_override("font_size", 24)
	title.modulate = Color("ffdb92")
	if bundled: button(header, "打开模组目录", func(): OS.shell_open(mods))
	button(header, "重新扫描", scan)
	button(header, "关闭  F10", P.hide)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(tabs)
	installed = page("已安装")
	status = label(column, "")
	status.custom_minimum_size.y = 26
	status.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	confirm = ConfirmationDialog.new()
	confirm.title = "卸载模组"
	confirm.confirmed.connect(_remove)
	P.add_child(confirm)

func page(title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	tabs.set_tab_title(tabs.get_tab_count() - 1, title)
	var content := VBoxContainer.new()
	scroll.add_child(content)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	return content

func label(parent: Control, text: String) -> Label:
	var item := Label.new()
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.text = text
	item.clip_text = true
	item.tooltip_text = text
	parent.add_child(item)
	return item

func button(parent: Control, text: String, action: Callable, locked := false) -> Button:
	var control := Button.new()
	control.text = text
	control.custom_minimum_size = Vector2(65, 38)
	control.disabled = locked
	control.pressed.connect(action)
	parent.add_child(control)
	return control

func clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _refresh() -> void:
	clear(installed)
	for line in errors:
		label(installed, line).modulate = Color("ffa185")
	if records.is_empty():
		label(installed, "将可信的 .mfmod 或 .zip 放到入口旁的 mods 目录，再重新扫描。")
	for i in records.size():
		var row: Dictionary = records[i]
		var header := HBoxContainer.new()
		installed.add_child(header)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(info)
		var meta: Dictionary = row.meta
		label(info, "%d. %s  %s" % [i + 1, meta.get("name", meta.id), meta.get("version", "")])
		var source: String = row.path if row.bundle.is_empty() else row.bundle
		var sub := label(info, "%s  ·  %s  ·  %s" % [row.state, meta.get("author", meta.id), source.get_file()])
		sub.modulate = Color("8ce5d1") if row.state == "已启用" else Color("ffd497")
		sub.tooltip_text += "\n" + str(meta.get("description", ""))
		button(header, "上移", _move.bind(row, -1), i == 0)
		button(header, "下移", _move.bind(row, 1), i == records.size() - 1)
		button(header, "启用" if row.key in disabled else "禁用", _toggle.bind(row))
		button(header, "重载", _reload.bind(row), row.key in disabled)
		button(header, "卸载", _ask.bind(row), not row.bundle.is_empty())
		installed.add_child(HSeparator.new())

func _input(event: InputEvent) -> void:
	if not P or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_F10:
			P.visible = not P.visible
		KEY_ESCAPE:
			if not P.visible:
				return
			P.hide()
		KEY_F3:
			if not P.visible:
				return
			tabs.current_tab = (tabs.current_tab + 1) % tabs.get_tab_count()
		_:
			return
	get_viewport().set_input_as_handled()
