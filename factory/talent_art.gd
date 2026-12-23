extends RefCounted

const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Tones := [Color("#ffb39e"), Color("#83dce9"), Color("#c5aaff")]
const Rule := Color("#464658")
const Gold := Style.Gold
const Jade := Color("#98d3c0")
const Lilac := Color("#c7b5ea")

# Only the marker travels. Tabs keep their hit boxes even when a switch is interrupted.
class TabLine extends ColorRect:
	var motion: Tween
	var target: Button
	func follow(tab: Button, tone: Color) -> void:
		if target == tab: return
		target = tab
		var dest := tab.position + Vector2(16,tab.size.y-2)
		var extent := Vector2(tab.size.x-32,2)
		if not get_parent():
			mouse_filter = Control.MOUSE_FILTER_IGNORE
			tab.get_parent().add_child(self)
			position = dest
			size = extent
			color = tone
			return
		if motion and motion.is_valid(): motion.kill()
		motion = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		motion.tween_property(self,"position",dest,.25)
		motion.tween_property(self,"size",extent,.25)
		motion.tween_property(self,"color",tone,.15)

# These labels and icons live in fixed slots. Always settle on the original baseline.
static func replace_value(node: Control, direction := 1) -> void:
	if node.has_meta(&"settle"):
		var last: Tween = node.get_meta(&"settle")
		if last.is_valid(): last.kill()
	else:
		node.set_meta(&"baseline",node.position.y)
	var baseline: float = node.get_meta(&"baseline")
	node.position.y = baseline + signi(direction)*4
	node.self_modulate.a = .68
	var motion := node.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	node.set_meta(&"settle",motion)
	motion.tween_property(node,"position:y",baseline,.15)
	motion.tween_property(node,"self_modulate:a",1.0,.15)

const SpellSize := Vector2(154,114)

static func spell_position(index: int) -> Vector2:
	return Vector2(790 + (index%3)*166,104 + (index/3)*124)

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
	c.draw_circle(p,32,Color(ink,.035),true,-1,true)
	c.draw_arc(p,32,0,TAU,64,Color(ink,0.55),1.0,true)
	c.draw_arc(p,27,0,TAU,64,Color(ink,0.38),1.0,true)
	for j in 32:
		var dir := Vector2.from_angle(TAU*j/32.0)
		if j%8 == 0:
			Style.spark(c,p+dir*32,6,ink)
		else:
			c.draw_line(p+dir*29,p+dir*31,Color(ink,0.7),1,true)

static func frame(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#85818488"),false,1)
	for x in [0,1]:
		for y in [0,1]:
			c.draw_set_transform(Vector2(c.size.x*x,c.size.y*y),0,Vector2(1-2*x,1-2*y))
			c.draw_polyline(PackedVector2Array([Vector2(0,32),Vector2(0,9),Vector2(9,0),Vector2(42,0)]),Color(Gold,.75),1,true)
	c.draw_set_transform(Vector2.ZERO)

static func header(c: Control, accent: Color) -> void:
	var center := Vector2(55,52)
	_seal(c,center,accent)
	if accent == Jade:
		for j in 4:
			var axis := Vector2.from_angle(j*PI/2-.23)
			c.draw_colored_polygon(PackedVector2Array([center+axis*23,center+axis.orthogonal()*6,center-axis.orthogonal()*6]),Color(accent,.9 if j%2 else .48))
		diamond(c,center,4,Gold)
	else:
		for j in 3:
			var point := center + Vector2.from_angle(TAU*j/3-PI/2)*9
			c.draw_arc(point,13,0,TAU,40,accent,1.2,true)
		Style.spark(c,center,7,Gold)
	c.draw_line(Vector2(462,22),Vector2(462,82),Color(accent,.2))

static func sheet(c: Control) -> void:
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#1c1925"))
	wash(c,Rect2(772,0,524,740),Color("#292434"),Color("#211e2b"))
	wash(c,Rect2(0,0,772,106),Color("#342b42"),Color("#231f2c"))
	wash(c,Rect2(772,0,524,106),Color("#2f293d"),Color("#282333"))
	c.draw_rect(Rect2(0,740,1296,80),Color("#18151e"))
	header(c,Lilac)
	# A small constellation ties the spell column to its slot meter.
	var stars := PackedVector2Array([Vector2(800,60),Vector2(819,34),Vector2(841,55),Vector2(858,26)])
	c.draw_polyline(stars,Color(Lilac,.55),1,true)
	for j in stars.size():
		Style.spark(c,stars[j],9 if j==1 else 5,Lilac)
	for y in [106,550,740]:
		c.draw_line(Vector2(11,y),Vector2(1285 if y!=550 else 756,y),Rule)
	c.draw_line(Vector2(772,9),Vector2(772,740),Color("#75799c"),1)
	for y in [106,550,740]:
		diamond(c,Vector2(772,y),6,Gold,false)
		diamond(c,Vector2(772,y),2,Gold)
	frame(c)
	for i in 3:
		_stat(c,i)
	for i in range(1,3):
		var x := 784 + i*166
		c.draw_line(Vector2(x,138),Vector2(x,570),Color(Lilac,.1))
	for i in range(1,4):
		var y := 99 + i*124
		c.draw_line(Vector2(806,y),Vector2(1260,y),Color(Lilac,.1))
	c.draw_line(Vector2(806,600), Vector2(1260,600),Rule)
	diamond(c,Vector2(803,600),4,Style.Highlight)
	wash(c,Rect2(15,558,732,174),Color("#ee80bd0c"),Color("#ee80bd03"))

static func _stat(c: CanvasItem, i: int) -> void:
	var ink: Color = Tones[i]
	var y := 114 + i*148
	wash(c,Rect2(18,y,732,138),Color(ink,0.048),Color(ink,0))
	c.draw_line(Vector2(36,y+139),Vector2(736,y+139),Color(ink,.14))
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

static func step_x(j: int) -> int:
	return 36+j*70+(5 if j>=5 else 0)

static func track(c: CanvasItem, i: int, value: int, target: int) -> void:
	var ink: Color = Tones[i]
	var y := 178+i*148
	for j in 10:
		var x := step_x(j)
		var lit := j<value
		var points := PackedVector2Array([Vector2(x,y+3),Vector2(x+65,y+3),Vector2(x+65,y+8),Vector2(x,y+8)])
		var fill := ink if lit else Color("#35405c")
		if j >= value and j < target: fill = ink.darkened(.38)
		if j < value and j >= target: fill = ink.darkened(.65)
		c.draw_colored_polygon(points,fill)
		if value != target and j+1 == target:
			c.draw_line(Vector2(x+3,y-2),Vector2(x+62,y-2),ink,1.5)
		if lit and j+1 == value: diamond(c,Vector2(x+63,y+5),5,ink)
		if j in [4,9]:
			var p := Vector2(x+58,y+5)
			diamond(c,p,13,Style.Ink)
			diamond(c,p,11,Gold if lit else Color("#8489ad"),false)
			Style.spark(c,p,7,Gold if lit else Color("#8489ad"))

static func spell_row(button: Button, cost: int) -> void:
	var on := button.button_pressed
	var tint := Lilac if on else (Style.Highlight if button.toggle_mode else Color("#747e9d"))
	var x := button.size.x*.5
	if on:
		wash(button,Rect2(Vector2.ZERO,button.size),Color(Lilac,.14),Color(Lilac,.045))
		button.draw_rect(Rect2(24,button.size.y-2,button.size.x-48,2),Lilac)
		var point := Vector2(button.size.x-19,19)
		button.draw_polyline(PackedVector2Array([point+Vector2(-6,0),point+Vector2(-2,4),point+Vector2(7,-5)]),Lilac,2.4,true)
	for i in cost:
		diamond(button,Vector2(x+(i-(cost-1)*.5)*18,100),5,tint,on)
