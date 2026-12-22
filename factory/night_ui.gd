extends RefCounted

const Style := preload("res://factory/interface_finish.gd")
const Gold := Color("#ffdfa2")
const Violet := Color("#c3bbff")
const Rim := Color("#525579")
const Ink := Color("#12162d")

# One draw list per surface. Only resize and explicit state changes invalidate it.
static func wash(c: CanvasItem, area: Rect2, first: Color, last: Color, vertical := false) -> void:
	var a := area.position
	var b := area.end
	c.draw_polygon(PackedVector2Array([a, Vector2(b.x,a.y), b, Vector2(a.x,b.y)]),
		PackedColorArray([first, first if vertical else last, last, last if vertical else first]))

static func line(c: CanvasItem, start: Vector2, end: Vector2, tone := Gold) -> void:
	wash(c, Rect2(start, Vector2(end.x - start.x, 1)), tone, Color(tone, 0))
	Style.spark(c, start, 4, tone)

static func orbit(c: CanvasItem, center: Vector2, radius: float, tone: Color) -> void:
	c.draw_arc(center, radius, 0, TAU, 100, Color(tone,.19), 1.0, true)
	c.draw_arc(center, radius + 6, .18, 2.84, 56, Color(tone,.28), 1.0, true)
	c.draw_arc(center, radius + 6, PI+.18, TAU-.30, 56, Color(tone,.28), 1.0, true)
	for i in 32:
		var d := Vector2.from_angle(i*TAU/32)
		if i % 8 == 0: Style.spark(c, center+d*radius, 5, tone)
		else: c.draw_line(center+d*(radius-3),center+d*(radius+2),Color(tone,.4),1,true)

static func frame(panel: PanelContainer) -> void:
	var skin := Style.window() as StyleBoxFlat
	skin.bg_color = Ink
	skin.border_color = Rim
	skin.set_corner_radius_all(9)
	skin.set_content_margin_all(26)
	skin.shadow_size = 18
	skin.shadow_color = Color("#03041680")
	panel.add_theme_stylebox_override("panel", skin)
	panel.draw.connect(func():
		var width := panel.size.x
		wash(panel, Rect2(2,8,width-4,90),Color("#786fea22"),Color("#786fea00"),true)
		line(panel,Vector2(27,1),Vector2(width*.68,1))
		line(panel,Vector2(width-27,panel.size.y-1),Vector2(width*.45,panel.size.y-1),Violet)
		for i in 3:
			var at := Vector2(width-29-11*i, 12)
			Style.spark(panel,at,4-i,Color(Violet,.75-.18*i))
	)
	panel.visibility_changed.connect(func():
		if panel.is_visible_in_tree(): Style.reveal(panel)
	)

static func action(button: Button, primary := false, inset := 12) -> void:
	var fills := ["#f7d79a","#ffebba","#e1b273","#30304c"] if primary else ["#232945","#393e65","#413d68","#181e34"]
	var edges := ["#ffedbe","#fff4da","#fec986","#45476b"] if primary else ["#484f76","#b3aff6","#f1cc9a","#303758"]
	var states := ["normal","hover","pressed","disabled"]
	for i in states.size():
		var skin := Style.box(Color(fills[i]),Color(edges[i]),inset,5,6)
		skin.border_width_bottom = 1 if i == 2 else 2
		button.add_theme_stylebox_override(states[i],skin)
	var focus := Style.box(Color.TRANSPARENT, Gold if primary else Violet, 0, 0, 7)
	focus.draw_center = false
	focus.set_expand_margin_all(3)
	button.add_theme_stylebox_override("focus",focus)
	for key in ["font_color","font_focus_color","font_hover_color","font_pressed_color"]:
		button.add_theme_color_override(key,Style.Ink if primary else Style.Paper)
	button.add_theme_color_override("font_disabled_color",Style.Quiet)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		button.draw.connect(func():
			if button.disabled: return
			wash(button,Rect2(6,1,button.size.x-12,button.size.y*.48), Color("#ffffff36"), Color("#ffffff00"),true)
			var end := Vector2(button.size.x-11,10)
			Style.spark(button,end,4,Color("#fff8d8"))
		)
