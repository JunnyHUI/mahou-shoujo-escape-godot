# Godot --headless --script art_source/import_reserved_accessories.gd -- <six ordered full portraits>
# For the three wand portraits, use -- --wands <plain> <strapped> <insert>.
extends SceneTree

const TARGET := "res://factory/art/reserve/"
const SOURCE := Vector2i(1472, 2432)
const ORIGIN := Vector2i(390, 0)
const CANVAS := Vector2i(662, 2410)
# Source-space contours only. Different expressions and equipment outside these
# regions must never replace the underlying portrait. Inner paths open the loops.
const LAYERS := [
	["铃铛乳环", Rect2i(544, 712, 384, 160), """
		M553 752 C554 735 575 718 597 723 C624 724 646 752 643 782
		C640 809 616 829 591 825 L590 834
		Q595 839 596 847 Q595 860 584 860 Q571 860 571 845
		Q574 836 583 832 L582 824 Q570 819 569 807
		Q553 791 557 766 Q552 759 553 752 Z
		M855 753 Q857 732 874 732 Q885 732 884 745
		C915 745 931 777 910 799 Q906 807 897 810 L897 825
		Q905 828 906.5 840 Q906 850 896 850 Q885 850 885 840
		Q884 830 892 825 L890 811 L878 805
		C853 806 828 784 855 753 Z"""],
	["铃铛项圈", Rect2i(652, 424, 128, 96), """
		M666.9 436 L670 433 Q672.4 436.4 673.9 441.5
		Q685 444.8 702.3 445.2 L704.4 444.2 Q725.3 444 750.8 436.7
		Q756 435.9 760.3 436.7 C763.8 441.4 765.2 446 764.4 453.5
		C762.5 462.6 749.2 465.5 734 467.8 L733 468.6 L729 468.5
		Q739.9 472.5 742 484.3 Q745.6 487.1 742.1 489.4
		C742.2 501.2 734.6 508.3 723 509 C713 509 707 503.6 704.1 495.4
		Q701.5 494 704 489.3 Q704.7 475.7 715.7 470.2 L704.7 470.4
		L703.3 469.4 Q682 469.6 669 462.5 Q667 461.4 667 458 Z"""],
	["布团胶带堵嘴", Rect2i(656, 334, 144, 96), """
		M667 351 L675 347 L677 341 Q721 355 788 361
		L789 372 Q788 393 779 409 L737 413 Q722 423 709 416
		Q684 410 664 400 Z"""],
	["X形胶带堵嘴", Rect2i(672, 332, 112, 96), """
		M699 343 L729.5 369.5 L763 354.5 L771 374.5 L749.5 386
		L769.5 405 Q764 413 751 417.5 L727 399.5 L690.5 411.5
		L681 392 L705 380.5 L684 361 Z"""],
	["口套", Rect2i(620, 4, 208, 432), """
		M747 16 Q757 16 770 17 C779 41 791 71 790 115
		Q788 165 763 266 L760 282 Q769 293 763 304
		L770 310 L776 313 Q793 337 805 369 Q811 370 810 382
		L814 382 Q809 397 798 404 Q785 411 773 414
		Q767 421 754 423 Q718 425 687 405 L698 423
		Q679 415 668 393 Q654 392 644 374 L636 369 L634 354
		L650 358 Q652 350 660 347 C674 327 702 303 716 293
		Q715 272 740 259 C754 197 763 142 765 104
		Q765 62 747 16 Z
		M738 282 Q744 280 755 285 Q761 290 755 297
		L748 305 L738 300 Q735 291 738 282 Z
		M734 308 Q740 313 751 312 L763 326 Q771 337 777 352
		Q735 355 693 341 Q713 323 734 308 Z
		M659 355 Q667 360 668 374 L668 384 Q662 388 660 380 Q657 365 659 355 Z
		M799 376 Q803 385 795 395 L788 401 Q794 378 799 376 Z"""],
	["开口器", Rect2i(624, 340, 200, 88), """
		M638 354 L652 357 Q662 344 674 355 Q679 358 678 363
		L708 369 Q718 358 736 364 Q749 365 751 378
		L780 384 Q788 370 799 379 L804 386 L811 386
		L804 402 L796 405 Q784 418 774 405 L749 400
		Q742 407 724 421 Q706 410 704 393 L677 387 Q665 397 655 385
		L643 381 Q638 373 638 354 Z
		M661 363 Q665 355 670 363 L670 379 Q665 385 662 377 Z
		M793 384 Q797 385 793 393 L788 402 Q782 405 785 396 Z"""],
]

# Keep the local pose, lighting and fabric from each source. The strap adds
# a horizontal band to the same vertical area, without replacing the whole leg.
const WAND_AREA := Rect2i(648, 1112, 160, 448)
const THIGH_AREA := Rect2i(464, 1176, 248, 120)
const FEATHER := 24
enum Patch { PLAIN, STRAPPED, INSERT }
var wand_patches := [
	["震动棒", WAND_AREA, Patch.PLAIN],
	["震动棒附皮带", WAND_AREA.merge(THIGH_AREA), Patch.STRAPPED],
	["插入式震动棒", Rect2i(616, 1080, 208, 208), Patch.INSERT],
]

func _coverage(area: Rect2i, x: int, y: int) -> float:
	var edge := mini(mini(x - area.position.x, area.end.x - 1 - x),
			mini(y - area.position.y, area.end.y - 1 - y))
	return smoothstep(1, FEATHER, edge)

func _local_patch(art: Image, crop: Rect2i, kind: Patch) -> Image:
	var center := crop if kind == Patch.INSERT else WAND_AREA
	var image := art.get_region(crop)
	image.convert(Image.FORMAT_RGBA8)
	for y in range(crop.position.y, crop.end.y):
		var strap := kind == Patch.STRAPPED and y >= THIGH_AREA.position.y and y < THIGH_AREA.end.y
		# The left leg changes contour at the buckle. Start at the ink edge
		# to leave the white background and loose hair outside this strip.
		var left := THIGH_AREA.position.x
		if strap:
			while left < 500 and art.get_pixel(left, y).r8 > 88:
				left += 1
		for x in range(crop.position.x, crop.end.x):
			var weight := _coverage(center, x, y)
			if kind != Patch.INSERT and y < 1161:
				# Omit the red vertical belt right up to the contact shadow.
				weight *= smoothstep(17, 35, absf(x - 724))
			if strap and x >= left:
				weight = maxf(weight, _coverage(THIGH_AREA, maxi(x, THIGH_AREA.position.x + FEATHER), y))
			if weight == 1.0: continue
			var color := art.get_pixel(x, y)
			color.a *= weight
			image.set_pixel(x - crop.position.x, y - crop.position.y, color if weight > 0 else Color.TRANSPARENT)
	return image

func _extract(art: Image, crop: Rect2i, path: String) -> Image:
	var bounds := "%d %d %d %d" % [crop.position.x, crop.position.y, crop.size.x, crop.size.y]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%s">' % [crop.size.x, crop.size.y, bounds]
	svg += '<path fill="white" fill-rule="evenodd" d="%s"/></svg>' % path
	var mask := Image.new()
	if mask.load_svg_from_string(svg, 4.0) != OK: return null
	# Supersample coverage only. Retain the original RGB, including transparent tape over skin.
	mask.shrink_x2()
	mask.shrink_x2()
	var layer := Image.create_empty(crop.size.x, crop.size.y, false, Image.FORMAT_RGBA8)
	for y in crop.size.y:
		for x in crop.size.x:
			var alpha := mask.get_pixel(x, y).a
			if alpha == 0.0: continue
			var color := art.get_pixel(crop.position.x+x, crop.position.y+y)
			color.a *= alpha
			layer.set_pixel(x, y, color)
	return layer

# Keep the source neck, hairline and contact shadows. Only the fabric below
# the strap changes between outfits. The contour protects the hardware.
func _collar_patch(art: Image, crop: Rect2i, leather: Image, pearl: bool) -> Image:
	var layer := art.get_region(crop)
	layer.convert(Image.FORMAT_RGBA8)
	var white: Image
	var dark: Image
	if pearl:
		white = Image.load_from_file(ProjectSettings.globalize_path("res://factory/art/pearl/hero_base.png"))
		dark = Image.load_from_file(ProjectSettings.globalize_path("res://factory/art/hero_base.png"))
		if not white or not dark: return null
	for y in crop.size.y:
		for x in crop.size.x:
			var pt := Vector2i(x,y)
			var src := pt + crop.position
			var color := layer.get_pixelv(pt)
			var mask := leather.get_pixelv(pt).a
			var fade := smoothstep(0, 10, mini(x, crop.size.x-1-x)) * smoothstep(0, 9, y) * smoothstep(0, 10, crop.size.y-1-y)
			# Taper away from the chin and nearby hair strands.
			fade *= smoothstep(421, 437, src.y - maxf(0, 12 - absf(src.x-715)*0.35))
			if src.y > 466:
				fade *= 1.0 - smoothstep(28, 42, absf(src.x-723) - maxf(0, 490-src.y)*1.3)
			# The original hair continues down to the strap's lower left corner.
			# Keep its ink edge instead of exposing the higher bare neckline.
			if pearl and src.x < 667:
				var rim := 460.0 + maxf(0, 661-src.x)*0.5
				fade *= 1.0 - smoothstep(rim, rim+2.5, src.y)
			elif pearl and mask < 1.0 and src.y >= 452 and color.b < color.r + 0.075 and color.r < 0.6:
				var pos := src - ORIGIN
				var cloth := white.get_pixelv(pos)
				var base := dark.get_pixelv(pos)
				var shade := clampf((color.g + 0.03) / (base.g + 0.03), 0.62, 1.0)
				color = (cloth * shade).lerp(color, mask)
			color.a = maxf(mask, fade)
			layer.set_pixelv(pt, color)
	return layer

func _pad_edges(layer: Image) -> Image:
	# Pad only fully transparent pixels for the portrait's mipmapped sampler.
	var padded := layer.duplicate() as Image
	padded.fix_alpha_edges()
	padded.blit_rect_mask(layer, layer, Rect2i(Vector2i.ZERO, layer.get_size()), Vector2i.ZERO)
	return padded

func _save(layer: Image, label: String, crop: Rect2i) -> Error:
	var path := TARGET + label
	var result := layer.save_png(path + ".png")
	if result != OK: return result
	# Only the external path is needed. The editor imports the PNG on its next scan.
	var texture := ImageTexture.create_from_image(layer)
	texture.take_over_path(path + ".png")
	var frame := AtlasTexture.new()
	frame.resource_name = label
	frame.atlas = texture
	frame.region = Rect2i(Vector2i.ZERO, crop.size)
	frame.margin = Rect2i(crop.position - ORIGIN, CANVAS - crop.size)
	frame.filter_clip = true
	return ResourceSaver.save(frame, path + ".tres")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var wands := not args.is_empty() and args[0] == "--wands"
	var layers := wand_patches if wands else LAYERS
	if wands:
		args = args.slice(1)
	if args.size() != layers.size():
		printerr("Expected ", layers.size(), " ordered 1472 x 2432 originals.")
		quit(1)
		return
	var images: Array[Image] = []
	var pearl_collar: Image
	for i in layers.size():
		var art := Image.load_from_file(args[i])
		var entry: Array = layers[i]
		if not art or art.get_size() != SOURCE:
			printerr("Invalid source dimensions for ", entry[0])
			quit(1)
			return
		var layer := _local_patch(art, entry[1], entry[2]) if wands else _extract(art, entry[1], entry[2])
		if not layer or not layer.get_used_rect().has_area():
			printerr("Invalid coverage for ", entry[0])
			quit(1)
			return
		if entry[0] == "铃铛项圈":
			pearl_collar = _collar_patch(art, entry[1], layer, true)
			if not pearl_collar:
				quit(1)
				return
			layer = _collar_patch(art, entry[1], layer, false)
		images.append(_pad_edges(layer))
	if pearl_collar:
		var dir := TARGET + "pearl/"
		if DirAccess.make_dir_recursive_absolute(dir) != OK or _pad_edges(pearl_collar).save_png(dir + "铃铛项圈.png") != OK:
			printerr("Cannot write pearl collar")
			quit(1)
			return
	for i in layers.size():
		var entry: Array = layers[i]
		var result := _save(images[i], entry[0], entry[1])
		if result != OK:
			printerr("Cannot write ", entry[0], ": ", error_string(result))
			quit(1)
			return
		print(entry[0], " ", images[i].get_used_rect())
	quit()
