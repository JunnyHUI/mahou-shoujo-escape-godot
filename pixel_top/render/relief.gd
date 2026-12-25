extends Node2D
const Furniture := preload("res://pixel_top/furnishing.gd")
const Fixture := preload("res://search_fixture.gd")
var stage: Node2D
var view: Rect2
var surfaces: Array[Rect2] = []
var floors: Array[Rect2] = []
var finishes := PackedColorArray()
# Ground height stays zero. G is metalness and B is roughness.
const FINISH := {
	"steel": Color(0,.72,.31), "deck": Color(0,.59,.39), "tread": Color(0,.55,.53),
	"ceramic": Color(0,.02,.23), "terrazzo": Color(0,.03,.33), "lino": Color(0,.04,.43),
	"rubber": Color(0,.05,.58), "slab": Color(0,.08,.61), "block": Color(0,.06,.68),
	"planks": Color(0,.025,.72), "brick": Color(0,.02,.82), "weave": Color(0,.01,.89)
}
var kinds := PackedColorArray()
var props: Array[Node2D] = []
var frames: Array[Rect2] = []
var previous: Dictionary = {}
var moving: Dictionary = {}
var movable: Array[Node2D] = []
const WALL := Color(1,.6,.87)
const METAL := Color(.58,.8,.56)
const PAINT := Color(.47,.18,.66)
const PAPER := Color(.4,.02,.94)

func setup(root: Node2D) -> void:
	stage = root
	var mask := ShaderMaterial.new()
	mask.shader = preload("res://pixel_top/render/silhouette.gdshader")
	material = mask
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var floor_node = stage.get_node("Floor")
	for patch in floor_node.patches:
		var finish: Dictionary = floor_node.finishes[patch.get("finish",patch.name)]
		floors.append(patch.area)
		finishes.append(FINISH[finish.material])
	for wall: Rect2 in floor_node.walls:
		surfaces.append(wall)
	for obj in stage.get_children():
		var kind := PAINT
		if obj is Furniture:
			match obj.kind:
				"service": continue
				"stool":
					movable.append(obj)
					continue
				"record-bundles","file-rack","stack","carton-stack","folded-cloths","pallet": kind = PAPER
				"motor-stand","robot-jig","wire-spool","pipe-bundle","prototype","wash-sink": kind = METAL
			var fit: Vector2 = obj.extent / obj.picture.get_size()
			var size: Vector2 = obj.picture.get_size() * minf(fit.x,fit.y)
			frames.append(Rect2(-size*.5,size))
		elif obj is Fixture:
			kind = METAL
			frames.append(obj.footprint if obj.passcode else obj.frame)
		else: continue
		props.append(obj)
		kinds.append(kind)

func update_view(area: Rect2) -> void:
	view = area.grow(50)
	queue_redraw()

# R identifies moving silhouettes. GB encode their displacement, centred on 128.
func _velocity(key: Node2D, points: PackedVector2Array) -> PackedColorArray:
	var old: PackedVector2Array = previous.get(key,points)
	moving[key] = points
	var colors := PackedColorArray()
	for i in points.size():
		var delta := (points[i]-old[i]).limit_length(12.) if old.size()==points.size() else Vector2.ZERO
		colors.append(Color(.76,(128.+delta.x*10.)/255.,(128.+delta.y*10.)/255.))
	return colors

func _draw() -> void:
	moving = {}
	draw_rect(view,FINISH.deck)
	for i in floors.size():
		if view.intersects(floors[i]): draw_rect(floors[i],finishes[i])
	for wall in surfaces:
		if view.intersects(wall): draw_rect(wall,WALL)
	if stage.bed.custom_art:
		draw_rect(Rect2(stage.bed.position-stage.bed.footprint*.5,stage.bed.footprint),PAPER)
	for i in props.size():
		var obj = props[i]
		if not view.has_point(obj.position): continue
		draw_set_transform_matrix(obj.global_transform)
		if obj is Fixture and obj.table: draw_rect(obj.solid_bounds,PAINT)
		draw_texture_rect(obj.picture,frames[i],false,kinds[i])
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for door in stage.get_node("Doors").get_children():
		if not view.grow(46).has_point(door.global_position): continue
		var poly: PackedVector2Array = door.sight_leaf()
		if poly.size()>=3 and absf((poly[1]-poly[0]).cross(poly[2]-poly[0]))>.001:
			draw_polygon(poly,_velocity(door,poly))
	for obj in movable:
		if view.has_point(obj.position): draw_circle(obj.position,5.4,_velocity(obj,[obj.position])[0])
	var sight = stage.get_node("RoomSight")
	for obj in stage.get_node("Patrols").get_children():
		if obj is Node2D and obj.is_visible_in_tree() and view.has_point(obj.global_position):
			if not sight.contains_exposed_point(obj.global_position): continue
			draw_circle(obj.global_position,9.,_velocity(obj,[obj.global_position])[0])
	previous = moving
