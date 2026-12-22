extends "res://items/item.gd"

const THROW_REACH := [120.0, 90.0, 60.0, 30.0]
const RADIUS := 48.0
const SECONDS := 10.0

func _init() -> void:
	supply_id = &"capsule"

func description() -> String:
	return "震荡弹　点「投掷」，在场地上拖动瞄准，松手投出" if OS.has_feature("mobile") else "震荡弹　选中手部栏后右键投掷"
