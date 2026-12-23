extends Node3D

# Inspection props use +Z as the wall normal and +Y as up.
const Options := preload("res://factory/display_options.gd")
enum Kind { GRILLE, DUCT, CRACK, HOOK, CART, CONSOLE, ELECTRONIC_SAFE, ELECTRONIC_SAFE_OPEN, ALARM_GATE }
@export var kind: Kind
const DARK := "#233344"
const STEEL := "#728993"
const EDGE := "#c7d6d4"
const PAINT := "#47656b"
const BRASS := "#d99746"
var finishes := {}

func _ready() -> void:
	match kind:
		Kind.ALARM_GATE: _alarm_gate()
		Kind.GRILLE, Kind.DUCT: _vent(kind == Kind.GRILLE)
		Kind.CRACK: _crack()
		Kind.HOOK:
			if Options.foundry: _hook()
			else: _classic_hook()
		Kind.CART: _cart()
		Kind.CONSOLE: _console()
		Kind.ELECTRONIC_SAFE, Kind.ELECTRONIC_SAFE_OPEN: _electronic_safe(kind == Kind.ELECTRONIC_SAFE_OPEN)

func _part(mesh: Mesh, at: Vector3, tint: String) -> MeshInstance3D:
	if not finishes.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.metallic = 0.58 if tint in [STEEL, EDGE] else 0.06
		mat.roughness = 0.34 if mat.metallic > 0.1 else 0.81
		finishes[tint] = mat

	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = finishes[tint]
	piece.position = at
	add_child(piece)
	return piece

func _box(at: Vector3, extent: Vector3, tint: String) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = extent
	return _part(box, at, tint)

func _rod(a: Vector3, b: Vector3, radius: float, tint: String, sides := 16) -> void:
	var bar := CylinderMesh.new()
	bar.top_radius = radius
	bar.bottom_radius = radius
	bar.height = a.distance_to(b)
	bar.radial_segments = sides
	bar.rings = 0
	var part := _part(bar, (a+b)*0.5, tint)
	part.quaternion = Quaternion(Vector3.UP, a.direction_to(b))

func _screw(at: Vector3, fitted := true) -> void:
	_rod(at, at + Vector3.BACK * .014, .058, DARK)
	if fitted:
		_rod(at + Vector3.BACK * .012, at + Vector3.BACK * .036, .046, EDGE, 8)
		_box(at + Vector3.BACK * .037, Vector3(.064,.012,.004), DARK).rotation.z = .55

func _frame(width: float, height: float, lip: float, depth: float, z: float, tint: String) -> void:
	for side in [-1,1]:
		_box(Vector3(0,side*(height-lip)*.5,z),Vector3(width,lip,depth),tint)
		_box(Vector3(side*(width-lip)*.5,0,z),Vector3(lip,height-2*lip,depth),tint)

func _vent(closed: bool) -> void:
	_box(Vector3(0,0,-.59),Vector3(2.32,1.26,.04),"#0e1724")
	_frame(2.32,1.26,.12,.68,-.23,"#384c57")
	_frame(2.20,1.14,.1,.04,-.35,DARK)
	_frame(2.20,1.14,.1,.04,-.13,STEEL)
	_frame(2.54,1.48,.18,.12,.16,PAINT)
	_frame(2.53,1.47,.035,.035,.23,STEEL)
	_frame(2.19,1.13,.045,.05,.21,DARK)
	for x in [-1.15,1.15]:
		for y in [-.58,.58]:
			_screw(Vector3(x,y,.22),closed)
	for x in [-.22,0,.22]:
		_box(Vector3(x,-.636,.223),Vector3(.121,.117,.009),BRASS).rotation.z = -.42
	if closed:
		for row in 5:
			var y := .41 - row*.207
			var slat := _box(Vector3(0,y,.19),Vector3(2.11,.026,.185),STEEL)
			slat.rotation.x = .58
			_box(Vector3(0,y-.048,.266),Vector3(2.11,.024,.023),EDGE)

func _crack() -> void:
	_box(Vector3(0,0,-.155),Vector3(2.36,1.80,.11),DARK)
	# Two separate extrusions leave an actual recessed slot with a chipped edge.
	var left := PackedVector2Array([Vector2(-1.16,.88),Vector2(.18,.88),Vector2(-.04,.52),Vector2(.08,.31),Vector2(-.32,-.04),Vector2(-.03,-.33),Vector2(-.23,-.88),Vector2(-1.16,-.88)])
	var right := PackedVector2Array([Vector2(.22,.88),Vector2(.033,.53),Vector2(.202,.26),Vector2(-.047,-.041),Vector2(.075,-.34),Vector2(-.19,-.88),Vector2(1.16,-.88),Vector2(1.16,.88)])
	for outline: PackedVector2Array in [left,right]:
		var slab := SurfaceTool.new()
		slab.begin(Mesh.PRIMITIVE_TRIANGLES)
		slab.set_smooth_group(-1)
		if Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		var face := Geometry2D.triangulate_polygon(outline)
		face.reverse()
		for index in face:
			var p := outline[index]
			slab.add_vertex(Vector3(p.x,p.y,.18))
		slab.generate_normals()
		_part(slab.commit(),Vector3.ZERO,"#677c7a" if outline == left else "#617775")
		slab.begin(Mesh.PRIMITIVE_TRIANGLES)
		slab.set_smooth_group(-1)
		for i in outline.size():
			var a := outline[i-1]
			var b := outline[i]
			var start := Vector3(a.x,a.y,.18)
			var end := Vector3(b.x,b.y,.18)
			var depth := Vector3.FORWARD * .29
			for p in [start,end,end+depth,start,end+depth,start+depth]:
				slab.add_vertex(p)
		slab.generate_normals()
		_part(slab.commit(),Vector3.ZERO,"#35424c")
	# Exposed aggregate along the break.
	for p in [Vector2(-.22,.21),Vector2(.31,-.07),Vector2(-.34,-.25),Vector2(.13,-.55),Vector2(-.75,.35),Vector2(.61,.18)]:
		_box(Vector3(p.x,p.y,.181),Vector3(.044,.022,.006),"#48605e").rotation.z = p.x*2
	for x in [-1.015,1.015]:
		for y in [-.73,.73]:
			_screw(Vector3(x,y,.18))
	for points in [[Vector2(-.19,.058),Vector2(-.43,.17),Vector2(-.52,.38),Vector2(-.82,.44)], [Vector2(.02,-.25),Vector2(.38,-.18),Vector2(.54,.07),Vector2(.79,.04)]]:
		for i in 3:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i+1]
			_rod(Vector3(a.x,a.y,.181),Vector3(b.x,b.y,.181),.021-i*.006,"#37404a",6)

func _classic_hook() -> void:
	_box(Vector3(0,0,-.31),Vector3(.54,1.46,.12),DARK)
	_box(Vector3(0,0,-.225),Vector3(.48,1.40,.066),PAINT)
	for y in [-.54,.54]:
		_screw(Vector3(0,y,-.192))
	_rod(Vector3(0,.24,-.20),Vector3(0,.24,-.08),.14,STEEL)
	_rod(Vector3(0,.24,-.081),Vector3(0,.24,-.034),.112,BRASS)
	var path := PackedVector3Array([Vector3(0,.24,-.04)])
	for i in 10:
		var t := i*PI/18
		path.append(Vector3(0,.077+.163*cos(t),.163*sin(t)))
	for i in 21:
		var t := i*PI/20
		path.append(Vector3(0,-.22-.30*sin(t),.463-.30*cos(t)))
	path.append(Vector3(0,.09,.763))
	for i in path.size()-1:
		_rod(path[i],path[i+1],.058,EDGE)
		var joint := SphereMesh.new()
		joint.radius = .058
		joint.height = .116
		joint.radial_segments = 16
		joint.rings = 7
		_part(joint,path[i+1],EDGE)
	_rod(Vector3(0,.015,.763),Vector3(0,.074,.763),.061,BRASS)

func _hook() -> void:
	# Broad socket plate, with the two fasteners visible along the top edge.
	_box(Vector3(0,0,-.41),Vector3(1.14,1.04,.12),DARK)
	_box(Vector3(0,0,-.34),Vector3(1.08,.98,.085),PAINT)
	_box(Vector3(0,.19,-.284),Vector3(.94,.4,.045),DARK)
	for side in [-1,1]:
		_screw(Vector3(.381*side,.19,-.262))
		_screw(Vector3(.381*side,-.35,-.299))
		_box(Vector3(.381*side,.505,-.359),Vector3(.14,.036,.15),STEEL)
		_rod(Vector3(.381*side,.523,-.36),Vector3(.381*side,.536,-.36),.045,EDGE,6)
		_box(Vector3(.484*side,-.075,-.288),Vector3(.027,.25,.025),BRASS)
	for ring in [[-.27,-.188,.211,STEEL],[-.188,-.15,.174,DARK],[-.15,-.064,.157,BRASS],[-.064,-.04,.12,DARK]]:
		_rod(Vector3(0,.19,ring[0]),Vector3(0,.19,ring[1]),ring[2],ring[3],24)
	# Sweep one continuous steel shaft around the bend in the vertical plane.
	var path := PackedVector3Array([Vector3(0,.19,-.05)])
	for i in 9:
		var a := i*PI/16
		path.append(Vector3(0,.04+.15*cos(a),.15*sin(a)))
	for i in 21:
		var a := i*PI/20
		path.append(Vector3(0,-.198-.298*sin(a),.448-.298*cos(a)))
	path.append(Vector3(0,.032,.746))
	var shaft := SurfaceTool.new()
	shaft.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 16
	for i in path.size():
		var tangent := path[mini(i+1,path.size()-1)] - path[maxi(0,i-1)]
		var radial := tangent.normalized().cross(Vector3.RIGHT)
		for j in SIDES:
			var a := TAU*j/SIDES
			var n := Vector3.RIGHT*cos(a) + radial*sin(a)
			shaft.set_normal(n)
			shaft.add_vertex(path[i]+n*.068)
			if i>0:
				var p := (i-1)*SIDES+j
				var q := (i-1)*SIDES+(j+1)%SIDES
				for index in [p,p+SIDES,q,q,p+SIDES,q+SIDES]:
					shaft.add_index(index)
	_part(shaft.commit(),Vector3.ZERO,EDGE)
	_rod(Vector3(0,.01,.746),Vector3(0,.043,.746),.083,DARK)
	_rod(Vector3(0,.042,.746),Vector3(0,.13,.746),.095,BRASS,24)
	_rod(Vector3(0,.13,.746),Vector3(0,.15,.746),.078,"#ffe19a",24)

func _cart() -> void:
	_box(Vector3(0,-.48,0),Vector3(2.02,.14,1.74),PAINT)
	_box(Vector3(0,-.39,0),Vector3(1.96,.06,1.68),"#759992")
	for z in [-.66,.66]:
		_rod(Vector3(.95,-.48,z),Vector3(.95,.50,z),.04,STEEL)
		for x in [-.78,.78]:
			_rod(Vector3(x-.075,-.621,z),Vector3(x+.075,-.621,z),.146,DARK)
	_rod(Vector3(.95,.50,-.7),Vector3(.95,.50,.7),.05,DARK)
	for z in [-.41,.41]:
		_box(Vector3(.572,-.065,z),Vector3(.36,.59,.38),"#bed1bf")
		_box(Vector3(.572,0,z),Vector3(.365,.23,.39),"#c65d38")
		_rod(Vector3(.572,.20,z),Vector3(.572,.342,z),.10,BRASS)
	var bucket := CylinderMesh.new()
	bucket.top_radius = .592
	bucket.bottom_radius = .48
	bucket.height = .81
	bucket.cap_top = false
	bucket.radial_segments = 40
	_part(bucket,Vector3(-.323,.045,0),"#718994")
	finishes["#718994"].cull_mode = BaseMaterial3D.CULL_DISABLED
	_rod(Vector3(-.323,.21,0),Vector3(-.323,.32,0),.575,"#265677",48)
	var rim := TorusMesh.new()
	rim.inner_radius = .55
	rim.outer_radius = .64
	_part(rim,Vector3(-.323,.45,0),EDGE)
	for i in 12:
		var a := TAU*i/12
		var length := .22 if i%2 else .29
		_rod(Vector3(-.32,.49,0),Vector3(-.32+length*cos(a),.331,length*sin(a)),.042,"#b8b69f" if i%2 else "#858a84")
	_rod(Vector3(-.32,.435,0),Vector3(-.224,.546,-.066),.093,PAINT)
	_rod(Vector3(-.32,.435,0),Vector3(.535,1.42,-.59),.049,BRASS)
	_rod(Vector3(.37,1.23,-.475),Vector3(.535,1.42,-.59),.061,PAINT)

func _console() -> void:
	for side in [-1, 1]:
		var x: float = side * 1.16
		_box(Vector3(x,-.28,0),Vector3(.46,.85,1.04),PAINT)
		_box(Vector3(x,-.71,0),Vector3(.49,.08,1.06),DARK)
		for row in 3:
			_box(Vector3(x,.01-row*.12,.53),Vector3(.31,.04,.03),DARK)
	_box(Vector3(0,-.31,-.47),Vector3(2.1,.46,.1),DARK)
	_box(Vector3(0,.15,0),Vector3(2.90,.14,1.22),STEEL)
	_box(Vector3(0,.22,0),Vector3(2.84,.03,1.16),PAINT)
	for i in [-1,0,1]:
		var x: float = i*.88
		_box(Vector3(x,.35,-.42),Vector3(.15,.26,.1),DARK)
		_box(Vector3(x,.65,-.4),Vector3(.84,.56,.12),DARK)
		_box(Vector3(x,.66,-.33),Vector3(.75,.44,.025),"#275969")
		for col in 3:
			var h: float = .11 + .062 * ((i+col+1)%3)
			_box(Vector3(x-.22+col*.22,.49+h*.5,-.31),Vector3(.17,h,.02),"#64b5b3")
		_box(Vector3(x-.30,.82,-.31),Vector3(.065,.035,.02),"#ec8664")
		_box(Vector3(x+.29,.406,-.33),Vector3(.06,.024,.02),"#97ebbf")
		if not Options.foundry: continue
		_box(Vector3(x,.252,-.34),Vector3(.41,.05,.29),DARK)
		_box(Vector3(x,.925,-.36),Vector3(.72,.015,.04),"#5ecdda")
		for vent in 9:
			_box(Vector3(x-.32+vent*.08,.931,-.425),Vector3(.026,.022,.058),STEEL)
	if not Options.foundry:
		_classic_controls()
		return
	_box(Vector3(0,.244,.264),Vector3(1.82,.02,.46),"#22515e")
	_box(Vector3(-.245,.275,.27),Vector3(1.17,.04,.35),DARK)
	for row in 3:
		for col in 12:
			_box(Vector3(-.753+.092*col,.307,.164+.085*row),Vector3(.076,.028,.067),STEEL if row==1 else EDGE)
	_box(Vector3(-.26,.31,.415),Vector3(.39,.024,.053),EDGE)
	_box(Vector3(.64,.288,.28),Vector3(.193,.066,.255),STEEL)
	_box(Vector3(.64,.328,.218),Vector3(.022,.018,.083),DARK)
	_rod(Vector3(.64,.28,.16),Vector3(.64,.256,-.031),.009,DARK)
	_rod(Vector3(.64,.256,-.031),Vector3(.88,.256,-.23),.009,DARK)
	for i in 3:
		_box(Vector3(-1.136,.27,.12+i*.15),Vector3(.22,.055,.09),DARK)
		_box(Vector3(-1.136,.301,.12+i*.15),Vector3(.163,.012,.043),BRASS if i==2 else "#67ffed")
	for i in 6:
		_box(Vector3(1.139,.24,.096+.068*i),Vector3(.24,.022,.032),DARK)

func _classic_controls() -> void:
	_box(Vector3(0,.25,.27),Vector3(.98,.04,.34),DARK)
	for row in 3:
		for col in 9:
			_box(Vector3(-.41+.102*col,.282,.17+.1*row),Vector3(.086,.03,.079),EDGE)
	for side in [-1,1]:
		_box(Vector3(side,.25,.26),Vector3(.46,.04,.36),DARK)
		for i in 3:
			_rod(Vector3(side-.14+i*.14,.27,.26),Vector3(side-.14+i*.14,.34,.26),.049,BRASS if i==1 else STEEL,8)

func _electronic_safe(opened: bool) -> void:
	var shell := "#4f6878"
	var light := "#6fffc3" if opened else "#ffb84d"
	# A fixed terminal sits above a retracting steel front.
	_box(Vector3(0,0,-.74),Vector3(2.02,2.28,.12),DARK)
	_frame(2.02,2.28,.14,1.51,.075,shell)
	_frame(2.05,2.31,.09,.08,.79,STEEL)
	_frame(1.87,2.13,.055,.075,.82,DARK)
	_box(Vector3(0,.38,.68),Vector3(1.76,1.26,.32),PAINT)
	_box(Vector3(0,.38,.855),Vector3(1.69,1.19,.055),shell)
	for side in [-1,1]:
		for y in [-.12,.87]:
			_screw(Vector3(.73*side,y,.882))
		for row in 3:
			_box(Vector3(side*.65,.51-.14*row,.888),Vector3(.21,.055,.022),DARK)
		for z in [-.65,.63]:
			_box(Vector3(.83*side,-1.17,z),Vector3(.27,.105,.23),DARK)
			_box(Vector3(1.012*side,0,z),Vector3(.05,2.23,.085),STEEL)
		_box(Vector3(side*.89,1.15,0),Vector3(.09,.045,1.43),DARK)
		for vent in 4:
			_box(Vector3(side*1.011,.72-vent*.115,.08),Vector3(.023,.055,.65),DARK)
	_box(Vector3(0,1.144,0),Vector3(1.43,.022,1.23),PAINT)
	_box(Vector3(0,1.16,0),Vector3(1.35,.025,1.15),shell)
	for i in 3:
		_box(Vector3(-.45+i*.14,1.178,.39),Vector3(.078,.013,.2),BRASS).rotation.y = -.38
	_box(Vector3(0,.375,.908),Vector3(.88,1.11,.092),DARK)
	_box(Vector3(0,.375,.96),Vector3(.81,1.04,.03),STEEL)
	_box(Vector3(0,.375,.982),Vector3(.75,.97,.032),"#101e2b")
	for column in 4:
		_box(Vector3(-.244+column*.163,.727,1.005),Vector3(.107,.066,.02),light)
	for row in 4:
		for column in 3:
			var tint := EDGE
			if row == 3 and column != 1: tint = "#dc7a51" if column == 0 else "#5bd7b7"
			_box(Vector3((column-1)*.223,.517-row*.17,1.019),Vector3(.177,.12,.062),tint)
	_box(Vector3(0,-.268,.27),Vector3(1.75,.075,1.13),STEEL)
	_box(Vector3(0,-.98,.05),Vector3(1.75,.044,1.43),DARK)
	if not opened:
		_box(Vector3(0,-.60,.725),Vector3(1.73,.66,.055),DARK)
		for i in 4:
			_box(Vector3(0,-.38-i*.15,.76),Vector3(1.71,.116,.045),STEEL)
	var y := -.34 if opened else -.91
	_box(Vector3(0,y,.815),Vector3(1.74,.14,.115),DARK)
	_box(Vector3(0,y,.88),Vector3(.55,.065,.035),light)

func _alarm_gate() -> void:
	var shell := "#344b76" if Options.foundry else PAINT
	var trim := "#748fb1" if Options.foundry else STEEL
	var light := "#56edff"
	_box(Vector3(0,-1.06,0),Vector3(2.24,.1,.69),DARK)
	_box(Vector3(0,-1,0),Vector3(1.6,.03,.57),trim)
	_box(Vector3(0,-.98,0),Vector3(1.6,.02,.045),light)
	_box(Vector3(0,1,0),Vector3(2.16,.23,.51),shell)
	_box(Vector3(0,1.12,0),Vector3(2.1,.025,.43),trim)
	_box(Vector3(0,1,.26),Vector3(1.45,.14,.03),DARK)
	_box(Vector3(0,1,.285),Vector3(.6,.047,.02),light)
	for side in [-1,1]:
		var x: float = side*.925
		_box(Vector3(x,0,0),Vector3(.3,2,.5),shell)
		_box(Vector3(x,-.905,0),Vector3(.36,.21,.6),trim)
		_box(Vector3(x,0,.26),Vector3(.23,1.51,.045),DARK)
		_box(Vector3(x-side*.15,0,0),Vector3(.018,1.55,.071),light)
		for i in 5:
			_box(Vector3(x,.28*(i-2),.29),Vector3(.144,.18,.025),light)
		for i in 3:
			_box(Vector3(side*.52+.14*(i-1),1,.28),Vector3(.077,.13,.016),"#f3bd63").rotation.z = -.44
		_screw(Vector3(x,.995,.26))
	_box(Vector3(-1.15,-.05,.2),Vector3(.3,.46,.22),DARK)
	_box(Vector3(-1.15,.018,.32),Vector3(.22,.2,.023),light)
	_box(Vector3(-1.15,-.165,.32),Vector3(.19,.035,.023),EDGE)
	var led: StandardMaterial3D = finishes[light]
	led.emission_enabled = true
	led.emission = Color(light)
	led.emission_energy_multiplier = .65
