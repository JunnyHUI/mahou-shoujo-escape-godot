extends RefCounted

const KEY := "k9_mode"
const RULE := [7, "K9 收押", "%s", [
	["Ⅰ · 原版开局，警戒 50～99 时 K9 入池", "0"],
	["Ⅱ · K9 开局，普通马具口球，警戒 50～99 时入池", "0"],
	["Ⅲ · K9 开局，马具口球一半为特殊款，铁男收押可配 Plus", "0"],
]]
const CONFLICTS := {"sleeve": "双臂封锁", "suit": "全身封闭"}

static func reason(key: String, selection: Dictionary) -> String:
	if key == KEY:
		for other in CONFLICTS:
			if selection.has(other):
				return "与「%s」互斥，请先取消该条例" % CONFLICTS[other]
	elif CONFLICTS.has(key) and selection.has(KEY):
		return "与「K9 收押」互斥，请先关闭 K9"
	return ""

static func compatible(selection: Dictionary) -> bool:
	return not selection.has(KEY) or reason(KEY, selection).is_empty()
