extends Control

const Pleasure := preload("res://player/pleasure.gd")
const Vital := preload("res://factory/vital_meter.gd")
var state: Pleasure
var font_size: int

func _init(source: Pleasure, points := 14) -> void:
	font_size = points
	state = source
	state.changed.connect(queue_redraw)
	custom_minimum_size = Vector2(188, 28) * points / 14.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	accessibility_name = "快感"

func _draw() -> void:
	var ink := Color("#f1edf4")
	draw_rect(Rect2(Vector2.ZERO,size), Color("#172237f5"))
	var baseline := (size.y + font_size*0.62) * 0.5
	var font := get_theme_default_font()
	var width := font_size * 1.5
	Vital.symbol(self,2,Vector2(9+width*.5,size.y*.5),width,Color("#ffacc1"))
	var bar := Rect2(18+width, size.y*0.5-4, size.x-34-width-2.6*font_size, 8)
	draw_rect(bar,Color("#424055"))
	var ratio := state.value / state.maximum
	draw_rect(Rect2(bar.position,Vector2(bar.size.x*ratio,8)),Color("#ff9ba9") if ratio>0.5 else Color("#d69cbf"))
	draw_line(Vector2(bar.get_center().x,bar.position.y-2),Vector2(bar.get_center().x,bar.end.y+2),ink,1)
	draw_string(font,Vector2(bar.end.x+4,baseline),"%d%%" % floori(100*ratio),HORIZONTAL_ALIGNMENT_CENTER,size.x-bar.end.x-8,font_size,ink)
