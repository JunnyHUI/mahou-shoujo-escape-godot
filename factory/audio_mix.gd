extends RefCounted

const Options := preload("res://factory/display_options.gd")
const CHANNELS := {
	&"Master": "总音量", &"Voice": "角色语音", &"Motor": "震动音效",
	&"Speaker": "自带音响", &"Effects": "其他音效", &"Interface": "界面音效"
}

static var levels := {}
static var _path := ""

# AudioServer outlives scene changes. Direct launches of the play scene also use this path.
static func route(channel: StringName) -> StringName:
	if _path != Options.settings_path:
		_path = Options.settings_path
		var config := ConfigFile.new()
		config.load(_path)
		var saved = config.get_value("audio", "levels", {})
		for key: StringName in CHANNELS:
			if AudioServer.get_bus_index(key) < 0:
				var index := AudioServer.bus_count
				AudioServer.add_bus()
				AudioServer.set_bus_name(index, key)
				AudioServer.set_bus_send(index, &"Master")
			var pair = saved.get(String(key)) if saved is Dictionary else null
			if key == &"Speaker" and pair == null and saved is Dictionary:
				pair = saved.get("Effects")
			if pair is Array and pair.size() == 2 and pair[0] is int and pair[1] is bool:
				adjust(key, pair[0], pair[1])
			else:
				adjust(key, 100, false)
	return channel

static func adjust(channel: StringName, percent: int, muted: bool) -> void:
	percent = clampi(percent, 0, 100)
	levels[String(channel)] = [percent, muted]
	var index := AudioServer.get_bus_index(channel)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxi(1, percent) / 100.0))
	AudioServer.set_bus_mute(index, muted or percent == 0)

static func save() -> bool:
	return Options.store_option("audio", "levels", levels.duplicate(true))
