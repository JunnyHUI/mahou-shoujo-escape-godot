extends StyleBox

const Face := preload("res://factory/command_face.gd")
const Style := Face.Style
var grade := 0
var active: bool
var hover: bool
var disabled: bool

func _init(selected := false, hot := false, sealed := false) -> void:
	active = selected
	hover = hot
	disabled = sealed

func _draw(canvas: RID, area: Rect2) -> void:
	var fill := Face.Blocked if disabled else Face.Surface
	if grade:
		fill = fill.lerp(Style.QualityBase[grade], 0.65)
	if active and not grade: fill = Face.Selected
	if hover: fill = fill.lightened(0.065)
	RenderingServer.canvas_item_add_rect(canvas, area, fill)
