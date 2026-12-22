# Run with --headless --script art_source/import_chastity_belt.gd -- <original 1472x2432 PNG>.
extends SceneTree

const OUTPUT := "res://factory/art/portrait_chastity_belt.png"
const CROP := Rect2i(508, 933, 432, 256)
# Coverage only, in the source portrait's coordinates. The two sides are asymmetric.
const MATTE := """<svg xmlns="http://www.w3.org/2000/svg" width="432" height="256" viewBox="508 933 432 256">
<path fill="white" d="M537 954 Q540 953 543 955
 C562 969 579 980 600 989
 Q636 1005 676 1013
 Q724 1022 784 1015
 Q825 1010 860 997
 C878 990 892 984 897 965
 Q899 959 903 956 L910 951
 Q913 962 916 975 Q920 983 918 989
 C911 1004 896 1019 876 1031
 Q848 1044 818 1051 Q798 1055 780 1056
 L777 1059 Q765 1062 760 1069
 C755 1077 758 1087 754 1101
 Q752 1112 755 1125
 C760 1144 750 1162 733 1169
 L724 1169 L717 1170 Q705 1170 697 1160
 C684 1145 697 1124 699 1110
 Q701 1094 697 1071
 L683 1057 Q641 1051 610 1040
 Q559 1022 535 996 Q529 989 527.5 977
 Q532 963 537 954 Z"/>
</svg>"""

func _initialize() -> void:
	var paths := OS.get_cmdline_user_args()
	var art := Image.load_from_file(paths[0]) if paths.size() == 1 else null
	if not art or art.get_size() != Vector2i(1472, 2432):
		printerr("Expected the full 1472 x 2432 chastity belt reference.")
		quit(1)
		return
	var matte := Image.new()
	if matte.load_svg_from_string(MATTE) != OK or matte.get_size() != CROP.size:
		quit(1)
		return
	# Match hero_base's (390, 0) crop through the AtlasTexture margin. Never resample RGB.
	var atlas := Image.create_empty(CROP.size.x, CROP.size.y, false, Image.FORMAT_RGBA8)
	for y in CROP.size.y:
		for x in CROP.size.x:
			var alpha := matte.get_pixel(x, y).a
			if alpha == 0.0: continue
			var color := art.get_pixel(CROP.position.x + x, CROP.position.y + y)
			color.a = alpha
			atlas.set_pixel(x, y, color)
	# Pad transparent texels for mipmaps without recoloring the low-alpha edge.
	var padded := atlas.duplicate() as Image
	padded.fix_alpha_edges()
	padded.blit_rect_mask(atlas, atlas, Rect2i(Vector2i.ZERO, CROP.size), Vector2i.ZERO)
	quit(padded.save_png(OUTPUT))
