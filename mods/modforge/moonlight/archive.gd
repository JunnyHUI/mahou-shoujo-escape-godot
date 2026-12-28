# SPDX-License-Identifier: GPL-3.0-only
extends RefCounted

const LIMIT = 64 * 1024 * 1024
const COUNT = 2048
var error := ""

func valid_id(value) -> bool:
	if not value is String or value.is_empty() or value.length() > 64:
		return false
	for ch in value:
		if not ch.to_lower() in "abcdefghijklmnopqrstuvwxyz_0123456789-":
			return false
	return safe_name(value)

func safe_name(part: String) -> bool:
	if part.is_empty() or part.ends_with(".") or part.ends_with(" ") or part.length() > 150:
		return false
	for ch in part:
		if ch in "\\/:*?\"<>|" or ch.unicode_at(0) < 32:
			return false
	var stem := part.get_slice(".", 0).to_upper()
	if stem in ["CON", "PRN", "AUX", "NUL", "CONIN$", "CONOUT$"]:
		return false
	return not (stem.length() == 4 and stem.left(3) in ["COM", "LPT"] and stem.right(1).is_valid_int())

func folder(base: String, name: String) -> String:
	var dir := DirAccess.open(base)
	if not dir or not safe_name(name) or dir.is_link(name):
		return ""
	if not dir.dir_exists(name) and dir.make_dir(name) != OK:
		return ""
	return base.path_join(name)

func regular(path: String) -> bool:
	var parent := DirAccess.open(path.get_base_dir())
	return parent != null and safe_name(path.get_file()) and not parent.is_link(path.get_file()) and not parent.dir_exists(path.get_file())

func store(path: String, bytes: PackedByteArray) -> bool:
	if not regular(path):
		return false
	var pending := path + ".%d.part" % OS.get_process_id()
	if not regular(pending) or FileAccess.file_exists(pending):
		return false
	var output := FileAccess.open(pending, FileAccess.WRITE)
	if not output:
		return false
	output.store_buffer(bytes)
	output.close()
	if FileAccess.get_file_as_bytes(pending) == bytes and regular(path) and DirAccess.rename_absolute(pending, path) == OK:
		return true
	DirAccess.remove_absolute(pending)
	return false

func write_json(path: String, value) -> bool:
	return store(path, JSON.stringify(value, "\t").to_utf8_buffer())

func sha(bytes: PackedByteArray) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(bytes)
	return digest.finish().hex_encode()

# ZIPReader 不提供解压前的长度。先检查中央目录，再交给引擎解压。
func _sizes(raw: PackedByteArray) -> Dictionary:
	var end := raw.size() - 22
	if end < 0 or raw.decode_u32(end) != 0x06054b50 or raw.decode_u16(end + 20) != 0:
		return {}
	var count := raw.decode_u16(end + 10)
	var cursor := raw.decode_u32(end + 16)
	if count > COUNT or cursor + raw.decode_u32(end + 12) != end:
		return {}
	var seen := {}
	var sizes := {}
	var total := 0
	for index in count:
		if cursor + 46 > end or raw.decode_u32(cursor) != 0x02014b50:
			return {}
		if raw.decode_u16(cursor + 8) & 1 or raw.decode_u16(cursor + 10) not in [0, 8]:
			return {}
		var size := raw.decode_u32(cursor + 24)
		var start := cursor + 46
		var stop := start + raw.decode_u16(cursor + 28)
		total += size
		if total > LIMIT or stop > end or stop - start > 512:
			return {}
		var utf8 := raw.slice(start, stop)
		var key := utf8.get_string_from_utf8()
		if key.to_utf8_buffer() != utf8 or seen.has(key.to_lower()):
			return {}
		var parts := key.trim_suffix("/").split("/")
		if parts.size() > 16:
			return {}
		for part in parts:
			if not safe_name(part):
				return {}
		seen[key.to_lower()] = true
		if not key.ends_with("/"):
			sizes[key] = size
		cursor = stop + raw.decode_u16(cursor + 30) + raw.decode_u16(cursor + 32)
	return sizes if cursor == end else {}

func _reject(text: String) -> Dictionary:
	error = text
	return {}

func inspect(path: String) -> Dictionary:
	if not regular(path):
		return _reject("路径不可用")
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > LIMIT:
		return _reject("无法读取或超过 64 MiB")
	var raw := file.get_buffer(file.get_length())
	file.close()
	var sizes := _sizes(raw)
	if sizes.is_empty():
		return _reject("压缩格式、大小或文件路径不符合要求")
	var reader := ZIPReader.new()
	if reader.open(path) != OK:
		return _reject("无法打开压缩包")
	var names := reader.get_files()
	var files := {}
	for key in names:
		if key.ends_with("/"):
			continue
		if not sizes.has(key) or files.has(key):
			reader.close()
			return _reject("文件目录不一致")
		var bytes := reader.read_file(key)
		if bytes.size() != sizes[key]:
			reader.close()
			return _reject("内容长度异常")
		files[key] = bytes
	reader.close()
	if files.size() != sizes.size() or sha(raw) != FileAccess.get_sha256(path):
		return _reject("读取期间文件已改变")
	var prefix := ""
	if not files.has("mod.json"):
		var top: String = files.keys()[0].get_slice("/", 0) + "/"
		if files.has(top + "mod.json"):
			prefix = top
		else:
			var children := {}
			for name in files:
				if name.get_extension().to_lower() in ["zip", "mfmod"]:
					children[name] = files[name]
			if not children.is_empty():
				return {"children": children, "digest": sha(raw)}
			return _reject("缺少 mod.json")
	var content := {}
	for name in files:
		if not name.begins_with(prefix):
			return _reject("包内存在多个根目录")
		content[name.trim_prefix(prefix)] = files[name]
	if content["mod.json"].size() > 262144:
		return _reject("清单过大")
	var json := JSON.new()
	var text: String = content["mod.json"].get_string_from_utf8().trim_prefix("\uFEFF")
	if json.parse(text) != OK or not json.data is Dictionary:
		return _reject("无法解析 mod.json")
	var meta: Dictionary = json.data
	if not valid_id(meta.get("id")) or meta.get("api", 1) not in [1, 1.0]:
		return _reject("模组编号或接口版本不受支持")
	var entry = meta.get("entry", "main.gd")
	if not entry is String or not entry.ends_with(".gd") or not content.has(entry):
		return _reject("找不到入口脚本")
	if not meta.get("pck_replace", false) is bool or not meta.get("pcks", []) is Array:
		return _reject("资源包声明格式错误")
	var packs: Array = meta.get("pcks", []).duplicate()
	if meta.has("pck"):
		packs.push_front(meta.pck)
	for name in packs:
		if not name is String or not name.ends_with(".pck") or not content.has(name):
			return _reject("找不到声明的资源包")
	return {"meta":meta, "files":content, "entry":entry, "packs":packs, "digest":sha(raw)}

func unpack(package: Dictionary, cache: String) -> String:
	var root := folder(cache, package.digest)
	if root.is_empty():
		return ""
	for name in package.files:
		var parts: PackedStringArray = name.split("/")
		var directory := root
		for i in range(parts.size() - 1):
			directory = folder(directory, parts[i])
			if directory.is_empty():
				return ""
		var path := directory.path_join(parts[-1])
		var bytes: PackedByteArray = package.files[name]
		if not regular(path):
			return ""
		if FileAccess.file_exists(path) and FileAccess.get_sha256(path) == sha(bytes):
			continue
		if not store(path, bytes):
			return ""
	return root + "/"
