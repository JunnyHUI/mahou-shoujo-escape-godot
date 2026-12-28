# SPDX-License-Identifier: GPL-3.0-only
extends SceneTree

class Bridge extends Node:
	signal session_changed(actor)
	var active_ids := []
	var stopped_ids := []
	func player():
		return null
	func body():
		return null

const PLUGIN = """extends Node
var api
func mod_init(context):
	api = context
	api.host.get_parent().active_ids.append(api.mod_id)
	api.save_json("example", {"name":api.mod_id})
	api.add_tab(api.mod_id, func(view): view.add_child(Label.new()))
	return api.load_json("example").name == api.mod_id and api.player() == null
func mod_shutdown():
	api.host.get_parent().stopped_ids.append(api.mod_id)
"""
var failures := 0

func check(result: bool, title: String) -> void:
	if not result:
		failures += 1
	print("PASS " if result else "FAIL ", title)

func package(path: String, id: String, version := 1) -> void:
	var writer := ZIPPacker.new()
	writer.open(path)
	writer.start_file("mod.json")
	writer.write_file(JSON.stringify({"id":id,"api":version,"version":"1"}).to_utf8_buffer())
	writer.close_file()
	writer.start_file("main.gd")
	writer.write_file(PLUGIN.to_utf8_buffer())
	writer.close_file()
	writer.close()

func _initialize() -> void:
	run.call_deferred()

func sample_pck(base: String, mods: String) -> void:
	var resource := base.path_join("sample.txt")
	var sample := FileAccess.open(resource, FileAccess.WRITE)
	sample.store_string("moonlight")
	sample.close()
	var pack := PCKPacker.new()
	var path := base.path_join("test.pck")
	pack.pck_start(path)
	pack.add_file("res://moonlight_test.txt", resource)
	pack.flush()
	var writer := ZIPPacker.new()
	writer.open(mods.path_join("assets.mfmod"))
	writer.start_file("mod.json")
	writer.write_file(JSON.stringify({"id":"assets","api":1,"pck":"test.pck"}).to_utf8_buffer())
	writer.close_file()
	writer.start_file("main.gd")
	writer.write_file(PLUGIN.to_utf8_buffer())
	writer.close_file()
	writer.start_file("test.pck")
	writer.write_file(FileAccess.get_file_as_bytes(path))
	writer.close_file()
	writer.close()

func key(host, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	host._input(event)

func run() -> void:
	var base := ProjectSettings.globalize_path("res://framework").trim_suffix("/")
	var path := base.path_join("entry.gd")
	if OS.get_cmdline_user_args() != PackedStringArray(["--modforge=" + path]) or not FileAccess.file_exists("res://fixture.flag"):
		quit(2)
		return
	var mods := base.path_join("mods")
	if DirAccess.make_dir_absolute(mods) != OK:
		quit(2)
		return
	package(mods.path_join("a.mfmod"), "alpha")
	package(mods.path_join("b.zip"), "beta")
	package(mods.path_join("duplicate.zip"), "ALPHA")
	package(mods.path_join("too_new.mfmod"), "newer", 2)
	var source := GDScript.new()
	source.source_code = FileAccess.get_file_as_string(path)
	if source.reload() != OK or source.get_instance_base_type() != &"Node":
		quit(3)
		return
	var bridge := Bridge.new()
	root.add_child(bridge)
	var host = source.new()
	bridge.add_child(host)
	await process_frame
	check(host.ready_to_load and bridge.active_ids == ["alpha", "beta"] and host.errors.size() == 2, "加载与兼容检查")
	check(host.tabs.get_tab_count() == 4, "外部页面")
	key(host, KEY_F10)
	check(host.P.visible, "F10 打开")
	key(host, KEY_F3)
	check(host.tabs.current_tab == 1, "F3 翻页")
	key(host, KEY_ESCAPE)
	check(not host.P.visible, "关闭")
	host._move(host.records[1], -1)
	check(host.order == ["beta", "alpha"] and bridge.active_ids == ["alpha", "beta"], "调整顺序，等待扫描生效")
	bridge.active_ids.clear()
	host.scan()
	check(bridge.active_ids == ["beta", "alpha"], "按保存顺序加载")
	var old = host.records[0].api
	host._toggle(host.records[0])
	check(not old.active and bridge.stopped_ids.back() == "beta" and host.tabs.get_tab_count() == 3, "禁用并卸载页面")
	bridge.active_ids.clear()
	host.scan()
	check(bridge.active_ids == ["alpha"] and host.records[0].state == "已禁用", "记住禁用状态")
	host._toggle(host.records[0])
	check(bridge.active_ids == ["alpha","beta"], "重新启用")
	host._reload(host.records[0])
	check(bridge.active_ids == ["alpha","beta","beta"] and not host.records[0].api.load_pck("absent.pck",true), "重载与资源权限")
	var staging := base.path_join("source.zip")
	package(staging, "gamma")
	var bytes := FileAccess.get_file_as_bytes(staging)
	var meta := {"id":"gamma","version":"1","sha256":"0".repeat(64)}
	host.market.install(meta, bytes)
	check(not FileAccess.file_exists(mods.path_join("gamma.mfmod")), "拒绝摘要不一致的下载")
	meta.sha256 = host.archive.sha(bytes)
	host.market.catalog(JSON.stringify({"mods":[meta]}).to_utf8_buffer())
	check(host.market.rows.get_child_count() == 1, "解析市场目录")
	host.market.install(meta, bytes)
	check(FileAccess.file_exists(mods.path_join("gamma.mfmod")) and host.records.size() == 2, "市场离线安装后等待扫描")
	host.scan()
	check(host.records.size() == 3 and host.records[2].state == "已启用", "扫描已安装模组")
	host.removing = host.records[2]
	host._remove()
	check(not FileAccess.file_exists(mods.path_join("gamma.mfmod")) and host.records.size() == 2, "卸载单个包")
	sample_pck(base, mods)
	host.scan()
	var mounted = host.records[2].api
	check(mounted != null and mounted.mounted_pcks() == ["test.pck"] and FileAccess.get_file_as_string("res://moonlight_test.txt") == "moonlight", "挂载自制资源并读取")
	check(mounted != null and not mounted.load_pck("test.pck", true), "拒绝未声明的覆盖请求")
	host.scan()
	check(mounted != null and mounted == host.records[2].api and mounted.active, "再次扫描保留已挂载的实例")
	var bundle := ZIPPacker.new()
	bundle.open(mods.path_join("set.zip"))
	bundle.start_file("nested/source.mfmod")
	bundle.write_file(bytes)
	bundle.close_file()
	bundle.close()
	host.scan()
	check(host.records.size() == 4 and host.records.back().key == "gamma" and not host.records.back().bundle.is_empty(), "一层合集")
	check(not host.archive.safe_name("..") and not host.archive.valid_id("con") and not host.archive.valid_id("../x"), "拒绝非法路径和保留名")
	bridge.active_ids.clear()
	host.archive.store(host.config, "bad".to_utf8_buffer())
	host.scan()
	check(bridge.active_ids.is_empty() and not host.ready_to_load, "损坏的配置暂停加载")
	print("TESTS FINISHED ", failures)
	quit(1 if failures else 0)
