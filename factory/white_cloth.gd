extends MeshInstance2D

# Mesh coordinates and deformation adapted from haimian667, PR #4 (065593e7).

# All coordinates live on the original portrait plates. The ends turn into
# shadow at the edge of the head. The gaps are the two foreground hair locks.
const FRONT = 0
const JAPANESE = 1
const STRAIGHT = 2
const PRAYER = 3
const SUIT = 4
const SLEEVE = 5
# Top / bottom of the opaque cloth at 41 evenly spaced columns, without
# the end caps. Parameterizing by band width keeps the pleats legible when
# turning around the head. These correspond to white_cloth.png (2172 x 724).
const TOP = [18, 35, 55, 76, 99, 124, 149, 174, 197, 220, 241, 260, 276, 291, 303, 314, 323, 331, 338, 341, 342, 340, 337, 331, 322, 313, 302, 290, 275, 257, 237, 215, 191, 165, 140, 115, 91, 70, 50, 31, 17]
const BOTTOM = [703, 686, 668, 649, 629, 609, 588, 568, 547, 528, 509, 492, 475, 461, 448, 438, 429, 421, 415, 412, 410, 411, 416, 422, 431, 443, 456, 471, 488, 506, 525, 547, 569, 591, 611, 631, 649, 665, 679, 692, 703]
# Each point is [column, upper x, upper y, lower x, lower y, shade].
# The outside ends roll towards the nape. All paths run left to right.
const PATHS = [
	[
		[[1, 198, 318, 202, 336, .46], [3, 210, 319, 213, 348, .82], [6, 226, 325, 227, 356, .72]],
		[
			[7, 244, 335, 250, 369, .85],
			[9, 258, 345, 265, 373, 1],
			[12, 282, 359, 287, 378, 1],
			[16, 308, 371, 311, 383, 1],
			[20, 336, 377, 335, 387, 1],
			[24, 364, 375, 362, 388, 1],
			[28, 393, 367, 389, 391, 1],
			[31, 420, 361, 409, 388, 1],
			[34, 441, 354, 424, 380, .94],
			[37, 454, 350, 438, 373, .75],
			[39, 457, 352, 444, 368, .43]
		]
	],
	[
		[
			[12, 148, 378, 161, 407, .64],
			[15, 160, 391, 172, 413, .91],
			[20, 197, 406, 196, 422, 1],
			[24, 220, 403, 221, 424, 1],
			[29, 268, 389, 275, 425, 1],
			[33, 325, 360, 305, 412, .84]
		],
		[
			[34, 365, 346, 357, 390, .78],
			[36, 382, 338, 384, 377, .95],
			[38, 402, 330, 403, 362, .67],
			[40, 403, 334, 406, 355, .37]
		]
	],
	[
		[
			[13, 178, 370, 191, 397, .67],
			[17, 191, 383, 206, 408, .97],
			[20, 214, 391, 217, 413, 1],
			[24, 239, 389, 245, 415, 1],
			[29, 284, 378, 292, 419, 1],
			[32, 342, 367, 337, 417, .83]
		],
		[
			[33, 417, 362, 396, 414, .78],
			[35, 431, 359, 421, 411, .92],
			[38, 454, 357, 451, 398, .61],
			[40, 456, 365, 455, 391, .36]
		]
	],
	[
		[
			[14, 115, 373, 127, 399, .68],
			[18, 125, 386, 135, 410, .95],
			[20, 136, 393, 140, 416, 1],
			[24, 166, 400, 162, 424, 1],
			[28, 218, 398, 217, 435, 1],
			[32, 297, 381, 282, 433, .82]
		],
		[
			[33, 375, 388, 355, 442, .78],
			[36, 400, 386, 390, 437, .95],
			[38, 422, 386, 415, 427, .64],
			[40, 423, 390, 418, 420, .36]
		]
	],
	[
		[
			[14, 247, 643, 262, 681, .66],
			[18, 268, 654, 276, 686, .95],
			[20, 287, 656, 295, 684, 1],
			[24, 325, 634, 346, 676, 1],
			[29, 391, 572, 391, 654, .8]
		],
		[
			[30, 527, 496, 513, 581, .73],
			[35, 553, 472, 550, 552, .95],
			[38, 581, 458, 588, 525, .6],
			[40, 582, 465, 587, 509, .35]
		]
	],
	[
		[
			[0, 332, 399, 338, 433, .39],
			[2, 334, 394, 341, 443, .65],
			[6, 367, 409, 363, 465, .92],
			[10, 391, 423, 399, 484, .77]
		],
		[
			[11, 464, 459, 465, 517, .84],
			[15, 512, 487, 507, 530, 1],
			[18, 545, 501, 544, 527, 1],
			[20, 567, 507, 566, 526, 1],
			[23, 587, 491, 574, 520, .68]
		]
	]
]
const ORIGINS = [Vector2.ZERO, Vector2(224, 0), Vector2(224, 0), Vector2(224, 0), Vector2(70, 0), Vector2(381, -3)]
const Fabric = preload("res://factory/art/white_cloth.png")
static var bands = {}
var style := -1


static func _section(point):
	return Vector4(point[1], point[2], point[3], point[4])


static func band(style: int) -> ArrayMesh:
	if bands.has(style):
		return bands[style]
	var positions = PackedVector2Array()
	var uvs = PackedVector2Array()
	var colors = PackedColorArray()
	var indices = PackedInt32Array()
	const V = 6
	for run in PATHS[style]:
		var start = positions.size()
		for segment in run.size() - 1:
			var a = run[segment]
			var b = run[segment + 1]
			var before = _section(run[maxi(segment - 1, 0)])
			var after = _section(run[mini(segment + 2, run.size() - 1)])
			var p = _section(a)
			var q = _section(b)
			var steps = (b[0] - a[0]) * 2
			for i in range(0 if segment == 0 else 1, steps + 1):
				var t = i / float(steps)
				var col = lerpf(a[0], b[0], t)
				var curve = p.cubic_interpolate(q, before, after, t)
				var shade = lerpf(a[5], b[5], t)
				var k = mini(39, floori(col))
				var upper = lerpf(TOP[k], TOP[k + 1], col - k)
				var lower = lerpf(BOTTOM[k], BOTTOM[k + 1], col - k)
				# Preserve the alpha edge at all scales, even after mip filtering.
				var pad = 12. / (lower - upper)
				var edge = positions.size()
				for j in V + 1:
					var v = lerpf(-pad, 1. + pad, j / float(V))
					positions.append(
						ORIGINS[style] + Vector2(lerpf(curve.x, curve.z, v), lerpf(curve.y, curve.w, v))
					)
					uvs.append(Vector2(.02 + .024 * col, lerpf(upper, lower, v) / 724.))
					colors.append(Color(shade, .98 * shade + .02, .79 * shade + .21))
					if edge > start and j > 0:
						var n = edge + j
						indices.append_array(PackedInt32Array([n - V - 2, n - V - 1, n, n - V - 2, n, n - 1]))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var cutout = ArrayMesh.new()
	cutout.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	bands[style] = cutout
	return cutout


# The animated sleeve plate stores displacements by vertex number. Sample
# its head grid at each cloth vertex instead of advancing another animation.
const SLEEVE_SHADER = """shader_type canvas_item;
render_mode unshaded;
uniform sampler2D poses : filter_nearest, repeat_disable;
uniform float motion_frame;
uniform vec2 travel;
uniform int vertex_count;
vec2 shift_at(ivec2 cell, int frame) {
	int k = cell.y * 20 + cell.x + vertex_count * frame;
	int width = textureSize(poses,0).x;
	return texelFetch(poses, ivec2(k % width, k / width),0).rg;
}
vec2 shift(vec2 p, int frame) {
	vec2 grid = p / vec2(83.78182,83.27710);
	ivec2 a = ivec2(floor(grid));
	vec2 f = fract(grid);
	vec2 top = mix(shift_at(a,frame),shift_at(a+ivec2(1,0),frame),f.x);
	vec2 bottom = mix(shift_at(a+ivec2(0,1),frame),shift_at(a+ivec2(1,1),frame),f.x);
	return mix(top,bottom,f.y);
}
void vertex() {
	vec2 v = mix(shift(VERTEX,int(floor(motion_frame))),shift(VERTEX,int(ceil(motion_frame))),fract(motion_frame));
	VERTEX += (v * 255.0 - vec2(128.0)) * travel / 127.0;
}
"""
static var sleeve_shader


func attach(source: MeshInstance2D, pose: int) -> void:
	show()
	if get_parent() == source and style == pose: return
	if get_parent():
		reparent(source, false)
	else:
		source.add_child(self)
	style = pose
	texture = Fabric
	texture_filter = source.texture_filter
	transform = Transform2D.IDENTITY
	mesh = band(style)
	material = null
	if style == SUIT:
		material = source.material
	elif style == SLEEVE:
		if not sleeve_shader:
			sleeve_shader = Shader.new()
			sleeve_shader.code = SLEEVE_SHADER
		var mat := ShaderMaterial.new()
		mat.shader = sleeve_shader
		for key in ["poses", "travel", "vertex_count", "motion_frame"]:
			mat.set_shader_parameter(key, source.material.get_shader_parameter(key))
		material = mat

func follow_head(eyes: Vector4, head: Vector2, pose: Vector4) -> void:
	var center := Vector2(eyes.x + eyes.z, eyes.y + eyes.w) * 0.5
	rotation = .013 * pose.x
	position = head + center - center.rotated(rotation)
