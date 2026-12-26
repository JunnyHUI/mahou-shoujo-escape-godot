extends "res://factory/floor.gd"

const Rooms := preload("res://factory/rooms.gd")
static var SERVICE_ROOMS := Rooms.with("service")
static var SERVICE_SITES := SERVICE_ROOMS.map(func(room): return Rooms.info(room).service)
const JOINT := Vector2(720,336)
# Saves with another number describe a different map and are refused. Raise it when geometry or placement changes.
const LAYOUT_REVISION := 22
const RANDOM_REVISION := 7
const DUCT_REVISION := 20
const CREVICE_REVISION := 22
const RandomLayout := preload("res://factory/random_layout.gd")
const MONITOR_REVISION := 6
static var original:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://layout.json"))
static var plan := _with_monitoring_room()
var active_plan := plan

# Old saves index doors, walls and loot by the original generation order.
static func _with_monitoring_room() -> Dictionary:
	var next := original.duplicate(true)
	var room: Dictionary = next.monitoring
	var label: String = room.floor[4]
	next.floors.append(room.floor)
	next.doors.append(room.door)
	next.walls.erase(room.replaces)
	next.walls.append_array(room.walls)
	next.furnishings.append_array(room.furnishings)
	next.container_types[label] = ["safe"]
	next.wall_layouts[label] = room.layouts
	return next

static var PLAN_SCALE:float=plan.world_scale
# Root the new wing at the existing passage rather than scaling the original rooms.
static var OFFSET:Vector2=JOINT-Vector2(53.8,372)*PLAN_SCALE
@export var wall_casts_shadow := true
const PATCH_CELL_SIZE := CELL * 2
var _patch_cells: Dictionary[Vector2i, Array] = {}
var _map_bounds := Rect2i()
var support_split: Vector3
var _room_zones: Dictionary[String, int] = {}

static func world(x:float,y:float)->Vector2:
	return OFFSET+Vector2(x,y)*PLAN_SCALE

func generate(run_seed:int)->void:
	active_plan = RandomLayout.new().generate(plan,run_seed)
	active_plan.services = []
	for i in SERVICE_SITES.size():
		var site: Array = SERVICE_SITES[i]
		var shift: Vector2 = active_plan.shifts[SERVICE_ROOMS[i]]
		active_plan.services.append([site[0]+shift.x,site[1]+shift.y])

func service_sites()->Array:
	return active_plan.get("services",SERVICE_SITES)

func local_world(room:String,x:float,y:float)->Vector2:
	return world(x,y)+active_plan.get("shifts",{}).get(room,Vector2.ZERO)*PLAN_SCALE

func _ready()->void:
	signage_font=ThemeDB.fallback_font
	for r in active_plan.floors:
		var area:=Rect2(world(r[0],r[1]), Vector2(r[2],r[3])*PLAN_SCALE)
		var sheet:Texture2D=preload("res://prop-art/deck-store.png")
		var period:=Vector2(240,144)
		if r[4] == Rooms.HALL or r[4] in Rooms.GATES.values():
			sheet=preload("res://prop-art/deck-hall.png")
			period=Vector2(576,96)
		elif Rooms.info(r[4]).get("floor") == "cell":
			sheet=preload("res://prop-art/deck-cell.png")
			period=Vector2(192,144)
		_register_patch({"area":area,"name":r[4],"sheet":sheet,"period":period*PLAN_SCALE/2.5})
	var middle := Vector2(_map_bounds.get_center())
	support_split = Vector3(middle.x, middle.y, middle.y)
	if active_plan.has("support_split"):
		support_split = active_plan.support_split * PLAN_SCALE + Vector3(OFFSET.x, OFFSET.y, OFFSET.y)
	# A room belongs to its entrance even when the dividing line crosses its floor.
	for door in active_plan.doors:
		_room_zones[door[3]] = _aisle_zone(world(door[0], door[1]))
	for edge in active_plan.walls:
		_wall_between(world(edge[0],edge[1]),world(edge[2],edge[3]))
	queue_redraw()

static func cell_at(point: Vector2) -> Vector2i:
	return Vector2i((point / PATCH_CELL_SIZE).floor())

static func cells_in(area: Rect2) -> Array[Vector2i]:
	var first := cell_at(area.position)
	var last := cell_at(area.end)
	var cells: Array[Vector2i] = []
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			cells.append(Vector2i(x, y))
	return cells

func _register_patch(patch: Dictionary) -> void:
	var area: Rect2 = patch.area
	var bounds := Rect2i(area).grow(BORDER)
	_map_bounds = bounds if patches.is_empty() else _map_bounds.merge(bounds)
	patches.append(patch)
	# Later floor patches take precedence in overlapping rooms.
	for cell in cells_in(area):
		_patch_cells.get_or_add(cell, []).push_front(patch)

func view_bounds()->Rect2i:
	return _map_bounds

func _aisle_zone(point: Vector2) -> int:
	if point.x < support_split.x: return 0 if point.y < support_split.y else 1
	return 2 if point.y < support_split.z else 3

func support_zone(point: Vector2) -> int:
	return _room_zones.get(location_at(point), _aisle_zone(point))

func location_at(point:Vector2)->String:
	for patch: Dictionary in _patch_cells.get(cell_at(point), []):
		if patch.area.has_point(point):
			return patch.name
	return ""

func _draw()->void:
	if patches.is_empty():return
	_draw_surface()
	for d in active_plan.doors:_paint_threshold(self,d)
	draw_set_transform(Vector2.ZERO)
	if wall_casts_shadow:_paint_shadows(self)
	for wall in walls:_draw_wall(wall)

func _draw_surface()->void:
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED
	var bounds:=Rect2(view_bounds())
	draw_texture_rect(VoidArt,bounds,true,Color("#8b91ab"))
	for p in patches:
		_draw_floor_patch(p.area,p.sheet,p.period)
	_draw_room_edging()
	# Inspection covers sit clear of the walking line at selected service stations.
	for site in service_sites():
		var center:=world(site[0],site[1])
		draw_texture_rect_region(ROOMS[0][3],Rect2(center-Vector2(20.8,12.2)*PLAN_SCALE/2.5,Vector2(41.6,24.4)*PLAN_SCALE/2.5),Rect2(759,491,250,147))

func _paint_threshold(canvas:Node2D,d:Array)->void:
	var where:=world(d[0],d[1])
	canvas.draw_set_transform(where,PI/2 if d[2] else 0.0)
	canvas.draw_rect(Rect2(-24,-5,48,10),Color("#4e5d65"))
	for y in [-2,2]:canvas.draw_line(Vector2(-24,y),Vector2(24,y),Color("#96a6a8"),.65)
	for i in range(4):
		canvas.draw_line(Vector2(-14+i*7,7),Vector2(-12+i*7,10),Color("#d9ac66"),1.6,true)

func _paint_shadows(canvas:Node2D)->void:
	for wall in walls:Shadow.paint(canvas,wall,1)

func _draw_floor_patch(area:Rect2,sheet:Texture2D,period:Vector2)->void:
	var uv:=sheet.get_size()/period
	draw_texture_rect_region(sheet,area,Rect2((area.position-OFFSET)*uv,area.size*uv),Color.WHITE,false,false)

func _draw_room_edging()->void:
	pass
