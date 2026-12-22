extends RefCounted

const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Tones := [Color("#ffb39e"), Color("#83dce9"), Color("#c5aaff")]
const Rule := Color("#394566")
const Gold := Style.Gold
const SPELL_STEP := 61
const SPELL_HEIGHT := SPELL_STEP - 3

static func wash(c: CanvasItem, r: Rect2, left: Color, right: Color) -> void:
	Night.wash(c,r,left,right)

static func diamond(c: CanvasItem, p: Vector2, radius: float, ink: Color, filled := true) -> void:
	var points := PackedVector2Array([p+Vector2.UP*radius,p+Vector2.RIGHT*radius,p+Vector2.DOWN*radius,p+Vector2.LEFT*radius])
	if filled:
		c.draw_colored_polygon(points,ink)
	else:
		points.append(points[0])
		c.draw_polyline(points,ink,1.2,true)

static func _seal(c: CanvasItem, p: Vector2, ink: Color) -> void:
	c.draw_circle(p,32,Color("#131b34"),true,-1,true)
	c.draw_arc(p,32,0,TAU,64,Color(ink,0.55),1.0,true)
	c.draw_arc(p,27,0,TAU,64,Color(ink,0.38),1.0,true)
	for j in 32:
		var dir := Vector2.from_angle(TAU*j/32.0)
		if j%8 == 0:
			Style.spark(c,p+dir*32,6,ink)
		else:
			c.draw_line(p+dir*29,p+dir*31,Color(ink,0.7),1,true)

static func frame(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#86819a"),false,2)
	for x in [0,1]:
		for y in [0,1]:
			c.draw_set_transform(Vector2(c.size.x*x,c.size.y*y),0,Vector2(1-2*x,1-2*y))
			c.draw_polyline(PackedVector2Array([Vector2(1,50),Vector2(1,1),Vector2(70,1)]),Gold,2,true)
			c.draw_polyline(PackedVector2Array([Vector2(7,43),Vector2(7,22),Vector2(22,7),Vector2(56,7)]),Color(Gold,0.65),1.2,true)
			Style.spark(c,Vector2(9,9),6,Gold)
	c.draw_set_transform(Vector2.ZERO)

static func sheet(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#131a30"))
	wash(c,Rect2(772,0,524,740),Color("#222947"),Color("#171f3a"))
	wash(c,Rect2(0,0,772,106),Color("#31304b"),Color("#181f39"))
	wash(c,Rect2(772,0,524,106),Color("#343561"),Color("#202849"))
	c.draw_rect(Rect2(0,740,1296,80),Color("#0f162b"))
	# A fixed star chart keeps the header still while the allocation changes.
	var star := Vector2(376,47)
	for radius in [72,78,113,140]:
		c.draw_arc(star,radius,PI-0.27,PI+0.27,24,Color("#b59cee29"),1,true)
		c.draw_arc(star,radius,-0.27,0.27,24,Color("#b59cee29"),1,true)
	var stars := PackedVector2Array([Vector2(316,62),Vector2(339,38),Vector2(358,58),Vector2(393,27),Vector2(449,59),Vector2(468,51)])
	c.draw_polyline(stars,Color("#adacf868"),1.0,true)
	for i in stars.size():
		Style.spark(c,stars[i],7 if i in [1,3] else 4,Color("#f3daa9ce"))
	for i in 33:
		c.draw_circle(Vector2(318 + (i*79)%146,16+(i*i*23)%73),1.1,Color("#bbbff774"),true,-1,true)
	_seal(c,Vector2(62,53),Gold)
	Style.draw_key(c,Vector2(53,62),10,-PI/4,Gold)
	_seal(c,Vector2(826,53),Style.Highlight)
	diamond(c,Vector2(826,53),21,Style.Highlight,false)
	Style.spark(c,Vector2(826,53),16,Style.Highlight)
	Style.spark(c,Vector2(826,53),7,Style.Paper)
	for y in [106,550,740]:
		c.draw_line(Vector2(11,y),Vector2(1285 if y!=550 else 756,y),Rule)
	c.draw_line(Vector2(772,9),Vector2(772,740),Color("#75799c"),1)
	for y in [106,550,740]:
		diamond(c,Vector2(772,y),6,Gold,false)
		diamond(c,Vector2(772,y),2,Gold)
	frame(c)
	for i in 3:
		_stat(c,i)
	for i in preload("res://player/talent_build.gd").OPTIONS.size() - 1:
		var y := 110 + i * SPELL_STEP + SPELL_HEIGHT
		c.draw_line(Vector2(806,y), Vector2(1260,y),Color("#8a95cd31"))
	c.draw_line(Vector2(806,600), Vector2(1260,600),Rule)
	diamond(c,Vector2(803,600),4,Style.Highlight)
	wash(c,Rect2(15,558,732,174),Color("#ee80bd0c"),Color("#ee80bd03"))

static func _stat(c: CanvasItem, i: int) -> void:
	var ink: Color = Tones[i]
	var y := 114 + i*148
	wash(c,Rect2(18,y,732,138),Color(ink,0.075),Color(ink,0.01))
	c.draw_rect(Rect2(18,y,3,57),ink)
	if i < 2: c.draw_line(Vector2(36,y+140),Vector2(736,y+140),Rule)
	var origin := Vector2(58,y+29)
	diamond(c,origin,22,Color(ink,0.12))
	diamond(c,origin,22,Color(ink,0.58),false)
	c.draw_set_transform(origin,-PI/4.0 if i<2 else 0.0)
	match i:
		0:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-5,-3),Vector2(9,-3),Vector2(14,0),Vector2(9,3),Vector2(-5,3)]),ink)
			c.draw_line(Vector2(-5,-8),Vector2(-5,8),ink,2.5,true)
			c.draw_line(Vector2(-12,0),Vector2(-5,0),ink,3,true)
		1:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-10,-2),Vector2(-3,-7),Vector2(12,-4),Vector2(9,1),Vector2(3,2),Vector2(6,4),Vector2(-9,5)]),ink)
			c.draw_line(Vector2(-14,2),Vector2(-6,0),ink,2,true)
			c.draw_line(Vector2(-9,1),Vector2(6,-2),Style.Ink,1.6,true)
		2:
			Style.spark(c,Vector2(-2,1),14,ink)
			Style.spark(c,Vector2(7,-6),5,ink)
	c.draw_set_transform(Vector2.ZERO)

static func track(c: CanvasItem, i: int, value: int) -> void:
	var ink: Color = Tones[i]
	var y := 178+i*148
	for j in 10:
		var x := 36+j*70+(5 if j>=5 else 0)
		var lit := j<value
		var points := PackedVector2Array([Vector2(x+5,y),Vector2(x+65,y),Vector2(x+60,y+10),Vector2(x,y+10)])
		c.draw_colored_polygon(points,ink if lit else Color("#37415f"))
		if lit: c.draw_line(Vector2(x+6,y+2),Vector2(x+61,y+2),Color.WHITE.darkened(0.05),1,true)
		if j in [4,9]:
			var p := Vector2(x+58,y+5)
			diamond(c,p,13,Style.Ink)
			diamond(c,p,11,Gold if lit else Color("#8489ad"),false)
			Style.spark(c,p,7,Gold if lit else Color("#8489ad"))

static func spell_row(button: Button, cost: int) -> void:
	var on := button.button_pressed
	var tint := Gold if on else Style.Highlight
	var mid := button.size.y * 0.5
	if on:
		wash(button,Rect2(0,2,484,button.size.y-4),Color("#f0bd6b40"),Color("#f5d6a308"))
		button.draw_rect(Rect2(0,8,3,button.size.y-16),Gold)
	diamond(button,Vector2(35,mid),mid-2,Color(tint,0.10))
	diamond(button,Vector2(35,mid),mid-2,Color(tint,0.38),false)
	for i in cost:
		var p := Vector2(395-i*22,mid)
		diamond(button,p,9,tint)
		diamond(button,p,5,Color("#4c4e72"))
		Style.spark(button,p,4,tint)
	var center := Vector2(455,mid)
	if not button.toggle_mode:
		var muted := Color("#99a5c7")
		button.draw_arc(center - Vector2(0,3),6,PI,TAU,20,muted,2,true)
		button.draw_rect(Rect2(446,mid-3,18,14),muted)
		button.draw_circle(center+Vector2(0,3),2,Style.Ink,true,-1,true)
		button.draw_line(center+Vector2(0,3),center+Vector2(0,7),Style.Ink,2)
	else:
		diamond(button,center,16,Gold if on else Style.Quiet,on)
		if on:
			button.draw_polyline(PackedVector2Array([center+Vector2(-7,0),center+Vector2(-2,5),center+Vector2(7,-6)]),Style.Ink,3,true)
