# SPDX-License-Identifier: GPL-3.0-only
extends Node

var host
var address: LineEdit
var rows: VBoxContainer
var connection: HTTPRequest
var index_url := ""

func setup(owner: Node, page: VBoxContainer) -> void:
	host = owner
	var header := HBoxContainer.new()
	page.add_child(header)
	address = LineEdit.new()
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.text = host.address
	header.add_child(address)
	host.button(header, "获取目录", refresh)
	host.button(header, "取消请求", cancel)
	host.label(page, "模组拥有游戏的文件、网络和进程权限。请只安装可信来源的模组。")
	rows = VBoxContainer.new()
	page.add_child(rows)

func cancel() -> void:
	if is_instance_valid(connection):
		connection.cancel_request()
		connection.queue_free()
		connection = null
		host.toast("已取消请求。")

func refresh() -> void:
	if not host.ready_to_load:
		host.toast("请先修复配置并重新扫描。")
		return
	var url := address.text.strip_edges().trim_suffix("/")
	if not (url.begins_with("http://") or url.begins_with("https://")) or url.get_slice("://", 1).is_empty() or "@" in url or "?" in url or "#" in url:
		host.toast("请填写 HTTP 或 HTTPS 市场地址，不要附带身份凭证或查询参数。")
		return
	var previous: String = host.address
	host.address = url
	if not host.save_options():
		host.address = previous
		return
	index_url = url
	host.clear(rows)
	_request(index_url + "/api/mods", {})

func download(item: Dictionary) -> void:
	if index_url.is_empty():
		return
	var endpoint := "/api/mods/%s/download?version=%s" % [item.id, item.version.uri_encode()]
	_request(index_url + endpoint, item)

func _request(url: String, item: Dictionary) -> void:
	cancel()
	connection = HTTPRequest.new()
	add_child(connection)
	connection.timeout = 20.0
	connection.max_redirects = 0
	connection.body_size_limit = 1048576 if item.is_empty() else host.archive.LIMIT
	connection.request_completed.connect(_done.bind(item, connection), CONNECT_ONE_SHOT)
	if connection.request(url) != OK:
		cancel()
		host.toast("无法发起请求，请检查市场地址。")
	else:
		host.toast("正在获取市场目录…" if item.is_empty() else "正在下载 " + item.id)

func _done(result: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray, item: Dictionary, request: HTTPRequest) -> void:
	if request != connection:
		return
	connection.queue_free()
	connection = null
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		host.toast("市场请求失败，响应码 %d，网络状态 %d。" % [code, result])
	elif item.is_empty():
		catalog(bytes)
	else:
		host.toast(install(item, bytes))

func catalog(bytes: PackedByteArray) -> void:
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary or not json.data.get("mods") is Array:
		host.toast("市场返回的目录格式无效。")
		return
	host.clear(rows)
	for item in json.data.mods:
		if not item is Dictionary or not host.archive.valid_id(item.get("id")):
			continue
		if not item.get("version") is String or item.version.is_empty() or item.version.length() > 64:
			continue
		if not item.get("sha256") is String or item.sha256.length() != 64 or not item.sha256.is_valid_hex_number(false):
			continue
		var row := HBoxContainer.new()
		rows.add_child(row)
		var title: Label = host.label(row, "%s  ·  %s  ·  %s" % [item.get("name", item.id), item.version, item.get("author", item.id)])
		title.tooltip_text += "\n" + str(item.get("description", ""))
		host.button(row, "安装", download.bind(item))
		if rows.get_child_count() >= 500:
			break
	host.toast("可安装 %d 项。" % rows.get_child_count())

func install(item: Dictionary, bytes: PackedByteArray) -> String:
	var store = host.archive
	if not host.ready_to_load or not store.valid_id(item.id) or not host._directories_ok():
		return "模组目录不可写。"
	if bytes.size() > store.LIMIT or store.sha(bytes) != item.sha256.to_lower():
		return "下载内容与目录摘要不符。"
	var target: String = host.mods.path_join(item.id + ".mfmod")
	if not store.regular(target):
		return "目标不可用。"
	for row in host.records:
		if row.key == item.id.to_lower() and row.path != target:
			return "已有其他文件使用同一编号。"
	if FileAccess.file_exists(target):
		var old: Dictionary = store.inspect(target)
		if not old.has("meta") or old.meta.id != item.id:
			return "目标文件与编号不匹配，已保留原文件。"
	var temp: String = host.cache.path_join("market-" + store.sha(bytes) + ".tmp")
	if not store.store(temp, bytes):
		return "无法写入缓存。"
	var checked: Dictionary = store.inspect(temp)
	DirAccess.remove_absolute(temp)
	if not checked.has("meta") or checked.meta.id != item.id or checked.meta.get("version") != item.version:
		return "下载包的编号或版本不符。"
	if not store.store(target, bytes):
		return "安装失败，请检查写入权限。"
	return "已安装 %s，重新扫描或重启后生效。" % item.id
