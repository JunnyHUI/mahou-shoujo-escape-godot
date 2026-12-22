extends RefCounted

const Foundry := preload("res://factory/art/star_foundry.svg")
const Style := preload("res://factory/interface_finish.gd")
const Gold := Color("#ffd789")
const Ivory := Color("#fff6da")
const Ink := Color("#090823")
const Palette := [Color("#62ffef"),Color("#73caff"),Color("#cd85ff"),Color("#ffaed6"),Gold]
const Pitch := 392.0

# The strip curves away from the optical gate. Use the same projection for
# the image, both edges of the negative and the sprocket holes.
var zoom := 1.
var turn := 0.
var drift := 0.

static func skyline(c, t: float, gold: bool) -> void:
	var flight := smoothstep(.46,2.06,t)
	var center: Vector2 = c.size*.5
	var scale_by := maxf(c.size.x/2400.,.92)+.33*(1.-flight)
	c.draw_set_transform(center+Vector2(sin(t*.5)*53.,c.size.y*.5+227.*(1.-flight)),0,Vector2.ONE*scale_by)
	c.draw_texture_rect(Foundry,Rect2(-1280,-560,2560,600),false)
	for p in [Vector2(-715,-332),Vector2(-245,-221),Vector2(632,-317),Vector2(708,-409)]:
		c.glow(p,Vector2(64,51),Color("#ff876d",.27+.25*sin(p.x+t*4.)))
		c.draw_circle(p,2,Color("#ffdfa7"),true,-1,true)
	c.draw_set_transform(center-c.Center,0)
	c.glow(Vector2(932,783),Vector2(627,157),Color("#ffd877" if gold else "#eb8ec8",.4))

func point(u: float, v: float) -> Vector2:
	var depth := 1./sqrt(1.+u*u*.68)
	var x := Pitch*asinh(.825*u)/.825
	var y := -76.*sin(x*.004+drift)+turn*x+67.*sin(.002*x)
	var shift := -turn+.304*cos(x*.004+drift)-.134*cos(.002*x)
	var h := 156.*depth*v
	return Vector2(720,443)+Vector2(x+h*shift,y+h)*zoom

func _seal(c, at: Vector2, scale_by: float, angle: float, color: Color) -> void:
	c.glow(at,Vector2.ONE*125*scale_by,Color(color,.43))
	for i in 2:
		var r := scale_by*(73.-12.*i)
		c.draw_circle(at,r,Color(color,.75),false,1.6,true)
		for j in 6:
			var a := j*TAU/6.+angle*(1.-2.*i)
			var axis := Vector2.from_angle(a)
			c.draw_line(at+axis*r,at+axis.rotated(TAU/3.)*r,Color(color,.68),1.5,true)
			Style.spark(c,at+axis*r,7.*scale_by,Ivory)
	Style.spark(c,at,64.*scale_by,color)
	Style.spark(c,at,36.*scale_by,Ivory)

func _frame(c, i: int, u: float, age: float) -> void:
	var scale_by := zoom/sqrt(1.+u*u*.68)
	var at := point(u,0.)
	var visible: bool = i>=0 and i<c.awards.size() and age>=-.015
	var tone: Color = c.Tints[c.awards[i].stars-3] if visible else Color("#aaa4ff")
	var alpha := 1.-smoothstep(.52,3.,abs(u))*.62
	var quad := PackedVector2Array([point(u-.463,-.763),point(u+.463,-.763),point(u+.463,.763),point(u-.463,.763)])
	c.draw_colored_polygon(quad,Color(tone,.145*alpha))
	c.draw_polyline(PackedVector2Array([quad[0],quad[1],quad[2],quad[3],quad[0]]),Color(tone,alpha),2.0,true)
	if not visible:
		_seal(c,at,scale_by,c.elapsed*1.81+i,tone)
		return
	var prize: Dictionary = c.awards[i]
	var light := exp(-maxf(age,0.)*12.)
	var size := scale_by*(1.+.093*light)
	c.glow(at,Vector2(241,176)*size,Color(tone,(.44+.48*light)*alpha))
	var angle := (point(u+.06,0.)-at).angle()
	if prize.stars==5:
		_seal(c,at,size*1.3,-c.elapsed*2.,Gold)
		c.glow(at,Vector2(258,36)*size,Color(Gold,.66))
	else:
		var icon: Texture2D = prize.icon
		var sz := icon.get_size()
		sz *= minf(234./sz.x,151./sz.y)
		c.draw_set_transform(c.size*.5-c.Center+at,angle,Vector2.ONE*size)
		c.draw_texture_rect(icon,Rect2(-sz*.5-Vector2(0,13),sz),false,Color(Color.WHITE,alpha))
		c.draw_set_transform(c.size*.5-c.Center,0)
	for k in prize.stars:
		var pos := point(u+(k-(prize.stars-1)*.5)*.072,.58)
		Style.spark(c,pos,12.*size,tone)
		Style.spark(c,pos,7.*size,Ivory)
	if light>.035:
		for j in 15:
			var p := at+Vector2.from_angle(j*TAU/15.)*(64.+119.*(1.-light))*size
			Style.spark(c,p,light*17.,Ivory)

func _strip(c, index: float, t: float) -> void:
	var span := clampi(ceili(c.size.x/(420.*zoom)),5,13)
	var first := floori(index)-span
	for i in range(first,first+2*span+1):
		var u := i-index
		if absf(point(u,0).x-720.)>c.size.x*.5+300.:continue
		for j in 8:
			var a := u-.5+j*.125
			var b := a+.125
			var corners := PackedVector2Array([point(a,-1),point(b,-1),point(b,1),point(a,1)])
			c.draw_colored_polygon(corners,Color("#090720eb"))
			for side in [-1.,1.]:
				c.draw_line(point(a,side),point(b,side),Gold,2.,true)
				c.draw_line(point(a,.815*side),point(b,.815*side),Color("#ffe1a990"),1.,true)
				var film := PackedVector2Array([point(a+.033,.86*side),point(b-.033,.86*side),point(b-.033,.945*side),point(a+.033,.945*side)])
				c.draw_colored_polygon(film,Color("#f8dda2" if j%2 else "#fff9e5"))
		_frame(c,i,u,t-c.stop_at(i))

func draw(c, t: float) -> void:
	var enter := smoothstep(.5,1.42,t)
	if enter<.055: return
	var total: int = c.awards.size()
	var beat: float = (t-c.First)/c.Step
	var step := clampi(floori(beat),-1,total-1)
	var index := minf(float(total-1),beat)
	if step<0:
		index = -3.9*pow(1.-smoothstep(.51,c.First,t),.78)
	elif step<total-1:
		index = step+smoothstep(.38,1.,beat-step)
	# Wind back to the first top-rarity frame, keeping the recorded order intact.
	var rewind := smoothstep(c.impact-.48,c.impact-.07,t) if total>1 else 0.
	var focus: int = roundi(lerpf(step,c.feature,rewind)) if step>=0 else -1
	index = lerpf(index,c.feature,rewind)
	var age: float = t-c.stop_at(maxi(0,step))
	var kick := exp(-age*17.) if step>=0 else 0.
	if total>1 and t>=c.impact:
		kick = exp(-(t-c.impact)*10.)
	drift = .19*cos(1.13*t)
	zoom = (.16+.9*enter+.065*kick)*(1.08 if total==1 else 1.+.13*rewind)
	turn = -.43*(1.-enter)-.043+.027*sin(t*2.)
	var tone: Color = c.Tints[c.awards[focus].stars-3] if focus>=0 else Color("#a7e7ff")
	var at := point(0,0)
	c.glow(at,Vector2(238,570)*zoom,Color(tone,.58))
	_strip(c,index,t)
	for side in [-1,1]:
		var p := point(0,side)
		c.glow(p,Vector2(377,18)*zoom,Color(tone,.84))
		c.glow(p,Vector2(124,109)*zoom,Color(tone,.85))
		Style.spark(c,p,zoom*(33+29*kick),Ivory)
		for i in 3:
			var tip := point(0,side*(1.05+.069*i))
			var w := 29.-i*9.
			c.draw_polyline(PackedVector2Array([tip+Vector2(-w,side*13),tip,tip+Vector2(w,side*13)]),Color(Ivory,enter),3.,true)
	if step<0:return
	# Locked frames remain visible in their original order, including duplicate pulls.
	for i in total:
		var p := Vector2(720.+(i-(total-1)*.5)*44,157)
		var col: Color = c.Tints[c.awards[i].stars-3] if i<=step else Color("#8681af")
		if i<total-1:c.draw_line(p,p+Vector2(44,0),Color(col,.62),1.3,true)
		c.draw_colored_polygon(PackedVector2Array([p+Vector2.UP*10,p+Vector2.RIGHT*8,p+Vector2.DOWN*10,p+Vector2.LEFT*8]),col)
		if i<=step:
			c.glow(p,Vector2.ONE*30,Color(col,.68))
			Style.spark(c,p,14 if i==focus else 6,Ivory)
	if (total>1 and t<c.impact) or c.awards[focus].stars==5: return
	var caption: String = c.awards[focus].label
	var pos := Vector2(720,744+kick*8)
	c.glow(pos,Vector2(475,129),Color("#090821"))
	c.draw_string_outline(Style.Display,pos+Vector2(-350,16),caption,HORIZONTAL_ALIGNMENT_CENTER,700,46,8,Ink)
	c.draw_string(Style.Display,pos+Vector2(-350,16),caption,HORIZONTAL_ALIGNMENT_CENTER,700,46,Ivory)
