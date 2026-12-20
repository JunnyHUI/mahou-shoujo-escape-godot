extends Node

# 逃出地上工厂 · ★本地化 Localization（ModForge 外部插件 · v1.0.0）
# 运行时覆盖界面文字：中文（= 取消覆盖，还原原文）/ English / 日本語
#
# 规则（都是硬约束）：
#   ① 只做「整串精确匹配」替换，命中词表才动；
#   ② 只碰含中日文字符的串（纯数字 / 英文 / 路径一律跳过）；
#   ③ 不改节点名字、不碰 LineEdit / TextEdit 输入框、不抢任何功能键；
#   ④ 换语言时先按记住的原中文还原，再套新语言（避免二次翻译）；
#   ⑤ 词表来自本包内的 zh-en.tsv / zh-ja.tsv（用 api.cache_dir() 读）。
#
# 面板一页：三颗语言按钮 + 状态行 + 重新扫描 / 导出未翻译清单 + 日文字形自检行（字号 20）。

const LANG_ZH := "zh"
const LANG_EN := "en"
const LANG_JA := "ja"

const SCAN_INTERVAL := 0.25   # 每 0.25 秒扫一次界面
const MAX_DEPTH := 12         # 递归深度上限

const SKIP_META := "l10n_skip"        # 打上这个 meta 的子树完全不碰（本插件自己的页）
const ZH_META := "l10n_zh"            # 记住的原中文
const OUT_META := "l10n_out"          # 上一次写进去的译文
const ITEMS_META := "l10n_items_zh"   # OptionButton / PopupMenu 每一项的原中文
const OUTS_META := "l10n_items_out"   # 每一项上一次写进去的译文

const SAMPLE_LINE := "あいうえお アイウエオ 漢字 日本語 拘束 警戒度 Alert Level"
const MISSING_PATH := "user://l10n_missing.tsv"

var api
var lang := LANG_ZH
var words := {}        # 原中文 -> {"en": 英文, "ja": 日文}
var missing := {}      # 原中文 -> {"n": 出现次数, "type": 示例节点类型}
var elapsed := 0.0
var round_replaced := 0
var total_replaced := 0
var logged_missing := -1

# 面板控件：每次建页都会重建，引用前都会判 is_instance_valid
var status_label: Label = null
var missing_label: Label = null
var lang_btns := {}

func mod_init(a) -> void:
	api = a
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_words()
	set_process(true)
	api.add_tab("★本地化 Localization", func(p): _tab(p))
	api.log("词表 %d 条 · 语言 中文（不覆盖）· 每 %.2f 秒扫一次" % [words.size(), SCAN_INTERVAL])

# ---------------- 词表 ----------------

func _load_words() -> void:
	var base: String = str(api.cache_dir())
	var en_map: Dictionary = _read_map(base + "zh-en.tsv")
	var ja_map: Dictionary = _read_map(base + "zh-ja.tsv")
	words = {}
	for k in en_map.keys():
		var v: String = str(en_map[k])
		if v != "":
			words[k] = {"en": v, "ja": ""}
	for k in ja_map.keys():
		var v: String = str(ja_map[k])
		if v == "":
			continue
		if words.has(k):
			words[k]["ja"] = v
		else:
			words[k] = {"en": "", "ja": v}
	var both := 0
	for k in words.keys():
		var rec = words[k]
		if str(rec["en"]) != "" and str(rec["ja"]) != "":
			both += 1
	api.log("词表载入 zh-en=%d zh-ja=%d 合并=%d 双语齐备=%d" % [en_map.size(), ja_map.size(), words.size(), both])

func _read_map(path: String) -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		api.log("词表打不开：" + path)
		return out
	var text := f.get_as_text()
	f.close()
	text = text.trim_prefix("\uFEFF")
	for raw in text.split("\n"):
		var line: String = str(raw).trim_suffix("\r")
		if line == "":
			continue
		var parts: PackedStringArray = line.split("\t")
		if parts.size() < 2:
			continue
		var zh: String = parts[0]
		var tgt: String = parts[1]
		if zh == "" or zh == "zh" or tgt == "":
			continue
		out[zh] = tgt
	return out

func _target(orig: String) -> String:
	if not words.has(orig):
		return ""
	var hit = words[orig]
	if hit is Dictionary:
		return str(hit.get(lang, ""))
	return ""

# 词表里有没有这一条（与当前语言无关）—— 未翻译统计用，中文模式下也要能报
func _known(orig: String) -> bool:
	if not words.has(orig):
		return false
	var hit = words[orig]
	if hit is Dictionary:
		return str(hit["en"]) != "" or str(hit["ja"]) != ""
	return false

# ---------------- 周期扫描 ----------------

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed < SCAN_INTERVAL:
		return
	elapsed = 0.0
	_scan_now()

func _scan_now() -> void:
	if not is_inside_tree():
		return
	var root := get_tree().root
	if root == null:
		return
	var state := {"replaced": 0}
	missing.clear()
	_walk(root, 0, state)
	round_replaced = int(state["replaced"])
	total_replaced += round_replaced
	if round_replaced > 0 or missing.size() != logged_missing:
		logged_missing = missing.size()
		api.log("scan lang=%s 本轮替换=%d 累计=%d 未翻译=%d" % [lang, round_replaced, total_replaced, missing.size()])
	_refresh_status()

# 递归遍历：跳过输入框整棵子树；打了 SKIP_META 的子树（本插件自己的页）完全不碰
func _walk(node: Node, depth: int, state: Dictionary) -> void:
	if depth > MAX_DEPTH or not is_instance_valid(node):
		return
	if node.has_meta(SKIP_META):
		return
	if not (node is LineEdit or node is TextEdit):
		_handle(node, state)
	for child in node.get_children():
		_walk(child, depth + 1, state)

func _handle(node: Node, state: Dictionary) -> void:
	if node is Label:
		_apply_text(node, "Label", state)
	elif node is OptionButton:
		_apply_text(node, "OptionButton", state)
		_apply_items(node, "OptionButton", state)
		# 下拉的 PopupMenu 与 OptionButton 共用同一批项，标记跳过避免重复处理
		var pm = node.call("get_popup")
		if pm is Node:
			pm.set_meta(SKIP_META, true)
	elif node is Button:
		_apply_text(node, "Button", state)
	elif node is LinkButton:
		_apply_text(node, "LinkButton", state)
	elif node is RichTextLabel:
		_apply_text(node, "RichTextLabel", state)
	elif node is PopupMenu:
		_apply_items(node, "PopupMenu", state)

func _apply_text(node: Node, kind: String, state: Dictionary) -> void:
	var raw = node.get("text")
	if raw == null:
		return
	var cur := str(raw)
	var orig := ""
	if node.has_meta(ZH_META):
		orig = str(node.get_meta(ZH_META))
	var prev := ""
	if node.has_meta(OUT_META):
		prev = str(node.get_meta(OUT_META))
	var r: Array = _resolve(cur, orig, prev)
	var new_orig := str(r[1])
	if new_orig == "":
		return
	node.set_meta(ZH_META, new_orig)
	node.set_meta(OUT_META, str(r[2]))
	if bool(r[3]):
		node.set("text", str(r[0]))
		state["replaced"] = int(state["replaced"]) + 1
	if bool(r[4]):
		_count_missing(new_orig, kind, node)

func _apply_items(node: Node, kind: String, state: Dictionary) -> void:
	var count := int(node.call("get_item_count"))
	if count <= 0:
		return
	var origs: Array = []
	var outs: Array = []
	if node.has_meta(ITEMS_META):
		var mo = node.get_meta(ITEMS_META)
		if mo is Array:
			origs = mo
	if node.has_meta(OUTS_META):
		var mu = node.get_meta(OUTS_META)
		if mu is Array:
			outs = mu
	while origs.size() < count:
		origs.append("")
	while outs.size() < count:
		outs.append("")
	for i in count:
		var cur := str(node.call("get_item_text", i))
		var r: Array = _resolve(cur, str(origs[i]), str(outs[i]))
		origs[i] = str(r[1])
		outs[i] = str(r[2])
		if bool(r[3]):
			node.call("set_item_text", i, str(r[0]))
			state["replaced"] = int(state["replaced"]) + 1
		if bool(r[4]):
			_count_missing(str(r[1]), kind, node)
	node.set_meta(ITEMS_META, origs)
	node.set_meta(OUTS_META, outs)

# 核心判定：返回 [要写入的文本, 原中文, 本次译文, 是否变化, 是否未翻译]
func _resolve(cur: String, orig: String, prev: String) -> Array:
	if cur == "":
		return [cur, orig, prev, false, false]
	# 当前文本既不是记住的原文、也不是我们上次写进去的 → 视为游戏新给的原文
	if orig == "" or (cur != orig and (prev == "" or cur != prev)):
		if not _has_cjk(cur):
			return [cur, orig, prev, false, false]
		orig = cur
		prev = ""
	if lang == LANG_ZH:
		var have := _known(orig)
		if cur != orig:
			return [orig, orig, "", true, not have]
		return [cur, orig, prev, false, not have]
	var want := _target(orig)
	if want == "":
		if cur != orig:
			return [orig, orig, "", true, true]
		return [cur, orig, prev, false, true]
	if want == cur:
		return [cur, orig, want, false, false]
	return [want, orig, want, true, false]

func _count_missing(zh: String, kind: String, node: Node) -> void:
	if zh == "" or not _has_cjk(zh):
		return
	if node is Control and not node.is_visible_in_tree():
		return
	if missing.has(zh):
		var rec = missing[zh]
		rec["n"] = int(rec["n"]) + 1
	else:
		missing[zh] = {"n": 1, "type": kind}

func _has_cjk(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if (c >= 0x3400 and c <= 0x4DBF) or (c >= 0x4E00 and c <= 0x9FFF) or (c >= 0xF900 and c <= 0xFAFF):
			return true
		if (c >= 0x3000 and c <= 0x30FF) or (c >= 0xFF00 and c <= 0xFFEF):
			return true
	return false

# ---------------- 面板页 ----------------

# 长行统一加自动换行 + 横向撑满：否则单行 Label 会把面板内容撑宽、出现横向滚动条
func _wrap(label: Label) -> Label:
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _tab(page) -> void:
	page.set_meta(SKIP_META, true)

	var title := Label.new()
	title.text = "★本地化 Localization · 运行时覆盖界面文字（英文 / 日文）"
	title.add_theme_font_size_override("font_size", 20)
	page.add_child(_wrap(title))

	var hint := Label.new()
	hint.text = "点语言按钮立即切换：中文 = 取消覆盖并还原原文。整串精确匹配，不改节点名、不碰输入框、不抢任何功能键。"
	hint.add_theme_font_size_override("font_size", 14)
	page.add_child(_wrap(hint))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)

	lang_btns = {}
	var b_zh := Button.new()
	b_zh.text = "中文"
	b_zh.tooltip_text = "取消覆盖：把界面还原成游戏原文"
	b_zh.custom_minimum_size = Vector2(120, 36)
	b_zh.pressed.connect(func(): _set_lang(LANG_ZH))
	row.add_child(b_zh)
	lang_btns[LANG_ZH] = b_zh

	var b_en := Button.new()
	b_en.text = "English"
	b_en.tooltip_text = "覆盖成英文（词表 zh-en.tsv）"
	b_en.custom_minimum_size = Vector2(120, 36)
	b_en.pressed.connect(func(): _set_lang(LANG_EN))
	row.add_child(b_en)
	lang_btns[LANG_EN] = b_en

	var b_ja := Button.new()
	b_ja.text = "日本語"
	b_ja.tooltip_text = "覆盖成日文（词表 zh-ja.tsv）"
	b_ja.custom_minimum_size = Vector2(120, 36)
	b_ja.pressed.connect(func(): _set_lang(LANG_JA))
	row.add_child(b_ja)
	lang_btns[LANG_JA] = b_ja

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 16)
	page.add_child(_wrap(status_label))

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	page.add_child(row2)

	var b_scan := Button.new()
	b_scan.text = "重新扫描界面"
	b_scan.tooltip_text = "立刻再扫一遍整个界面树"
	b_scan.custom_minimum_size = Vector2(150, 34)
	b_scan.pressed.connect(func(): _manual_scan())
	row2.add_child(b_scan)

	var b_exp := Button.new()
	b_exp.text = "导出未翻译清单"
	b_exp.tooltip_text = "把含中文但词表里没有的可见文字写到 " + MISSING_PATH
	b_exp.custom_minimum_size = Vector2(170, 34)
	b_exp.pressed.connect(func(): _export_missing())
	row2.add_child(b_exp)

	missing_label = Label.new()
	missing_label.add_theme_font_size_override("font_size", 14)
	page.add_child(_wrap(missing_label))

	var sep := Label.new()
	sep.text = "日文字形自检（字号 20，下面这一行每个字都该是字形，不是方块）："
	sep.add_theme_font_size_override("font_size", 14)
	page.add_child(_wrap(sep))

	var font_label := Label.new()
	font_label.text = SAMPLE_LINE
	font_label.add_theme_font_size_override("font_size", 20)
	page.add_child(font_label)

	var foot := Label.new()
	foot.text = "未翻译清单只写在本机 " + MISSING_PATH + "，不进发布包。"
	foot.add_theme_font_size_override("font_size", 13)
	page.add_child(_wrap(foot))

	_refresh_status()

func _lang_name() -> String:
	if lang == LANG_EN:
		return "English"
	if lang == LANG_JA:
		return "日本語"
	return "中文（取消覆盖）"

func _set_lang(code: String) -> void:
	lang = code
	elapsed = 0.0
	logged_missing = -1
	_scan_now()
	_refresh_status()
	api.log("切换语言 → %s" % _lang_name())
	api.notify("本地化：" + _lang_name())

func _manual_scan() -> void:
	logged_missing = -1
	_scan_now()
	_refresh_status()
	api.log("手动重扫 lang=%s 命中=%d 未翻译=%d" % [lang, round_replaced, missing.size()])
	api.notify("已重扫 · 语言 %s · 命中 %d 处 · 未翻译 %d 条" % [_lang_name(), round_replaced, missing.size()])

func _refresh_status() -> void:
	for code in lang_btns.keys():
		var b = lang_btns[code]
		if is_instance_valid(b):
			b.disabled = (str(code) == lang)
	if is_instance_valid(status_label):
		status_label.text = "语言 %s · 词表 %d 条 · 本轮替换 %d 处 · 累计 %d 处 · 未翻译 %d 条" % [_lang_name(), words.size(), round_replaced, total_replaced, missing.size()]
	if is_instance_valid(missing_label):
		missing_label.text = "未翻译（含中文但词表没有的可见文字，已去重）：%d 条 · 点「导出未翻译清单」写到 %s" % [missing.size(), MISSING_PATH]

func _export_missing() -> void:
	var keys := []
	for k in missing.keys():
		keys.append(str(k))
	keys.sort()
	var f := FileAccess.open(MISSING_PATH, FileAccess.WRITE)
	if f == null:
		api.log("清单写入失败 " + MISSING_PATH)
		api.notify("清单写入失败 " + MISSING_PATH)
		return
	f.store_line("zh\t出现次数\t示例节点类型")
	for k in keys:
		var rec = missing[k]
		f.store_line("%s\t%d\t%s" % [str(k), int(rec["n"]), str(rec["type"])])
	f.close()
	var abs_path: String = ProjectSettings.globalize_path(MISSING_PATH)
	api.log("导出未翻译清单 %d 条 → %s" % [keys.size(), abs_path])
	api.notify("未翻译 %d 条 → %s" % [keys.size(), abs_path])
