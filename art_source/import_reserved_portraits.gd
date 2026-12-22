# Godot --headless --script art_source/import_reserved_portraits.gd -- <sleeve> <beads> <hook>
# Godot --headless --script art_source/import_reserved_portraits.gd -- --jacket <front>
# Godot --headless --script art_source/import_reserved_portraits.gd -- --suit2 <full-length>
extends SceneTree

# Bake both colourways with bake_pearl.gd -- 拉珠 after importing this master.
const BEAD_MASTER := "res://art_source/beads_base.png"
const TARGET := "res://factory/art/reserve/"
# Source pixels, bottom exclusive. Keep the registration of each vertical cut.
const PLATES := [
	["背祷式单手套", Vector2i(2152, 3224), Rect2i(244, 0, 1680, 3224),
		[Rect2i(740, 100, 370, 80), Rect2i(620, 156, 590, 600), Rect2i(700, 1080, 690, 960)]],
	["拉珠", Vector2i(1536, 2304), Rect2i(361, 1128, 799, 740),
		[Rect2i(550, 1200, 410, 600), Rect2i(705, 1798, 150, 58)]],
	["肛勾", Vector2i(1024, 1536), Rect2i(112, 472, 728, 820),
		[Rect2i(410, 500, 300, 742)]],
]
# Match UpperRope.front_frame's 408..936 replacement band with eight padding rows.
const JACKET := ["拘束衣", Vector2i(1472, 2432), Rect2i(390, 400, 662, 544),
	[Rect2i(547, 425, 350, 91), Rect2i(518, 499, 400, 42),
	 Rect2i(501, 525, 423, 140), Rect2i(534, 665, 382, 136), Rect2i(553, 801, 342, 100)]]
# Standalone portrait. Keep the shoe and hair tips, and leave the gap between the legs open.
const SUIT_2 := ["全身乳胶拘束衣2型", Vector2i(1536, 2304), Rect2i(380, 0, 696, 2304),
	[Rect2i(675, 59, 168, 95), Rect2i(627, 140, 271, 237),
	 Rect2i(627, 370, 183, 105), Rect2i(810, 366, 38, 70),
	 Rect2i(588, 462, 330, 17), Rect2i(575, 470, 343, 26), Rect2i(572, 489, 343, 77),
	 Rect2i(595, 566, 380, 62), Rect2i(614, 628, 384, 86),
	 Rect2i(640, 714, 280, 160), Rect2i(622, 874, 290, 155),
	 Rect2i(593, 934, 144, 264), Rect2i(794, 1029, 135, 205),
	 Rect2i(618, 1198, 200, 97), Rect2i(680, 1234, 159, 407),
	 Rect2i(740, 1930, 41, 74), Rect2i(709, 2017, 103, 85),
	 Rect2i(754, 2156, 35, 67)]]
# The paper is darker around the crown and the shoes. Key by source row.
const SUIT_2_PAPER := {0: 232, 225: 225, 454: 239, 1390: 236, 1910: 226, 2140: 209, 2165: 226}

# Only key paper near the silhouette, including the small gaps between strands.
# Protect the white ribbon, metal and other highlights inside the subject.
func _cutout(source: Image, crop: Rect2i, highlights: Array, paper_levels: Dictionary = {}) -> Image:
	var image := source.get_region(crop)
	image.convert(Image.FORMAT_RGBA8)
	var pixels := image.get_data()
	var w := crop.size.x
	var h := crop.size.y
	var tones := PackedByteArray()
	tones.resize(w * h)
	for i in tones.size():
		var j := 4 * i
		tones[i] = mini(pixels[j], mini(pixels[j + 1], pixels[j + 2]))
	for rect: Rect2i in highlights:
		var start := rect.position - crop.position
		for y in range(start.y, start.y + rect.size.y):
			for x in range(start.x, start.x + rect.size.x):
				tones[y * w + x] = 0
	var white := 248
	for y in h:
		# The uncropped source has a paper shadow along the last few rows.
		var bottom := crop.end.y == source.get_height() and y >= h - 12
		white = 224 if bottom else paper_levels.get(crop.position.y + y, white)
		for x in w:
			var i := y * w + x
			var tone := tones[i]
			if tone < 40 or (bottom and tone <= 150): continue
			var j := i * 4
			if tone >= white - 2:
				pixels.encode_u32(j, 0)
				continue
			var ink := 104 if bottom else tone
			var paper := 254 if bottom else tone
			for v in range(maxi(0, y - 2), mini(h, y + 3)):
				for u in range(maxi(0, x - 2), mini(w, x + 3)):
					var sample := tones[v * w + u]
					ink = mini(ink, sample)
					paper = maxi(paper, sample)
			# Thin gaps can contain only shadowed paper, with no fully lit sample.
			if not paper_levels.is_empty() and tone > 216 and paper < white - 4:
				ink = white - 23
				paper = white
			if ink > white - 14:
				pixels.encode_u32(j, 0)
			elif paper >= white - 4 and tone > ink:
				# Remove the white matte from fractional coverage before mip generation.
				var alpha := float(white - tone) / (white - mini(ink, white - 23))
				pixels[j + 3] = roundi(255.0 * alpha)
				for c in 3:
					pixels[j + c] = clampi(roundi(254.0 - (254.0 - pixels[j + c]) / alpha), 0, 255)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, pixels)

func _join_jacket(image: Image) -> void:
	# Keep the neutral chin and waist, including the mip padding, free of reference gear.
	var base: Image = load("res://factory/art/hero_base.png").get_image()
	for row in image.get_height():
		var y: int = row + JACKET[2].position.y
		var vertical := smoothstep(425, 435, y) * (1.0 - smoothstep(904, 928, y))
		if vertical == 1.0 and y < 760: continue
		# Below the sleeves return the outer strands to the base before the waist seam.
		var inset := smoothstep(760, 870, y)
		for x in image.get_width():
			var edge := minf(x - lerpf(52, 144, inset), lerpf(600, 534, inset) - x)
			var weight := vertical * lerpf(1.0, smoothstep(0, 14, edge), smoothstep(760, 808, y))
			if weight == 1.0: continue
			var original := base.get_pixel(x, y)
			if weight == 0.0:
				image.set_pixel(x, row, original)
				continue
			var jacket := image.get_pixel(x, row)
			var alpha := lerpf(original.a, jacket.a, weight)
			if alpha > 0.0:
				var color := original.lerp(jacket, jacket.a * weight / alpha)
				color.a = alpha
				image.set_pixel(x, row, color)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := args[0] if not args.is_empty() else ""
	var plates := PLATES
	if mode in ["--jacket", "--suit2"]:
		plates = [JACKET] if mode == "--jacket" else [SUIT_2]
		args = args.slice(1)
	if args.size() != plates.size():
		printerr("Expected sleeve, beads, hook PNGs, --jacket <front> or --suit2 <full-length>.")
		quit(1)
		return
	var sources: Array[Image] = []
	for i in plates.size():
		var source := Image.load_from_file(args[i])
		if not source or source.get_size() != plates[i][1]:
			printerr("Invalid source dimensions for ", plates[i][0])
			quit(1)
			return
		sources.append(source)
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET)) != OK:
		quit(1)
		return
	for i in plates.size():
		var plate: Array = plates[i]
		var image := _cutout(sources[i], plate[2], plate[3], SUIT_2_PAPER if mode == "--suit2" else {})
		if mode == "--jacket": _join_jacket(image)
		var path: String = BEAD_MASTER if plate[0] == "拉珠" else TARGET + plate[0] + ".png"
		if image.save_png(path) != OK:
			printerr("Cannot save ", path)
			quit(1)
			return
		print(path, " ", image.get_size(), " occupied ", image.get_used_rect())
	quit()
