extends CanvasLayer
# Isolate the world canvas. UI, minimap and inspector remain at the native window resolution.
const Terms := preload("res://factory/terms.gd")
const Settings := preload("res://factory/display_options.gd")
const Playfield := preload("res://factory/playfield.gd")
const Resolve := preload("res://pixel_top/render/resolve.gdshader")
const Relief := preload("res://pixel_top/render/relief.gd")
const MAX_LIGHTS := 12
const JITTER := [Vector2(-.25,.125),Vector2(.25,-.125),Vector2(.125,.25),Vector2(-.125,-.25)]
var stage: Node2D
var scene: SubViewport
var relief: SubViewport
var geometry: Relief
var history: Array[SubViewport] = []
var output := TextureRect.new()
var shader := ShaderMaterial.new()
var previous := Transform2D.IDENTITY
var last_time := 0
var last_actor := Vector2.ZERO
var frame := 0
var compact := false
var old_mask: int
var old_layer: int
var lamps := PackedVector4Array()
var hues := PackedVector4Array()

func _target(label: String) -> SubViewport:
	var view := SubViewport.new()
	view.name = label
	view.disable_3d = true
	view.gui_disable_input = true
	view.handle_input_locally = false
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	return view

func _ready() -> void:
	stage = get_parent()
	name = "FoundryRender"
	layer = 0
	process_mode = Node.PROCESS_MODE_ALWAYS
	compact = Settings.scene_quality == Settings.Quality.BALANCED
	var main := get_viewport()
	old_mask = main.canvas_cull_mask
	old_layer = stage.visibility_layer
	stage.visibility_layer = 2
	main.set_canvas_cull_mask_bit(1,false)
	output.mouse_filter = Control.MOUSE_FILTER_IGNORE
	output.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	output.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(output)
	shader.shader = Resolve
	shader.set_shader_parameter("steel",preload("res://pixel_top/render/steel_nr.png"))
	shader.set_shader_parameter("warehouse",preload("res://pixel_top/render/warehouse_rgbm.png"))
	shader.set_shader_parameter("compact",compact)
	for i in 2:
		var target := _target("History%d"%i)
		history.append(target)
		var surface := ColorRect.new()
		surface.material = shader
		target.add_child(surface)
		surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	relief = _target("Height")
	geometry = Relief.new()
	relief.add_child(geometry)
	geometry.setup(stage)
	scene = _target("World")
	RenderingServer.viewport_attach_canvas(scene.get_viewport_rid(),stage.get_canvas())
	shader.set_shader_parameter("source",scene.get_texture())
	shader.set_shader_parameter("height_map",relief.get_texture())
	lamps.resize(MAX_LIGHTS)
	hues.resize(MAX_LIGHTS)
	RenderingServer.frame_pre_draw.connect(_frame)

func _process(_delta: float) -> void:
	var main := get_viewport()
	geometry.update_view(main.canvas_transform.affine_inverse() * Playfield.rect(main.get_visible_rect().size))

func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_frame)
	RenderingServer.viewport_remove_canvas(scene.get_viewport_rid(),stage.get_canvas())
	get_viewport().canvas_cull_mask = old_mask
	stage.visibility_layer = old_layer

func _lights(view: Rect2) -> void:
	var area := view.grow(60)
	var count := 0
	var limit := 8 if compact else MAX_LIGHTS
	var sight = stage.get_node("RoomSight")
	for spring in stage.mana_springs:
		if spring.remaining <= 0.0 or not area.has_point(spring.position) or not spring.is_visible_in_tree(): continue
		if not sight.contains_exposed_point(spring.position): continue
		lamps[count] = Vector4(spring.position.x,spring.position.y,15,62)
		hues[count] = Vector4(.04,.48,1.0,1.24)
		count += 1
		if count == limit: break
	# Equipment first, then wall lights, then light spilling in from outside the camera.
	var fixtures = stage.get_node("Floor").lamps
	for priority in 3:
		if count == limit: break
		for i in fixtures.emitters.size():
			var entry: Vector4 = fixtures.emitters[i]
			var pos := Vector2(entry.x,entry.y)
			if not area.has_point(pos): continue
			var rank := 2
			if view.has_point(pos): rank = 0 if i >= fixtures.wall_count else 1
			if rank != priority: continue
			lamps[count] = Vector4(entry.x,entry.y,absf(entry.z),entry.w)
			hues[count] = Vector4(1.0,.36,.085,1.42) if entry.z<0. else Vector4(.06,.68,1.0,1.14)
			count += 1
			if count == limit: break
	shader.set_shader_parameter("lamp_count",count)
	shader.set_shader_parameter("lights",lamps)
	shader.set_shader_parameter("hues",hues)

func _frame() -> void:
	var main := get_viewport()
	var area := Playfield.rect(main.get_visible_rect().size)
	var scale := main.get_final_transform().get_scale()
	var pixels := (area.size * scale).round().max(Vector2(16,16))
	var factor := minf(1.,(800. if compact else 1440.)/pixels.y)
	var size := Vector2i((pixels * factor).round())
	if scene.size != size:
		scene.size = size
		relief.size = size / 2
		for target in history: target.size = size
		frame = 0
	output.size = area.size
	var camera := main.canvas_transform
	var world := camera.affine_inverse() * area
	var matrix := camera.scaled(Vector2(size)/area.size)
	var actor: Vector2 = stage.player.global_position
	var velocity := matrix.origin - previous.origin
	var valid := frame>0 and velocity.length()<64. and previous.x.is_equal_approx(matrix.x) and actor.distance_to(last_actor)<32.
	var now := Time.get_ticks_usec()
	var dt := (now-last_time)*.000001
	last_time = now
	valid = valid and dt < .12 and not get_tree().paused
	# Stationary nearest-neighbour sprites must stay on the same texels.
	var jitter: Vector2 = JITTER[frame%4]*smoothstep(.15,1.5,velocity.length()) if valid else Vector2.ZERO
	shader.set_shader_parameter("shutter",minf(.40,.004/maxf(dt,.001)))
	var sample_matrix := matrix
	sample_matrix.origin += jitter
	RenderingServer.viewport_set_canvas_transform(scene.get_viewport_rid(),stage.get_canvas(),sample_matrix)
	relief.canvas_transform = matrix.scaled(Vector2(relief.size)/Vector2(size))
	_lights(world)
	shader.set_shader_parameter("world_rect",Vector4(world.position.x,world.position.y,world.size.x,world.size.y))
	shader.set_shader_parameter("actor",actor)
	shader.set_shader_parameter("actor_delta",actor-last_actor)
	shader.set_shader_parameter("pan",velocity)
	shader.set_shader_parameter("jitter",jitter)
	shader.set_shader_parameter("valid",valid)
	shader.set_shader_parameter("low_visibility",stage.player.body.blindfold_level > 0 or Terms.rank("dark")>0)
	var write := frame%2
	history[1-write].render_target_update_mode = SubViewport.UPDATE_DISABLED
	history[write].render_target_update_mode = SubViewport.UPDATE_ALWAYS
	shader.set_shader_parameter("last_frame",history[1-write].get_texture())
	output.texture = history[write].get_texture()
	previous = matrix
	last_actor = actor
	frame += 1
