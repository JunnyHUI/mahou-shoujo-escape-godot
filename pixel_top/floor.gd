extends "res://search_floor.gd"

const FINISH_FILE := "res://pixel_top/finishes.json"
var finishes: Dictionary
var edging: Array[Dictionary] = []
const FoundryLights := preload("res://pixel_top/foundry_lights.gd")
const Bays := [
	preload("res://pixel_top/foundry/bay0.png"),preload("res://pixel_top/foundry/bay1.png"),
	preload("res://pixel_top/foundry/bay2.png")
]
const Column := preload("res://pixel_top/foundry/column.png")
const Grille := preload("res://pixel_top/foundry/threshold.png")
const Chips := preload("res://pixel_top/foundry/chips.png")
const Damp := preload("res://pixel_top/foundry/damp.png")
var lamps := FoundryLights.new()
var ground_effects: Node2D
const GRID_PRECISION := 100
var wall_connections: Dictionary[Vector2i,int] = {}

const SERVICE_SIZE := Vector2(27,16)
const Service:=preload("res://pixel_top/foundry/hatch.png")
const PlateFont := preload("res://factory/art/fonts/body.otf")
const Stencil:=preload("res://pixel_top/foundry/number.png")

func _ready()->void:
	super()
	_apply_pixel_finishes()
	material = ShaderMaterial.new()
	material.shader = preload("res://pixel_top/foundry_floor.gdshader")
	ground_effects = _add_layer()
	add_child(lamps)
	var dust := _add_layer()
	dust.z_index = 3
	dust.material = ShaderMaterial.new()
	dust.material.shader = preload("res://pixel_top/foundry_air.gdshader")
	dust.draw.connect(func(): dust.draw_rect(Rect2(view_bounds()),Color.WHITE))
	# Geometry stays fixed until the next level. Separate canvas items let Godot
	# cull offscreen runs without rebuilding visible walls as the camera moves.
	for door in active_plan.doors:
		var threshold := _add_layer()
		threshold.draw.connect(_paint_threshold.bind(threshold,door))
	for wall in walls:
		_build_wall(wall)
	var details := _add_layer()
	details.draw.connect(_draw_details.bind(details))

func _add_layer() -> Node2D:
	var layer := Node2D.new()
	add_child(layer)
	return layer

func _apply_pixel_finishes()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	_build_wall_connections()
	finishes=JSON.parse_string(FileAccess.get_file_as_string(FINISH_FILE))
	finishes["出口"] = finishes["东侧出口"]
	for spec:Dictionary in finishes.values():
		spec.sheet=load("res://pixel_top/foundry/floor-"+str(spec.id)+".png")
	for patch in patches:
		var spec:Dictionary=finishes[patch.get("finish",patch.name)]
		patch.sheet=spec.sheet
		patch.period=patch.sheet.get_size()*.5
		if spec.id!="hallway":
			_cache_edging(patch.area,Color(spec.trim))

# Follow the physical wall on the room side. Open thresholds and internal floor
# rectangle boundaries have no strip. The wall cap covers the strip at junctions.
func _cache_edging(area:Rect2,color:Color)->void:
	for wall in walls:
		var vertical:=wall.size.y>wall.size.x
		var axis:=0 if vertical else 1
		var along:=1-axis
		var middle:=wall.get_center()[axis]
		var strip_start:=Vector2.ZERO
		if absf(middle-area.position[axis])<0.02:
			strip_start[axis]=wall.end[axis]+0.65
		elif absf(middle-area.end[axis])<0.02:
			strip_start[axis]=wall.position[axis]-1.4
		else:
			continue
		strip_start[along]=maxf(wall.position[along]+WALL*.5,area.position[along])
		var end:=minf(wall.end[along]-WALL*.5,area.end[along])
		if end<=strip_start[along]:continue
		var size:=Vector2.ONE*.75
		size[along]=end-strip_start[along]
		edging.append({"area":Rect2(strip_start,size),"color":color})

func _draw_room_edging()->void:
	for strip in edging:
		draw_rect(strip.area,Color(strip.color,.46))

# Rebuild once from the collision walls, including long runs that continue past a T.
func _build_wall_connections() -> void:
	var horizontal := {}
	var vertical := {}
	for wall in walls:
		var centerline := wall.grow(-WALL * 0.5)
		var a := Vector2i((centerline.position * GRID_PRECISION).round())
		var b := Vector2i((centerline.end * GRID_PRECISION).round())
		if a == b: continue
		wall_connections[a] = 0
		wall_connections[b] = 0
		if a.y == b.y:
			if not horizontal.has(a.y): horizontal[a.y] = []
			horizontal[a.y].append(Vector2i(a.x,b.x))
		else:
			if not vertical.has(a.x): vertical[a.x] = []
			vertical[a.x].append(Vector2i(a.y,b.y))
	for y:int in horizontal:
		for x:int in vertical:
			if _axis_arms(x,horizontal[y],8,2) and _axis_arms(y,vertical[x],1,4):
				wall_connections[Vector2i(x,y)] = 0
	for p:Vector2i in wall_connections:
		wall_connections[p] = _axis_arms(p.x,horizontal.get(p.y,[]),8,2) | _axis_arms(p.y,vertical.get(p.x,[]),1,4)

func _axis_arms(pos:int, runs:Array, before:int, after:int) -> int:
	var mask := 0
	for run:Vector2i in runs:
		if run.x <= pos and pos <= run.y:
			if run.x < pos: mask |= before
			if run.y > pos: mask |= after
	return mask

func _draw_joint(canvas:Node2D,center:Vector2, mask:int) -> void:
	var src := Vector2((mask % 4)*26,(mask >> 2)*26)
	canvas.draw_texture_rect_region(Column,Rect2(center-Vector2.ONE*WALL*.5,Vector2.ONE*WALL),Rect2(src,Vector2(26,26)))

# Choose the panel and its light together, without consuming gameplay randomness.
func _build_wall(wall: Rect2) -> void:
	var span := maxf(wall.size.x,wall.size.y)-WALL
	if span <= 0: return
	var vertical := wall.size.y>wall.size.x
	var count := maxi(1,roundi(span/69.0))
	var length := span/count
	var run := _add_layer()
	run.position = wall.position+Vector2.ONE*WALL*.5
	if vertical:
		run.position.y += span
		run.rotation = -PI*.5
	var pattern := floori(wall.position.x*.37 + wall.position.y*.56)
	var bay := posmod(pattern,count) if span>=88 else -1
	var warm := posmod(pattern,3)==0
	if bay>=0:
		lamps.lamp(run.transform*Vector2((bay+.5)*length,-1),vertical,warm)
	run.draw.connect(func():
		for i in count:
			var panel: Texture2D = Bays[0 if warm else 2] if i==bay else Bays[1]
			run.draw_texture_rect(panel,Rect2(i*length-.25,-WALL*.5,length+.5,WALL),false)
	)

func _paint_threshold(canvas:Node2D, d:Array) -> void:
	canvas.draw_set_transform(world(d[0],d[1]),PI*.5 if d[2] else 0.)
	canvas.draw_texture_rect(Grille,Rect2(-24,-8,48,16),false)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw()->void:
	if patches.is_empty():return
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	draw_rect(Rect2(view_bounds()),Color("#10172c"))
	for patch in patches:
		_draw_floor_patch(patch.area,patch.sheet,patch.period)
	_draw_room_edging()
	for wall in walls:
		for spread in [1.5,4.,8.,13.]:
			var shape := wall.grow(spread)
			shape.position += Vector2(1,2)
			draw_rect(shape,Color("#040a201b"))
		if maxf(wall.size.x,wall.size.y)>62:
			var turn := PI*.5 if wall.size.y>wall.size.x else 0.
			draw_set_transform(wall.get_center(),turn)
			draw_texture_rect(Chips, Rect2(-24,5,40,9),false,Color(1,1,1,.46))
			draw_texture_rect(Damp, Rect2(-14,-16,48,11),false)
			draw_set_transform(Vector2.ZERO)
	for door in active_plan.doors:
		var center := world(door[0],door[1])
		draw_set_transform(center,PI*.5 if door[2] else 0.)
		for sign_y in [-1,1]:
			for i in 3:
				var at := Vector2(11-i*5,sign_y*10)
				draw_line(at,at+Vector2(-2,sign_y*3),Color("#db9c5990"),1.3)
		draw_set_transform(Vector2.ZERO)

func _draw_details(canvas:Node2D)->void:
	if patches.is_empty():return
	_draw_wall_connections(canvas)
	for site in service_sites():
		var size:=SERVICE_SIZE
		canvas.draw_texture_rect(Service,Rect2(world(site[0],site[1])-size*.5,size),false)
	var at:=local_world("旧工具间",132,361)
	canvas.draw_texture_rect(Stencil,Rect2(at,Vector2(48,12)),false,Color(1,1,1,.62))
	for door in active_plan.doors:
		_draw_room_plate(canvas,door)

func plate_title(door:Array)->String:
	return "出口" if door[3] in ["基地大门","东侧大门"] else door[3]

# The wall can turn immediately outside one jamb. Choose the longer straight run.
func plate_bounds(door:Array)->Rect2:
	var center := world(door[0],door[1])
	var axis := Vector2.DOWN if door[2] else Vector2.RIGHT
	var along := 1 if door[2] else 0
	var run := 0.0
	var inset := (CELL-WALL)*.5 + 2.5
	for wall in walls:
		for side in [1,-1]:
			if wall.has_point(center + axis * ((CELL*.5 + WALL) * side)):
				var edge := wall.end if side > 0 else wall.position
				var span := edge[along] - center[along]
				if absf(span) > absf(run):run = span
	var length := minf(7.0 + 5.75 * plate_title(door).length(),absf(run)-inset-1.0)
	var size := Vector2(9.5,length) if door[2] else Vector2(length,9.5)
	return Rect2(center + axis * signf(run) * (inset + length*.5) - size*.5,size)

func _draw_room_plate(canvas:Node2D,door:Array)->void:
	var plate := plate_bounds(door)
	var title := plate_title(door)
	var axis := Vector2.DOWN if door[2] else Vector2.RIGHT
	var step := (plate.size.dot(axis) - 6.0) * 4.0 / title.length()
	var font_size := mini(20,floori(step))
	var frame := Rect2(-plate.size*2,plate.size*4)
	canvas.draw_set_transform(plate.get_center(),0,Vector2.ONE*.25)
	canvas.draw_rect(Rect2(frame.position+Vector2(1,2),frame.size),Color("#384d51"))
	canvas.draw_rect(frame,Color("#152835"))
	canvas.draw_rect(frame.grow(-1),Color("#aac1bd"))
	canvas.draw_rect(frame.grow(-3),Color("#243946"))
	canvas.draw_rect(frame.grow(-5),Color("#192c38"))
	for side in [-1,1]:
		var stud:Vector2 = axis * (side * (frame.size.dot(axis)*.5-7))
		canvas.draw_rect(Rect2(stud-Vector2(2,2),Vector2(4,5)),Color("#0b1722"))
		canvas.draw_rect(Rect2(stud-Vector2(1,1),Vector2(3,3)),Color("#f1c67c"))
	var baseline := (PlateFont.get_ascent(font_size)-PlateFont.get_descent(font_size))*.5
	for i in title.length():
		var center := axis * ((i-(title.length()-1)*.5)*step)
		canvas.draw_string(PlateFont,(center+Vector2(-font_size*.5,baseline)).round(),title[i],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("#ebfaff"))
	canvas.draw_set_transform(Vector2.ZERO)

func _draw_wall_connections(canvas:Node2D)->void:
	for point:Vector2i in wall_connections:
		_draw_joint(canvas,Vector2(point)/GRID_PRECISION,wall_connections[point])
