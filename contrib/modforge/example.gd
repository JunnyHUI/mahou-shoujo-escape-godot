extends Node

var changes := 0

func _ready() -> void:
	var api := get_parent()
	api.session_changed.connect(_session_changed)
	print("Mod API v", api.limits().api)

func _session_changed(actor: Node) -> void:
	changes += 1
	if actor:
		print("Stats: ", get_parent().stats())
	else:
		print("No active player")
