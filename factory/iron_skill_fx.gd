extends RefCounted

# Temporary world-space effects are only emitted by resolved attacks.
const Amber := Color("#ffb444")
const Hot := Color("#fff5bf")
const Violet := Color("#bd94ff")
const Danger := Color("#ff7653")
const Duration := .3
var remaining := 0.0
var action := -1
var origin := Vector2.ZERO
var direction := Vector2.ZERO
var point := Vector2.ZERO
var contact := false
var block_time := 0.0
var block_axis := Vector2.ZERO

func resolve(u, at: Vector2, hit: bool) -> void:
	remaining = Duration
	action = u.act
	origin = u.global_position
	direction = u.aim
	point = at
	contact = hit

func advance(delta: float) -> void:
	block_time = maxf(0,block_time-delta)
	remaining = maxf(0,remaining-delta)

func shield_hit(axis: Vector2) -> void:
	block_axis = axis
	block_time = .24

func draw_shield(u) -> void:
	var cyan := Color("#62edff")
	var face: float = u.shield_axis().angle()
	var half: float = u.SHIELD_HALF
	var life: float = u.shield_left / u.SHIELD_DURATION
	var radius: float = u.SHIELD_RADIUS
	var flare := block_time/.24
	var power := .75+.25*sin(u.shield_left*18) if life<.2 else 1.0
	var start := face-half
	var end := face+half
	u.draw_arc(Vector2.ZERO,radius,start,end,36,Color(cyan,.15*power),7,true)
	u.draw_arc(Vector2.ZERO,radius,start,end,36,Color("#0c243b"),2.5,true)
	for i in 7:
		var a := start+2*half*i/7.0
		var b := start+2*half*(i+1)/7.0
		var lo := Vector2.from_angle(a+.009)
		var hi := Vector2.from_angle(b-.009)
		var pulse := clampf(1-absf(angle_difference(block_axis.angle(),(a+b)/2))*2,0,1)*flare
		var pane := PackedVector2Array([lo*(radius-6),lo*radius,hi*radius,hi*(radius-6)])
		u.draw_colored_polygon(pane,Color(cyan,(.23+.55*pulse)*power))
		u.draw_polyline(pane,Color(cyan,.6*power),.55,true)
		u.draw_line(lo*radius,hi*radius,Color.WHITE if pulse>.25 else cyan,1.3,true)
	for a in [start,end]:
		var axis := Vector2.from_angle(a)
		u.draw_line(axis*(radius-6),axis*(radius+1),Color("#11283e"),3)
		u.draw_line(axis*(radius-6),axis*(radius+1),cyan,1.3)
	u.draw_arc(Vector2.ZERO,radius+2,face-half*life,face+half*life,30,Color.WHITE,.7,true)
	if block_time>0:
		var at := block_axis*radius
		u.draw_arc(at,1+(1-flare)*7,0,TAU,18,Color(cyan,flare),1.5,true)
		_sparks(u,at,1-flare,cyan,9,13)

func _sparks(u, at: Vector2, phase: float, tone: Color, count: int, radius: float) -> void:
	var fade := 1-phase
	for i in count:
		var ray := Vector2.from_angle(i*2.4+.3)
		var tip := at+ray*radius*(.54+.46*sin(i*7.3)**2)*(1-fade*fade)
		var tail := tip-ray*radius*.34*fade
		u.draw_line(tail,tip,Color(tone,fade*.6),1.9)
		u.draw_line(tail,tip,Color(Hot,fade),.7)

# Narrow bright cutting edge over a tapered, translucent wake.
func _wake(u, at: Vector2, radius: float, angle: float, span: float, opacity: float) -> void:
	if opacity<.01 or absf(span)<.01: return
	var band := PackedVector2Array()
	var colors := PackedColorArray()
	for i in 34:
		var outer := i<17
		var fraction := (i if outer else 33-i)/16.0
		var ray := Vector2.from_angle(angle+span*(1-fraction))
		band.append(at+ray*(radius if outer else radius-.2-6*fraction))
		colors.append(Color(Amber if outer else Danger,opacity*fraction*(.96 if outer else .06)))
	u.draw_polygon(band,colors)
	var end := angle+span*.85
	u.draw_arc(at,radius,minf(angle,end),maxf(angle,end),21,Color(Hot,opacity),1.3)
	u.draw_arc(at,radius-3.2,minf(angle,end),maxf(angle,end),21,Color(Amber,opacity*.8),.6)

static func sweep_angle(t: float) -> float:
	return 1.65+.12*smoothstep(.3,.6,t)-1.65*smoothstep(.61,1,t)

func _sweep(u, wind: float) -> void:
	var radius: float = u.SWEEP_RADIUS
	var facing: float = u.aim.angle()
	var start: float = facing-u.SWEEP_HALF
	var fan := PackedVector2Array([Vector2.ZERO])
	for i in 41: fan.append(Vector2.from_angle(start+u.SWEEP_HALF*2*i/40)*radius)
	u.draw_colored_polygon(fan,Color(Amber,.09+.09*wind))
	u.draw_arc(Vector2.ZERO,radius,start,start+u.SWEEP_HALF*2,48,Color(Amber,.9),.9)
	for side in [-1,1]:
		var edge := Vector2.from_angle(facing+side*u.SWEEP_HALF)
		u.draw_line(edge*15,edge*radius,Color(Amber,.6),.7)
		var tip: float = facing+side*sweep_angle(wind)
		_wake(u,Vector2.ZERO,radius,tip,side*(sweep_angle(wind-.17)-sweep_angle(wind)),smoothstep(.6,.76,wind))
		for i in 8:
			var ray := Vector2.from_angle(facing+side*(u.SWEEP_HALF-i*u.SWEEP_HALF/8))
			var lit := wind*8>=i
			u.draw_line(ray*(radius-3),ray*(radius-1),Hot if lit else Color(Amber,.45),1)
		if wind>.58:
			var head := Vector2.from_angle(tip)*radius
			u.draw_circle(head,4,Color(Amber,.2))
			u.draw_circle(head,1.6,Hot)

func _pulse(u, wind: float) -> void:
	var radius: float = u.PULSE_RADIUS
	u.draw_circle(Vector2.ZERO,radius,Color(Violet,.07))
	u.draw_arc(Vector2.ZERO,radius,0,TAU,80,Violet,1.1)
	for i in 12:
		var a := i*TAU/12
		var ray := Vector2.from_angle(a)
		var lead := (1-wind)*.45
		u.draw_arc(Vector2.ZERO,radius-3,a+lead,a+lead+.38*wind+.01,9,Color("#e5dbff"),1.25)
		var f := fposmod(wind*1.85+i*.382,1)
		var p := ray.rotated(-.45*f)*(radius-10-(radius-23)*f)
		u.draw_line(p,p+ray.rotated(-.1)*6,Color(Violet,sin(f*PI)),.9)
		u.draw_circle(p,1.15,Color("#f9efff",sin(f*PI)))
	u.draw_arc(Vector2.ZERO,18+(radius-18)*(1-wind)**2,0,TAU,72,Color(Violet,.48),1.25)

func _lane(u, wind: float) -> void:
	var claw: bool = u.act in [u.Act.CLAW,u.Act.JAB,u.Act.LEAD]
	var end: Vector2 = u.aim if claw else u.aim*(u.charge_duration()*u.CHARGE_SPEED)
	var dir := end.normalized()
	var edge := dir.orthogonal()
	var radius: float = u.claw_width() if claw else 9.0
	u.draw_line(Vector2.ZERO,end,Color(Danger,.12+.09*wind),radius*2)
	u.draw_arc(end,radius,dir.angle()-PI/2,dir.angle()+PI/2,18,Danger,1)
	for side in [-1,1]:
		var rim: Vector2 = edge*radius*side
		u.draw_line(rim,end+rim,Color(Danger,.92),.85)
		u.draw_line(end*wind+rim,end*maxf(0,wind-.23)+rim,Hot,1.25)
		if claw:
			var pin: Vector2 = end+rim*(1-.45*wind)
			u.draw_polyline(PackedVector2Array([pin-dir*4,pin-rim*.28,pin+dir*4]),Hot,1.1)
	if claw:
		u.draw_arc(end,3+6*(1-wind),0,TAU,18,Color(Danger,.83),.8)
	else:
		for i in range(0,int(end.length()),16):
			var tip := dir*(i+fmod(wind*48,16))
			if tip.length()>end.length(): break
			u.draw_polyline(PackedVector2Array([tip-dir*5-edge*5,tip,tip-dir*5+edge*5]),Color(Hot,.82),1.45)

func warning(u, wind: float) -> void:
	match u.act:
		u.Act.PULSE: _pulse(u,wind)
		u.Act.SWEEP: _sweep(u,wind)
		u.Act.HAMMER:
			for r in [u.HAMMER_RADIUS,u.CORE_RADIUS]:
				u.draw_circle(Vector2.ZERO,r,Color(Danger,.09+.1*wind))
				u.draw_arc(Vector2.ZERO,r,0,TAU,64,Danger,1.2)
			u.draw_arc(Vector2.ZERO,u.HAMMER_RADIUS*(1-wind),0,TAU,64,Hot,1.6)
		u.Act.CLAW, u.Act.JAB, u.Act.LEAD, u.Act.WINDUP: _lane(u,wind)
		u.Act.BREACH:
			var hit: Vector2 = u.panel.global_position-u.global_position
			u.draw_arc(hit,13,0,TAU,32,Color("#111725"),2.8)
			u.draw_arc(hit,13,-PI*.5,TAU*(1-u.left/4)-PI*.5,32,Amber,1.7)
		u.Act.CHARGE:
			for i in 9:
				var f := fposmod(u.left*6+i*.38,1)
				var tail: Vector2 = u.aim.orthogonal()*(i-4)*3.5-u.aim*(9+f*25)
				u.draw_line(tail,tail-u.aim*15,Color(Amber,1-f),1.2)
				u.draw_line(tail,tail-u.aim*5,Color(Hot,1-f),.65)

func impact(u) -> void:
	if remaining<=0: return
	var fade := remaining/Duration
	var t := 1-fade
	var at: Vector2 = origin-u.global_position
	var hit: Vector2 = point-u.global_position
	if action==u.Act.PULSE:
		var r: float = u.PULSE_RADIUS*(1-.84*fade**4)
		u.draw_arc(at,r,0,TAU,80,Color(Violet,fade*.33),8)
		u.draw_arc(at,r,0,TAU,80,Color("#efe5ff",fade),1.45)
		for i in 8:
			var a := i*PI/4+t*.3
			u.draw_arc(at,r*.85,a,a+.53,12,Color(Violet,fade),1.5)
	elif action==u.Act.HAMMER:
		u.draw_arc(at,u.HAMMER_RADIUS*(1-fade**4),0,TAU,64,Color(Amber,fade),4*fade)
		_sparks(u,at,t,Amber,18,u.HAMMER_RADIUS)
	elif action==u.Act.SWEEP:
		for side in [-1,1]:
			_wake(u,at,u.SWEEP_RADIUS,direction.angle()+side*(.12-.32*t),side*.94*fade,fade)
	if not contact: return
	var tone := Violet if action==u.Act.PULSE else Amber
	_sparks(u,hit,t,tone,12,23)
	u.draw_arc(hit,5+12*t,0,TAU,28,Color(tone,fade*fade),1.6)
	if t<.35:
		var flash := 1-t/.35
		u.draw_circle(hit,6*flash,Color(Hot,.45*flash))
		for i in 4:
			u.draw_line(hit,hit+Vector2.from_angle(i*PI/2+.24)*flash*14,Color(Hot,flash),1.7)
