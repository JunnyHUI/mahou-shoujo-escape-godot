extends TextureRect

const CANVAS := Vector2(662, 2410)
const Options := preload("res://factory/display_options.gd")
static var meshes: Dictionary = {}
static var variants: Dictionary[Shader, Dictionary] = {}

# The main menu changes the profile before any portrait panels are created.
static func shader_for(source: Shader, feature := "") -> Shader:
	var defines := "#define PORTRAIT_COMPAT\n" if Options.portrait_compat else ""
	if not feature.is_empty():
		defines += "#define " + feature + "\n"
	if defines.is_empty(): return source
	var by_feature: Dictionary = variants.get_or_add(source, {})
	if not by_feature.has(defines):
		var variant := Shader.new()
		variant.code = defines + source.code
		by_feature[defines] = variant
	return by_feature[defines]

var surface := MeshInstance2D.new()
var current: Texture2D
var canvas := CANVAS

func _init() -> void:
	# The TextureRect still owns layout and the source art exposed to the action feed.
	self_modulate.a = 0.0
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if Options.portrait_compat else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(surface)
	resized.connect(_fit)

func _fit() -> void:
	var factor := minf(size.x / canvas.x, size.y / canvas.y)
	surface.scale = Vector2.ONE * factor
	surface.position = (size - canvas * factor) * 0.5

static func _axis(start: float, stop: float, fine_start: int, fine_end: int) -> PackedFloat32Array:
	var points := PackedFloat32Array([start])
	var point := ceili(start / 24.0) * 24
	while point < stop:
		if point > start and (point < fine_start or point > fine_end):
			points.append(point)
		point += 24
	point = maxi(fine_start, ceili(start / 3.0) * 3)
	while point <= fine_end and point < stop:
		if point > start:
			points.append(point)
		point += 3
	points.append(stop)
	points.sort()
	return points

# Supply an explicit neutral tint on drivers with no white default attribute.
static func add_white_tint(arrays: Array) -> void:
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color.WHITE)
	arrays[Mesh.ARRAY_COLOR] = colors

static func _build(source: Texture2D) -> ArrayMesh:
	var region := Rect2(Vector2.ZERO, source.get_size())
	var origin := Vector2.ZERO
	var atlas_size := region.size
	if source is AtlasTexture:
		region = source.region
		origin = source.margin.position
		atlas_size = source.atlas.get_size()
	var rear := not source is AtlasTexture and region.size != CANVAS
	# Only geometry and UV inputs identify a mesh. Never retain the layer texture here.
	var density := float(source.get_meta(&"pixels_per_unit", 1.0))
	var key := [region, origin, atlas_size, rear, density]
	if meshes.has(key): return meshes[key]
	region.size /= density
	var xs := _axis(origin.x, origin.x + region.size.x, 276 if rear else 216, 474 if rear else 456)
	# Compact neck plates need enough vertical vertices to keep the buckle pinned.
	var fine_bottom := 520 if origin.y >= 398 and origin.y < 456 and region.size.y <= 128 else 348
	var ys := _axis(origin.y, origin.y + region.size.y, 393 if rear else 252, 588 if rear else fine_bottom)
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	indices.resize(6 * (xs.size() - 1) * (ys.size() - 1))
	var offset := 0
	for y in ys.size():
		for x in xs.size():
			var p := Vector2(xs[x], ys[y])
			vertices.append(p)
			uv.append((region.position + (p - origin) * density) / atlas_size)
			if x > 0 and y > 0:
				var b := vertices.size() - 1
				var a := b - xs.size() - 1
				indices[offset] = a
				indices[offset + 1] = b - 1
				indices[offset + 2] = a + 1
				indices[offset + 3] = a + 1
				indices[offset + 4] = b - 1
				indices[offset + 5] = b
				offset += 6
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	add_white_tint(arrays)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	meshes[key] = result
	return result

func sync_art(mapped: ArrayMesh = null) -> void:
	if current == texture:
		return
	current = texture
	surface.visible = current != null
	if not current:
		surface.mesh = null
		surface.texture = null
		return
	canvas = CANVAS if mapped or current is AtlasTexture else current.get_size()
	surface.mesh = mapped if mapped else _build(current)
	var sheet: Texture2D = current.atlas if current is AtlasTexture else current
	var path := sheet.resource_path
	surface.texture = Options.fabric(path) if path.begins_with("res://factory/art/") and not path.contains("::") else sheet
	_fit()
