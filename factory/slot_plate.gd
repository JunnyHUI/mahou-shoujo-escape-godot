extends StyleBoxFlat

const Face := preload("res://factory/command_face.gd")
const Style := Face.Style
var grade := -1:
	set(value):
		if value == grade: return
		grade = value
		var base := Face.Surface.lerp(Style.QualityBase[grade], .62) if grade else Face.Surface
		if disabled: base = Face.Blocked
		elif active: base = base.lerp(Style.GoldWash, .75)
		bg_color = base.lightened(.09) if hover else base
		border_color = Style.Gold if active else (Style.Highlight if hover else Style.Edge)
		if disabled: border_color = Color("#283044")
var active: bool
var hover: bool
var disabled: bool

func _init(selected := false, hot := false, sealed := false) -> void:
	active = selected
	hover = hot
	disabled = sealed
	set_border_width_all(2 if active else 1)
	set_corner_radius_all(6)
	grade = 0
