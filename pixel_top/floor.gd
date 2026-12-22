extends "res://search_floor.gd"

const FINISH_FILE := "res://pixel_top/finishes.json"
var finishes: Dictionary
var edging: Array[Dictionary] = []
const Wall:=preload("res://pixel_top/wall.png")
const WallJoints := preload("res://pixel_top/wall-joints.png")
const GRID_PRECISION := 100
var wall_connections: Dictionary[Vector2i,int] = {}

const SERVICE_SIZE := Vector2(27,16)
const Service:=preload("res://pixel_top/service.png")
const PlateFont := preload("res://factory/art/fonts/body.otf")
const Stencil:=preload("res://pixel_top/stencil.png")

func _ready()->void:
	super()
	_apply_pixel_finishes()
	# Geometry stays fixed until the next level. Separate canvas items let Godot
	# cull offscreen runs without rebuilding visible walls as the camera moves.
	for door in active_plan.doors:
		var threshold := _add_layer()
		threshold.draw.connect(_paint_threshold.bind(threshold,door))
	if wall_casts_shadow:
		var shadows := _add_layer()
		shadows.draw.connect(_paint_shadows.bind(shadows))
	for wall in walls:
		var run := _add_layer()
		run.draw.connect(_paint_wall.bind(run,wall))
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
		spec.sheet=load("res://pixel_top/finishes/"+str(spec.id)+".png")
	for patch in patches:
		var spec:Dictionary=finishes[patch.get("finish",patch.name)]
		patch.sheet=spec.sheet
		patch.period=Vector2.ONE*float(spec.period)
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
		draw_rect(strip.area,strip.color)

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
	var src := Vector2((mask % 4)*40,(mask >> 2)*40)
	canvas.draw_texture_rect_region(WallJoints,Rect2(center-Vector2.ONE*WALL*0.5,Vector2.ONE*WALL),Rect2(src,Vector2(40,40)))

func _paint_wall(canvas:Node2D,wall:Rect2)->void:
	var vertical:=wall.size.y>wall.size.x
	var span:=maxf(wall.size.x,wall.size.y)
	var count:=maxi(1,roundi(span/75.0))
	var length:=span/count
	var origin:=wall.position+Vector2(WALL,0) if vertical else wall.position
	canvas.draw_set_transform(origin,PI*.5 if vertical else 0.)
	for i in count:
		canvas.draw_texture_rect(Wall,Rect2(i*length,0,length,WALL),false)
		if length > WALL*3.5:
			_draw_panel_seat(canvas,Vector2((i+0.5)*length,WALL*.5),i%3 == 0)
	for i in range(1,count):
		_draw_joint(canvas,Vector2(i*length,WALL*.5),10)

# Keep flush fasteners inside straight caps, away from the corner tiles.
func _draw_panel_seat(canvas:Node2D,center: Vector2, slotted: bool) -> void:
	var panel := Rect2(center-Vector2(4,2.5), Vector2(8,5))
	canvas.draw_rect(panel,Color("#748887"))
	canvas.draw_rect(panel.grow(-.32),Color("#97a59b"))
	for x in [-3.0,3.0]:
		canvas.draw_rect(Rect2(center+Vector2(x-.3,-.35),Vector2(.65,.7)),Color("#586d70"))
	if slotted:
		for x in [-1.2,0.,1.2]:
			canvas.draw_rect(Rect2(center+Vector2(x-.26,-1.2),Vector2(.52,2.4)),Color("#607678"))

func _draw()->void:
	if patches.is_empty():return
	_draw_surface()

func _draw_details(canvas:Node2D)->void:
	if patches.is_empty():return
	_draw_wall_connections(canvas)
	for site in service_sites():
		var size:=SERVICE_SIZE
		canvas.draw_texture_rect(Service,Rect2(world(site[0],site[1])-size*.5,size),false)
	# The yellow loading stripe follows the workbench wall, leaving the aisle open.
	var rail:=local_world("旧工具间",100,341)
	canvas.draw_line(rail,rail+Vector2(114,0),Color("#95a58a"),.55)
	for i in 15:
		var tick:=rail+Vector2(i*8,1.5)
		canvas.draw_line(tick,tick+Vector2(3,0),Color("#a7a081"),.65)
	var at:=local_world("旧工具间",132,361)
	canvas.draw_texture_rect(Stencil,Rect2(at,Vector2(42,14)),false,Color(1,1,1,.82))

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
