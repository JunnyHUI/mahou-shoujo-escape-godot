# SPDX-License-Identifier: GPL-3.0-only
extends RefCounted

var active := true
var host: Node
var mod_meta: Dictionary
var mod_id: String
var _root: String
var _resources := {}

func _init(owner: Node, package: Dictionary, root: String):
	host = owner
	mod_meta = package.meta.duplicate(true)
	mod_id = mod_meta.id
	_root = root
	for name in package.files:
		if name.to_lower().ends_with(".pck"):
			_resources[name] = host.archive.sha(package.files[name])

func log(message) -> void:
	host.log_line("[%s] %s" % [mod_id, str(message)])

func notify(message) -> void:
	if active:
		host.toast(str(message))

func player() -> Node:
	return host.get_parent().player() if active else null

func body() -> Node:
	return host.get_parent().body() if active else null

func online() -> Node:
	return host.get_node_or_null("/root/OnlineRoom") if active else null

func find_all(suffix: String) -> Array:
	var matches := []
	if active and not suffix.is_empty():
		for node in host.get_tree().root.find_children("*", "", true, false):
			var resource = node.get_script()
			while resource is Script:
				var path: String = resource.resource_path
				if path.ends_with(suffix) or (suffix.ends_with(".gd") and path.ends_with(suffix + "c")):
					matches.append(node)
					break
				resource = resource.get_base_script()
	return matches

func find_one(suffix: String) -> Node:
	var nodes := find_all(suffix)
	return null if nodes.is_empty() else nodes.front()

func add_tab(title: String, builder: Callable) -> void:
	if active and builder.is_valid():
		host.register_tab(self, title, builder)

func cache_dir() -> String:
	return _root

func _data_file(key: String) -> String:
	if not active or not host._directories_ok() or not host.archive.valid_id(key):
		return ""
	var dir: String = host.archive.folder(host.storage, mod_id)
	return "" if dir.is_empty() else dir.path_join(key + ".json")

func save_json(key: String, value) -> void:
	var path := _data_file(key)
	if path.is_empty() or not host.archive.write_json(path, value):
		self.log("无法写入数据 " + key)

func load_json(key: String):
	var path := _data_file(key)
	if path.is_empty() or not host.archive.regular(path) or not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null

func mounted_pcks() -> Array:
	var names := []
	for mount in host.mounts.values():
		if mount.owner == mod_id:
			names.append(mount.name)
	return names

func load_pck(path: String, replace_files := false) -> bool:
	if not active or not _resources.has(path) or (replace_files and not mod_meta.get("pck_replace", false)):
		return false
	var file := _root.path_join(path)
	if host.mounts.has(file):
		return host.mounts[file].overwrite == replace_files
	if not host.archive.regular(file) or FileAccess.get_sha256(file) != _resources[path]:
		return false
	if not ProjectSettings.load_resource_pack(file, replace_files):
		return false
	host.mounts[file] = {"owner":mod_id, "name":path, "overwrite":replace_files}
	return true
