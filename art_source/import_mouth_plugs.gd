# Import the two registered full-size references with --headless --script <file> -- <first> <second>.
extends SceneTree

const SOURCE := Vector2i(1472, 2432)
const CROP := Rect2i(624, 328, 208, 104)
const ATLAS := "res://factory/art/portrait_mouth_plug.png"
const SHIFT := 8.0
# The tilted rectangle's diagonals meet at the registered mouth opening.
const CENTER := Vector2(726, 383)
const ACROSS := Vector2(38.25, 6)
const DOWN := Vector2(-2.5, 14.75)
# The second reference's outer rim sits one pixel lower.
const LIFT := [3.0, 4.0]
const STUD_RADIUS := 6.5
const STUDS := [
	[Vector2(691.5,356), CENTER - ACROSS - DOWN],
	[Vector2(783,370), CENTER + ACROSS - DOWN],
	[Vector2(688,388.5), CENTER - ACROSS + DOWN],
	[Vector2(773,401), CENTER + ACROSS + DOWN],
]
# Panel perimeter in portrait coordinates (x, y) and corresponding reference
# samples (u, v). The strap tips stay on the cheeks, the seams follow the plate.
const OUTLINE := [
	Vector4(633,337, 633,337), Vector4(655,341.32, 655,341.32),
	Vector4(667,346, 670,345), Vector4(680,348, 683,346.5),
	Vector4(698,348.8, 707,347.5), Vector4(720,345.3, 728,345.6),
	Vector4(732,345, 741,345.6), Vector4(743.5,349.1, 752,349),
	Vector4(763.5,358.3, 772,356.4), Vector4(781,362.2, 790,360.5),
	Vector4(794,362.8, 802,362.4), Vector4(812,363, 812,363),
	Vector4(823,365, 823,365), Vector4(816,376, 816,376),
	Vector4(788,374.53, 797,375), Vector4(780.5,394.8, 788,394.8),
	Vector4(798,393.6, 798,393.6), Vector4(808,390.5, 808,390.5),
	Vector4(800,400, 800,400), Vector4(792,406.5, 792,406.5),
	Vector4(775,410, 783,407), Vector4(773,412.6, 778,408),
	Vector4(758,418.2, 757,415), Vector4(740.5,420, 737.75,418.6),
	Vector4(727,422, 725,420.8), Vector4(720,422.4, 717,422),
	Vector4(713,420, 708.5,417.5), Vector4(701,414, 702.25,412),
	Vector4(685,407.2, 692,404.5), Vector4(672,398, 678,393.5),
	Vector4(670.6,394, 674,390), Vector4(645,378, 645,378),
	Vector4(639,365, 639,365), Vector4(653,371, 653,371),
	Vector4(670.5,377, 672,376.4), Vector4(669,358, 670,357),
	Vector4(650,353.5, 650,353.5), Vector4(634,349.5, 634,349.5)
]

# Precompute inverse triangle maps for the leather only. Hold the entire
# opening still, including the lower tip of the second variant.
func _leather_maps(boundary: PackedVector2Array) -> Array[Transform2D]:
	var maps: Array[Transform2D] = []
	var indices := Geometry2D.triangulate_delaunay(boundary)
	for i in range(0, indices.size(), 3):
		var a := boundary[indices[i]]
		var b := boundary[indices[i+1]]
		var c := boundary[indices[i+2]]
		var src_a: Vector4 = OUTLINE[indices[i]]
		var src_b: Vector4 = OUTLINE[indices[i+1]] - src_a
		var src_c: Vector4 = OUTLINE[indices[i+2]] - src_a
		maps.append(Transform2D(b - a, c - a, a).affine_inverse())
		maps.append(Transform2D(Vector2(src_b.z, src_b.w), Vector2(src_c.z, src_c.w), Vector2(src_a.z, src_a.w)))
	return maps

func _leather_uv(p: Vector2, maps: Array[Transform2D]) -> Vector2:
	if p.x < 645 or p.x >= 812: return p
	var weight := smoothstep(32, 39, p.distance_to(CENTER))
	if weight == 0: return p
	for stud in STUDS:
		if p.distance_to(stud[1]) <= STUD_RADIUS: return p
	for i in range(0, maps.size(), 2):
		var uv := maps[i] * p
		if uv.x >= -0.0001 and uv.y >= -0.0001 and uv.x + uv.y <= 1.0001:
			return p.lerp(maps[i+1] * uv, weight)
	return p

# Move both openings as rigid units and taper into the existing chin seam.
func _offset(x: float, y: float, lift: float) -> Vector2:
	var dy := y - clampf(y, CENTER.y, CENTER.y + 2.0)
	var span := sqrt(maxf(0.0, 29.0 * 29.0 - dy * dy))
	var taper := smoothstep(409, 418, y)
	var left := lerpf(694, 712, taper)
	var right := lerpf(765, 739, taper)
	var weight := smoothstep(left, CENTER.x - span, x) * (1.0 - smoothstep(CENTER.x + span, right, x))
	var opening := weight * smoothstep(347, 354, y) * (1.0 - smoothstep(413, 419, y))
	# Follow the tilted face axis below the rim, fading out before the side fasteners.
	var hem := SHIFT * smoothstep(403, 417, y) * smoothstep(692, 717, x) * (1.0 - smoothstep(717, 774, x))
	return Vector2(maxf(SHIFT * opening, hem), lift * opening)

# Keep the original metal highlights. Sample nearby leather on the same side
# of the panel beneath each old mounting point before placing the four studs.
func _panel(art: Image) -> Image:
	var panel := art.duplicate() as Image
	for stud in STUDS:
		var source: Vector2 = stud[0]
		var step := Vector2i(0, 14 if source.y < CENTER.y else -14)
		for y in range(-9, 10):
			for x in range(-9, 10):
				var p := Vector2i(source) + Vector2i(x, y)
				var distance := (Vector2(p) + Vector2(0.5,0.5)).distance_to(source)
				var mix := 1.0 - smoothstep(STUD_RADIUS, 8.5, distance)
				panel.set_pixelv(p, art.get_pixelv(p).lerp(art.get_pixelv(p + step), mix))
	return panel

# Extend only the leather at the four ends, avoiding the reference's loose hair
# and bright edge pixels.
func _sample(art: Image, x: float, y: float, lift: float) -> Color:
	var u := float(x)
	var v := float(y)
	if x < 655 and y < 358:
		u += (655 - x) * 0.60
		v += (u - x) * 0.21
	elif x < 670 and y >= 358:
		u += (670 - x) * 0.71
		v += (u - x) * lerpf(0.33, 0.51, smoothstep(0, 12, y - 365 - (x - 639) * 0.36))
	elif x > 804 and y < 383:
		u -= (x - 804) * 0.62
		v += (u - x) * lerpf(0.18, 0.02, smoothstep(365, 376, y))
	elif x > 786 and y >= 383:
		u -= (x - 786) * 0.48
		var edge := 395.0 - 0.13 * (x - 788) - 0.18 * maxf(0, x - 798)
		v += (396.6 - edge) * smoothstep(786, 790, x) * (1.0 - smoothstep(edge, 407, y))
	else:
		var offset := _offset(x + 0.5, y + 0.5, lift)
		u += offset.x
		v += offset.y
	var top := art.get_pixel(floori(u), floori(v)).lerp(art.get_pixel(ceili(u), floori(v)), u - floorf(u))
	var bottom := art.get_pixel(floori(u), ceili(v)).lerp(art.get_pixel(ceili(u), ceili(v)), u - floorf(u))
	return top.lerp(bottom, v - floorf(v))

func _initialize() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths.size() != 2:
		printerr("Expected two mouth plug reference paths.")
		quit(1)
		return
	var atlas := Image.create_empty(512, 160, false, Image.FORMAT_RGBA8)
	var boundary := PackedVector2Array()
	for point in OUTLINE:
		boundary.append(Vector2(point.x, point.y))
	var maps := _leather_maps(boundary)
	for index in 2:
		var art := Image.load_from_file(paths[index])
		if not art or art.get_size() != SOURCE:
			printerr("Expected 1472 x 2432 reference: ", paths[index])
			quit(1)
			return
		var origin := Vector2i(24 + index * 256, 28)
		var panel := _panel(art)
		for y in range(CROP.position.y, CROP.end.y):
			for x in range(CROP.position.x, CROP.end.x):
				var coverage := 0
				for sy in 4:
					for sx in 4:
						if Geometry2D.is_point_in_polygon(Vector2(x + (sx + 0.5)/4, y + (sy + 0.5)/4), boundary):
							coverage += 1
				if coverage == 0: continue
				var uv := _leather_uv(Vector2(x + 0.5, y + 0.5), maps) - Vector2(0.5, 0.5)
				var color := _sample(panel, uv.x, uv.y, LIFT[index])
				for stud in STUDS:
					var dest: Vector2 = stud[1]
					var distance := Vector2(x + 0.5, y + 0.5).distance_to(dest)
					if distance > 8.0: continue
					var p := Vector2i(x,y) + Vector2i((stud[0] - dest).round())
					color = color.lerp(art.get_pixelv(p), 1.0 - smoothstep(STUD_RADIUS, 8, distance))
				color.a = coverage / 16.0
				atlas.set_pixelv(origin + Vector2i(x, y) - CROP.position, color)
	quit(atlas.save_png(ATLAS))
