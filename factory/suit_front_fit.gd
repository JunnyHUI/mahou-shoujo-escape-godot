extends RefCounted

const StandingLayer := preload("res://factory/standing_layer.gd")

# Front type I only. Rows in the 662 x 2410 painting: y, width ratio, dx at x=331, dy.
# Calibrated against the inner outfit, excluding loose hair from the waist contour.
const Profile := [
	Vector4(378, 1, 0, 0),
	Vector4(435, 1, 0, 0),
	Vector4(492, 0.99, 0.09, 0),
	Vector4(558, 0.962, 1.84, 0),
	Vector4(619, 0.957, -4.11, 1.5),
	Vector4(695, 0.95, -10.04, 7.49),
	Vector4(760, 0.949, -10.78, 11.99),
	Vector4(817, 0.954, -10.83, 13.49),
	Vector4(862, 0.973, -10.25, 7.49),
	Vector4(908, 0.99, -8.9, 0),
	Vector4(979, 1.01, -8.33, -3),
	Vector4(1031, 0.991, -9.66, -3),
	Vector4(1081, 0.979, -8.8, -4.5),
	Vector4(1142, 0.958, -7.87, -3),
	Vector4(1220, 0.929, -8.35, 0),
	Vector4(1301, 0.916, -7.79, 0),
	Vector4(1349, 0.916, -7.19, 0),
	Vector4(1421, 0.89, -5.4, 0),
	Vector4(1493, 0.905, -4.8, 0),
	Vector4(1565, 0.928, -3.45, 0),
	Vector4(1601, 0.937, -3.67, 0),
	Vector4(1673, 0.891, -5.35, 0),
	Vector4(1709, 0.88, -4.77, 0),
	Vector4(1781, 0.892, -6.22, 0),
	Vector4(1852, 0.873, -4.08, 0),
	Vector4(1924, 0.877, -6.85, 0.16),
	Vector4(1960, 0.852, -6.74, 0.93),
	Vector4(2008, 0.796, -7.49, 2.7),
	Vector4(2044, 0.759, -9.88, 4.23),
	Vector4(2092, 0.789, -13.89, 6.34),
	Vector4(2140, 0.752, -14.54, 8.06),
	Vector4(2188, 0.785, -17.3, 8.95),
	Vector4(2260, 0.765, -16.83, 8.99),
	Vector4(2332, 0.786, -18.19, 8.99),
	Vector4(2410, 0.786, -18.19, 8.99),
]

static var _mesh: ArrayMesh

static func _row(y: float) -> Vector4:
	var j := 1
	while j < Profile.size() - 3 and Profile[j + 1].x < y:
		j += 1
	var prev: Vector4 = Profile[j - 1]
	var a: Vector4 = Profile[j]
	var b: Vector4 = Profile[j + 1]
	var next: Vector4 = Profile[j + 2]
	var span := b.x - a.x
	var t := clampf((y - a.x) / span, 0.0, 1.0)
	var outgoing := (b - prev) / (b.x - prev.x)
	var incoming := (next - a) / (next.x - a.x)
	return a.lerp(b, smoothstep(0.0, 1.0, t)) + span * t * (1.0 - t) * (outgoing * (1.0 - t) - incoming * t)

static func _fit(p: Vector2, row: Vector4) -> Vector2:
	var x := p.x - StandingLayer.CANVAS.x * 0.5
	var weight := 1.0 - smoothstep(238.0, 327.0, absf(x))
	return p + weight * Vector2(x * (row.y - 1.0) + row.z, row.w)

static func point(p: Vector2) -> Vector2:
	return _fit(p, _row(p.y))

# The two colors share UVs. Reuse one fitted mesh before the idle and gaze deformations.
static func mesh(art: Texture2D) -> ArrayMesh:
	if _mesh: return _mesh
	var arrays := StandingLayer._build(art).surface_get_arrays(0)
	var vertices: PackedVector2Array = arrays[Mesh.ARRAY_VERTEX]
	var last_y := -1.0
	var row := Vector4.ZERO
	for i in vertices.size():
		var p := vertices[i]
		if p.y < Profile[1].x: continue
		if p.y != last_y:
			row = _row(p.y)
			last_y = p.y
		vertices[i] = _fit(p, row)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh
