extends RefCounted

const Ink := Color("#071322")
const Steel := Color("#587592")
const Trim := Color("#9cbed0")
const Blue := Color("#213957")
const Cyan := Color("#53f5fc")
const Gold := Color("#ffb94c")
const Red := Color("#ff6458")

static func _hub(a: Node2D, at: Vector2, r: float, light: Color) -> void:
	a.draw_circle(at+Vector2(0,1),r+1,Ink)
	a.draw_circle(at,r,Trim)
	a.draw_circle(at,r-.65,Blue)
	a.draw_circle(at,r*.64,Ink)
	a.draw_arc(at,r*.48,.25,5.65,12,light,.9,true)
	a.draw_circle(at,r*.19,Trim)

static func _link(a: Node2D, start: Vector2, end: Vector2) -> void:
	var axis:=start.direction_to(end)
	var normal:=axis.orthogonal()
	var cap:=start.lerp(end,.58)
	a.draw_line(start+Vector2(0,1.6),end+Vector2(0,1.6),Color("#03081385"),7)
	a.draw_line(start,end,Ink,6)
	a.draw_line(start,end,Steel,4.5)
	a.draw_line(start+normal,end+normal,Trim,1.3)
	a.draw_line(start,cap,Ink,7.1)
	a.draw_line(start,cap,Steel,5.8)
	a.draw_line(start,cap,Blue,4.4)
	a.draw_line(start+normal,cap+normal,Cyan,.55)
	for i in 3:
		var p:=cap-axis*(i*1.6+1.3)
		a.draw_line(p-normal*1.6,p+normal*.1-axis*.8,Gold,.82)

static func _grip(a: Node2D, tip: Vector2, axis: Vector2, shut: bool) -> void:
	var normal:=axis.orthogonal()
	var wrist:=tip-axis*9
	for side in [-1,1]:
		var offset:Vector2=normal*side
		var points:=PackedVector2Array([wrist,wrist+offset*6+axis*2,tip+offset*(8 if shut else 11)+axis*2,tip+offset*(5 if shut else 10)+axis*6])
		a.draw_polyline(points,Ink,4.2,true)
		a.draw_polyline(points,Trim,2.6,true)
		a.draw_polyline(points,Steel,1.4,true)
		a.draw_line(points[2],points[3],Gold,1.45,true)
		a.draw_circle(points[1],1.4,Ink)
		a.draw_circle(points[1],.72,Red)
	_hub(a,wrist,3.6,Red if shut else Gold)

# Local +X points out of the cabinet. Shutters part sideways before the carriage emerges.
static func _socket(a: Node2D, recess: Vector2, slide: float, broken: bool) -> void:
	a.draw_set_transform(recess,(-recess).angle())
	var open := 1.0 if broken else smoothstep(0.0,.25,slide)
	var gap := 6.0*open
	a.draw_rect(Rect2(-5,-gap,11,gap*2),Ink)
	for side in [-1,1]:
		var y: float = side*gap
		a.draw_rect(Rect2(-5,y-1,11,2),Blue)
		a.draw_line(Vector2(-5,y),Vector2(6,y),Steel,1.0)
		if not broken and open>.4:
			a.draw_line(Vector2(-4,y),Vector2(-2,y),Trim,1.0)
			a.draw_line(Vector2(3,y),Vector2(5,y),Gold,1.0)
	if open>.4:
		a.draw_line(Vector2(-5,-gap),Vector2(-5,gap),Steel,1)
		for i in [-1,0,1]:
			a.draw_line(Vector2(-3,i*2),Vector2(-2,i*2),Blue,1)
	var run := recess.length()*slide
	if run>0:
		for side in [-1,1]:
			var y: float = side*3
			a.draw_line(Vector2(0,y),Vector2(run,y),Ink,3)
			a.draw_line(Vector2(0,y),Vector2(run,y),Steel,1.65)
			a.draw_line(Vector2(0,y-.5),Vector2(run,y-.5),Trim,.65)
		a.draw_line(Vector2.ZERO,Vector2(run,0),Blue,4)
		a.draw_line(Vector2.ZERO,Vector2(run,0),Red,.7)
	a.draw_set_transform(Vector2.ZERO)

static func paint(a) -> void:
	var broken:bool=a.phase==a.Phase.BROKEN
	var slide:float=a.deployment()
	var at:Vector2=a.pivot_offset()
	if a.scanned and not broken:
		a.draw_arc(Vector2.ZERO,a.reach,0,TAU,80,Color(Gold,.32),.48,true)
		for i in 4:
			var angle := i*PI*.5
			a.draw_arc(a.socket,9,angle-.46,angle+.46,8,Gold,.85,true)
		a.draw_circle(a.socket,1.6,Gold)
	if a.phase in [a.Phase.IDLE,a.Phase.COOL]:return
	_socket(a,a.socket,slide,broken)
	if a.phase==a.Phase.AIM:
		var t:float=1-a.left/a.AIM[a.tier]
		var tint:=Color(Red,.48+.32*sin(a.clock*16))
		a.draw_line(at,a.aim,Color(Red,.19),4)
		a.draw_dashed_line(at,a.aim,tint,.85,3)
		a.draw_arc(a.aim,12,0,TAU,40,Color(Red,.3),1,true)
		a.draw_arc(a.aim,12,-PI/2,TAU*t-PI/2,40,Red,1.25,true)
		for i in 4:
			var dir:=Vector2.UP.rotated(i*PI/2)
			a.draw_line(a.aim+dir*9,a.aim+dir*15,Red,1,true)
	var tip:Vector2=a.tip
	if broken:
		var t:float=1-a.left/.8
		a.draw_line(at+Vector2(-4,-5),at+Vector2(1,1),Steel,1.5)
		a.draw_line(at+Vector2(1,0),at+Vector2(-2,5),Steel,1)
		if t<1.0:
			for i in 17:
				var dir:=Vector2.RIGHT.rotated(i*2.4)
				var p:=at*t+dir*t*(13+i%5*5)+Vector2.DOWN*t*t*17
				a.draw_line(p,p+dir*4*(1-t),Color(Gold if i%2 else Cyan,1-t),1.25)
			for side in [-1,1]:
				var pos:=tip+Vector2(side*15*t,-sin(t*PI)*10+6*t)
				a.draw_line(pos,pos+Vector2(0,8).rotated(side*t*4),Color(Trim,1-t),3)
		return
	var length:=tip.length()
	if length>2:
		var axis:=tip.normalized()
		var wrist:=tip-axis*minf(length*.4,9)
		var elbow:=wrist*.5+axis.orthogonal()*minf(11,length*.25)
		_link(a,at,elbow)
		_link(a,elbow,wrist)
		_hub(a,elbow,3.85,Red)
		_grip(a,tip,axis,a.phase==a.Phase.HOLD)
	if slide>.01:
		_hub(a,at,5.5*smoothstep(0.0,.3,slide),Red)
	if a.flash>0:a.draw_circle(at,9,Color(1,1,1,a.flash*3))
	if slide>.8 and a.phase!=a.Phase.HOLD:
		var bar := Vector2(-11,minf(0,a.socket.y)-13)
		a.draw_rect(Rect2(bar,Vector2(22,2.6)),Ink)
		a.draw_rect(Rect2(bar+Vector2(1,.5),Vector2(20*a.hp/a.HP[a.tier],1.6)),Red)
