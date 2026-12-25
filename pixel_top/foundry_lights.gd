extends Node2D

# Baked radial falloff keeps the lamps cheap on the compatibility renderer.
# Sprites share one material. Godot culls lights outside the camera.
const Glow := preload("res://pixel_top/foundry/halo.png")
const Paint := preload("res://pixel_top/foundry/paint.png")
const RoundShadow := preload("res://pixel_top/foundry/round-shadow.png")
const Shade := preload("res://pixel_top/foundry/shade.png")
const Figure := preload("res://pixel_top/furnishing.gd")
const Fixture := preload("res://search_fixture.gd")
const Brass := Color("#ff9339")
const Ice := Color("#24ddfc")

var emitters := PackedVector4Array()
var wall_count := 0

func _ready() -> void:
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive

func pool(at: Vector2, span: Vector2, color: Color, power: float) -> void:
	if span.x >= 79 and span.y >= 70:
		var height := 16. if power < .25 else 12.
		emitters.append(Vector4(at.x,at.y,-height if color==Brass else height,63. if power < .25 else 74.))
	var glow := Sprite2D.new()
	glow.use_parent_material = true
	glow.texture = Glow
	glow.position = at
	glow.scale = span / Glow.get_size()
	glow.self_modulate = Color(color,power)
	add_child(glow)

func lamp(at: Vector2, vertical: bool, warm: bool) -> void:
	var hue := Brass if warm else Ice
	var wh := Vector2(19,7) if not vertical else Vector2(7,19)
	pool(at,wh*1.8,hue,.57)
	pool(at,wh*4+Vector2(9,9),hue,.32)
	pool(at,Vector2(92,96),hue,.19)

func dress(stage: Node2D, floor_node: Node2D) -> void:
	wall_count = emitters.size()
	# Fixed furniture casts onto the floor. The stool's contact shadow travels with the stool.
	for item in stage.get_children():
		var bounds: Rect2
		if item is Figure:
			if item.kind == "service": continue
			if item.kind == "stool":
				_round_shadow(item.sprite,Vector2(1,1.75),item.sprite.texture.get_width()*1.4)
				continue
			bounds = item.survey_bounds()
			match item.kind:
				"wire-spool":
					_round_shadow(floor_node,bounds.get_center()+Vector2(1,1.6),bounds.size.x*1.31)
					continue
				"workbench", "reader-desk":
					var pos := bounds.position+Vector2(10,7)
					pool(pos,Vector2(16,13),Brass,.72)
					pool(pos,Vector2(86,77),Brass,.55)
				"nightstand":
					var pos := bounds.position+Vector2(10,4)
					pool(pos, Vector2(14,14),Brass,.55)
					pool(pos, Vector2(120,103),Brass,.43)
				"monitor-console", "scope":
					pool(item.position, bounds.size*1.75, Ice,.34)
					pool(item.position+Vector2(0,10), Vector2(133,97), Ice,.20)
				"motor-stand", "robot-jig", "test-platform", "prototype":
					_mark_base(floor_node, bounds)
					var c := Brass if item.kind=="motor-stand" else Ice
					var source: Vector2 = item.position
					if item.kind=="prototype": source += Vector2(-9,-1)
					pool(source,Vector2(29,29),c,.46)
					pool(source,Vector2(91,84),c,.23)
		elif item is Fixture:
			bounds = item.survey_bounds().abs()
			if item.passcode: pool(item.position,Vector2(39,43),Ice,.28)
		else: continue
		_shadow(floor_node,bounds)
	if stage.bed.custom_art:
		_shadow(floor_node,Rect2(stage.bed.position-stage.bed.footprint*.5,stage.bed.footprint))

func _mark_base(parent: Node2D, box: Rect2) -> void:
	var stencil := Sprite2D.new()
	stencil.texture = Paint
	stencil.position = box.get_center()
	stencil.scale = (box.size+Vector2(17,17)) / Paint.get_size()
	stencil.self_modulate.a = .64
	parent.add_child(stencil)

func _round_shadow(parent: Node2D, center: Vector2, diameter: float) -> void:
	var shade := Sprite2D.new()
	shade.texture = RoundShadow
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.show_behind_parent = true
	shade.position = center
	shade.scale = Vector2.ONE * diameter / RoundShadow.get_width()
	parent.add_child(shade)

func _shadow(parent: Node2D, box: Rect2) -> void:
	var shade := Sprite2D.new()
	shade.texture = Shade
	shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shade.scale = (box.size+Vector2(2,2))/Vector2(80,60)
	shade.position = box.get_center()+Vector2(.65,1.15)
	parent.add_child(shade)
