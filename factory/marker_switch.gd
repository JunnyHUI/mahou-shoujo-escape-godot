extends Button

const Options := preload("res://factory/display_options.gd")
const Style := preload("res://factory/interface_finish.gd")
const Marker := preload("res://player/marker.gd")
signal changed(enabled: bool)
const Labels := ["初版小人", "海绵布丁版", "原版箭头"]

var wears_hat := false

func _next() -> int:
	return (Options.marker_style + 1) % Labels.size()

func _ready() -> void:
	name = "MapMarker"
	custom_minimum_size = Vector2(136,38)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	add_theme_stylebox_override("normal",Style.box(Color("#161d34"),Color("#444966"),5,4,5))
	add_theme_stylebox_override("hover",Style.box(Style.Plate,Style.Highlight,5,4,5))
	add_theme_stylebox_override("pressed",Style.box(Style.Inset,Style.Gold,5,4,5))
	preload("res://factory/input_device.gd").bind_menu_accept(self)
	_sync()
	pressed.connect(_change)

func _sync() -> void:
	text = Labels[Options.marker_style]
	add_theme_font_size_override("font_size",16 if Options.marker_style == Options.MarkerStyle.PR4 else 18)
	tooltip_text = "切换为" + Labels[_next()]
	accessibility_name = "地图标记　" + text
	queue_redraw()

func _get_tooltip(_at: Vector2) -> String:
	return tooltip_text + "\n设置尚未保存" if Options.pixel_pending() else tooltip_text

func _change() -> void:
	Options.store_option("map", "pixel_actor", Options.MARKER_VALUES[_next()])
	_sync()
	changed.emit(Options.pixel_enabled())

func _draw() -> void:
	var center := Vector2(17,size.y * .5)
	if Options.pixel_enabled():
		var icon_sheet := Marker.base_sheet(Options.marker_style, Marker.Actor.Posture.STANDING)
		var icon_rect := Rect2(center - Vector2(16,20),Vector2(32,40))
		draw_texture_rect_region(icon_sheet,icon_rect,Rect2(Vector2.ZERO,Marker.CELL))
		if wears_hat: draw_texture_rect_region(Marker.Field.SantaHat,icon_rect,Rect2(Vector2.ZERO,Marker.CELL))
	else:
		draw_circle(center,8,Style.Paper,false,1.5,true)
		draw_circle(center,3,Style.Paper,true,-1,true)
		draw_colored_polygon(PackedVector2Array([center+Vector2(6,-8),center+Vector2(12,-12),center+Vector2(11,-5)]),Style.Gold)
	var right := Vector2(size.x-16,size.y*.5)
	for side in [-1,1]:
		var points := PackedVector2Array()
		for p in [Vector2(-6,-3),Vector2(6,-3),Vector2(2,-7)]: points.append(right+p*side)
		draw_polyline(points,Style.Highlight,1.5,true)
