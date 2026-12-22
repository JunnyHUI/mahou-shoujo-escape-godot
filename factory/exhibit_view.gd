extends Control

const Options := preload("res://factory/display_options.gd")
const Backdrop := preload("res://factory/studio_backdrop.gdshader")
var viewport := SubViewport.new()
var camera := Camera3D.new()
var display := Node3D.new()
var source: PackedScene
var _leather_level := 2
# Keep grade overrides alive while queued viewport draws still use the previous finish.
var _finishes: Dictionary[StandardMaterial3D, Dictionary] = {}
var model: Node3D
var field := ShaderMaterial.new()
var yaw := 0.0
var pitch := 0.80
var dragging := false
var upright := false
var pixel_inspection := false
var thumbnail := false
var equipment_inspection := false
var exhibit_bounds := AABB()
var texture := TextureRect.new()
var ruler := Control.new()
const GagCore := preload("res://items/models/gag_core.glb")
var _gag_core: Node3D
const Armbinder := preload("res://items/models/armbinder.glb")
var fitting_mask := -1

func show_armbinder(shoulders: bool, upper_band: bool, wrist_band: bool) -> void:
	show_model(Armbinder, true)
	var mask := int(shoulders) + 2 * int(upper_band) + 4 * int(wrist_band)
	if mask == fitting_mask:
		return
	fitting_mask = mask
	for part in model.find_children("*", "MeshInstance3D", true, false):
		if part.name.begins_with("Shoulders_"):
			part.visible = shoulders
		elif part.name.begins_with("UpperBand_"):
			part.visible = upper_band
		elif part.name.begins_with("WristBand_"):
			part.visible = wrist_band
	_render()

func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	var paper := ColorRect.new()
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.shader = Backdrop
	paper.material = field
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var stage := Node3D.new()
	viewport.add_child(stage)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#d6edf9")
	sky_mat.sky_horizon_color = Color("#626779")
	sky_mat.ground_horizon_color = Color("#58515a")
	sky_mat.ground_bottom_color = Color("#20252c")
	sky.sky_material = sky_mat
	env.environment.sky = sky
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.environment.ambient_light_energy = 0.66
	env.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	stage.add_child(env)
	stage.add_child(display)
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	_light(stage, Vector3(-3,5,4), Color("#ffe7cd"), 2.1)
	_light(stage, Vector3(4,2,-4), Color("#a7cfe7"), 1.9)
	_light(stage, Vector3(2,1,4), Color("#f0f1ff"), 0.65)
	_set_preview(null)
	texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(texture)
	texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ruler)
	ruler.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ruler.draw.connect(_draw_frame)
	resized.connect(_render)
	visibility_changed.connect(_visibility)
	focus_entered.connect(ruler.queue_redraw)
	focus_exited.connect(ruler.queue_redraw)
	_render()

func _light(stage: Node3D, pos: Vector3, tone: Color, energy: float) -> void:
	var lamp := DirectionalLight3D.new()
	stage.add_child(lamp)
	lamp.position = pos
	lamp.look_at(Vector3.ZERO)
	lamp.light_color = tone
	lamp.light_energy = energy

func _set_preview(art: Texture2D) -> void:
	dragging = false
	texture.texture = art if art else viewport.get_texture()
	texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if art else TextureRect.STRETCH_SCALE
	mouse_default_cursor_shape = Control.CURSOR_ARROW if art else Control.CURSOR_DRAG
	tooltip_text = "" if art else ("拖动旋转" if OS.has_feature("mobile") else "拖动旋转 · 方向键微调")
	accessibility_name = "穿戴预览" if art else "旋转模型"

func show_model(asset: PackedScene, front := false, pixel := false, equipment := false) -> void:
	if texture.texture != viewport.get_texture():
		_set_preview(null)
	if source == asset and equipment_inspection == equipment and not pixel and not pixel_inspection:
		return
	equipment_inspection = equipment
	pixel_inspection = pixel
	viewport.msaa_3d = Viewport.MSAA_DISABLED if pixel else Viewport.MSAA_4X
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if pixel else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	fitting_mask = -1
	source = asset
	_leather_level = 2
	_gag_core = null
	if model:
		display.remove_child(model)
		model.queue_free()
		model = null
	if asset:
		model = asset.instantiate()
		display.add_child(model)
		if pixel or equipment:
			var parts := model.find_children("*", "MeshInstance3D", true, false)
			var to_display := display.global_transform.affine_inverse()
			for i in parts.size():
				var part:MeshInstance3D = parts[i]
				var bounds:AABB = to_display * part.global_transform * part.get_aabb()
				exhibit_bounds = bounds if i == 0 else exhibit_bounds.merge(bounds)
	yaw = 0.0 if pixel else -0.29
	upright = front
	pitch = PI/2 if pixel else (0.25 if front else 0.95)
	if thumbnail:
		yaw = -0.4
		pitch = 0.46
	elif asset == Armbinder:
		# Keep the chest link centered over the sleeve until the player rotates it.
		yaw = -0.08
		pitch = 0.10
	elif pixel and model and model.has_meta(&"inspection_angles"):
		var angles: Vector2 = model.get_meta(&"inspection_angles")
		yaw = angles.x
		pitch = angles.y
	_render()

const Binding := preload("res://player/restraint.gd")
const LeatherColors := {
	3: {"Hide":"#302d38","Edge":"#191822","Liner":"#17151a","Cord":"#918c99"},
	4: {"Hide":"#214779","Edge":"#102345","Liner":"#141d33","Cord":"#8faece"}
}
const RopeColors := {
	3: {"Fibre":"#8a1726"},
	4: {"Fibre":"#0d3662"}
}

func _show_gag_core(extended: bool) -> void:
	if extended == (_gag_core != null and _gag_core.visible):
		return
	# Both straps use the Patent mesh as the centre of the interchangeable core.
	var ball := model.get_node("Patent") as MeshInstance3D
	if not _gag_core:
		_gag_core = GagCore.instantiate()
		model.add_child(_gag_core)
		_gag_core.position = ball.transform * ball.get_aabb().get_center()
	ball.visible = not extended
	_gag_core.visible = extended
	yaw = -1.15 if extended else -0.29
	pitch = 0.54 if extended else 0.25
	_render()

func show_equipment(asset: Resource, kind: Binding.Kind, level: int, dildo_gag := false) -> void:
	if asset is SpriteFrames and kind in [Binding.Kind.MOUTH_PLUG, Binding.Kind.PLUG_CORE]:
		var frame: AtlasTexture = asset.get_frame_texture(&"plug", int(kind == Binding.Kind.MOUTH_PLUG and not dildo_gag))
		var preview := AtlasTexture.new()
		preview.atlas = frame.atlas
		preview.region = frame.region
		asset = preview
	if asset is Texture2D:
		if kind == Binding.Kind.LATEX_SUIT:
			asset = Options.fabric(asset.resource_path)
		if texture.texture != asset:
			show_model(null)
			_set_preview(asset)
		return
	show_model(asset, kind in Binding.MOUTH_KINDS or kind in [Binding.Kind.BLINDFOLD, Binding.Kind.HIGH_HEELS], false, true)
	if kind in [Binding.Kind.BALL_GAG, Binding.Kind.HARNESS_GAG]:
		_show_gag_core(dildo_gag)
		return
	var rope: bool = Binding.TYPES[kind].get("family") == Binding.Family.ROPE
	if (not rope and not Binding.supports_advanced_belt(kind)) or level == _leather_level:
		return
	_leather_level = level
	var colors := RopeColors if rope else LeatherColors
	var palette: Dictionary = colors.get(level,{})
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var base := part.mesh.surface_get_material(i) as StandardMaterial3D
			if not base or not colors[3].has(base.resource_name):
				continue
			var finish: StandardMaterial3D
			if palette.has(base.resource_name):
				var finishes: Dictionary = _finishes.get_or_add(base, {})
				if not finishes.has(level):
					finish = base.duplicate()
					finish.albedo_color = Color(palette[base.resource_name])
					finishes[level] = finish
				finish = finishes[level]
			part.set_surface_override_material(i,finish)
	_render()

func _visibility() -> void:
	dragging = false
	if is_visible_in_tree():
		_render()
	else:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _render() -> void:
	if not is_node_ready() or not is_visible_in_tree() or size.x < 2 or size.y < 2:
		return
	viewport.size = Vector2i((size * (0.5 if pixel_inspection and not thumbnail else 1.0)).ceil())
	field.set_shader_parameter("dimensions", size)
	camera.size = maxf(3.0 if upright else 2.1, 3.35 * size.y / size.x)
	var eye := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*5.0
	var right := Vector3(cos(yaw),0,-sin(yaw))
	var back := eye.normalized()
	var up := back.cross(right)
	camera.transform = Transform3D(Basis(right,up,back),eye)
	if equipment_inspection or pixel_inspection:
		var span := exhibit_bounds.size
		camera.size = 1.14 * maxf(up.abs().dot(span),right.abs().dot(span)*size.y/size.x)
		var angled := equipment_inspection or (model and model.has_meta(&"inspection_angles"))
		if thumbnail or angled:
			camera.position += exhibit_bounds.get_center()
		if angled:
			# Keep a readable width even for edge-on views.
			camera.size = maxf(camera.size, span.length() * .50)
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	ruler.queue_redraw()

func _draw_frame() -> void:
	var edge := Color("#899da593")
	var gap := 12.0
	for x in [gap,size.x-gap]:
		for y in [gap,size.y-gap]:
			var corner := Vector2(x,y)
			ruler.draw_line(corner,corner+Vector2(12 if x==gap else -12,0),edge,1.4)
			ruler.draw_line(corner,corner+Vector2(0,12 if y==gap else -12),edge,1.4)
	for i in range(-5,6):
		var x := size.x*0.5+i*8.0
		ruler.draw_line(Vector2(x,size.y-10),Vector2(x,size.y-10-(5 if i==0 else 2)),edge)
	if has_focus():
		ruler.draw_rect(Rect2(Vector2.ONE,size-Vector2(2,2)),Color("#b2b9fa"),false,1)

func _gui_input(event: InputEvent) -> void:
	if not model: return
	var limit := PI/2 if pixel_inspection else 1.4
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging: grab_focus()
	elif event is InputEventMouseMotion and dragging:
		yaw -= event.relative.x * 0.010
		pitch = clampf(pitch + event.relative.y * 0.009, -limit, limit)
	elif event.is_action_pressed("ui_left",true) or event.is_action_pressed("ui_right",true):
		yaw += -0.13 if event.is_action_pressed("ui_left",true) else 0.13
	elif event.is_action_pressed("ui_up",true) or event.is_action_pressed("ui_down",true):
		pitch = clampf(pitch + (0.13 if event.is_action_pressed("ui_up",true) else -0.13),-limit,limit)
	elif event is InputEventScreenDrag:
		yaw -= event.relative.x * 0.01
		pitch = clampf(pitch + event.relative.y * 0.009,-limit,limit)
	else:
		return
	_render()
	accept_event()
