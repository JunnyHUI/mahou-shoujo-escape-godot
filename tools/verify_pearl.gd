extends "res://tools/verify_touch.gd"

const Options := preload("res://factory/display_options.gd")
const Art := preload("res://factory/portrait_panel.gd")
const Marker := preload("res://player/marker.gd")

func check_sheet(tex: Texture2D, white: bool) -> void:
	check(tex.resource_path.begins_with(Options.PEARL_DIR) == white, tex.resource_path)

func check_motion() -> void:
	var original := "res://factory/art/qte/"
	for entry in [
		["fall_atlas.webp", Vector2i(860,760), Vector2i(859,828)],
		["armbinder_atlas.webp", Vector2i(752,1128), Vector2i(657,1885)],
		["armbinder_leather.png", Vector2i(133,126), Vector2i(22,109)],
		["leg_atlas.webp", Vector2i(1175,588), Vector2i(1294,836)],
		# The ring opening and the narrow fold above the strap expose fabric.
		["recline_atlas.webp", Vector2i(680,292), Vector2i(820,388)],
		["recline_atlas.webp", Vector2i(636,295), Vector2i(635,289)],
		["recline_atlas.webp", Vector2i(680,292), Vector2i(675,285)],
		["raised_feet.png", Vector2i(802,1282), Vector2i(802,1609)]
	]:
		var src: Image = load(original + entry[0]).get_image()
		var alt := Options.fabric(original + entry[0]).get_image()
		check(alt.get_size() == src.get_size(), entry[0] + " registration")
		var trim: Vector2i = entry[1]
		var cloth: Vector2i = entry[2]
		check(absf(alt.get_pixelv(trim).g - src.get_pixelv(trim).g) < .06, entry[0] + " equipment colour")
		check(alt.get_pixelv(cloth).g > src.get_pixelv(cloth).g + .16, entry[0] + " fabric colour")

func check_footwear() -> void:
	for entry in [
		["toe_cuffs", Vector2i(272,41), [Vector2i(312,55),Vector2i(344,51)]],
		["ankle_cuffs", Vector2i(286,703), [Vector2i(317,1814),Vector2i(327,1639)]],
		["ankle_cuffs_navy", Vector2i(286,703), [Vector2i(317,1814),Vector2i(327,1639)]],
		["ankle_shackles", Vector2i(278,214), [Vector2i(368,157),Vector2i(247,178),Vector2i(326,1168)]],
		["high_heels", Vector2i(291,203), [Vector2i(266,121),Vector2i(316,638),Vector2i(326,1312)]],
		["high_heels_navy", Vector2i(291,203), [Vector2i(266,121),Vector2i(316,638),Vector2i(326,1312)]],
		["rope_legs", Vector2i(302,1684), [Vector2i(313,1678),Vector2i(975,1678),Vector2i(1637,1678)]]
	]:
		var path: String = "res://factory/art/portrait_" + entry[0] + ".png"
		var original: Image = load(path).get_image()
		var plate := Options.fabric(path).get_image()
		check(plate.get_size() == original.get_size(), entry[0] + " registration")
		check(plate.get_pixelv(entry[1]).g > original.get_pixelv(entry[1]).g + .25, entry[0] + " stocking")
		for point: Vector2i in entry[2]:
			check(plate.get_pixelv(point) == original.get_pixelv(point), entry[0] + " hardware " + str(point))
		if entry[0].begins_with("high_heels"):
			for point in [Vector2i(528,156),Vector2i(293,932),Vector2i(412,915)]:
				var glint := plate.get_pixelv(point)
				check(glint.a == 1.0 and glint.g > .75, entry[0] + " opaque glint " + str(point))
			check(plate.get_pixel(401,180).a == 0.0, entry[0] + " gap remains clear")
		if entry[0] == "ankle_shackles":
			var base := Options.fabric(Art.BaseArt.resource_path).get_image()
			for band in [640,960]:
				check(plate.get_pixel(269,band+17) == base.get_pixel(269,1905), "closed shackle shin seam")

func check_reserve() -> void:
	var dir := "res://factory/art/reserve/"
	if not preload("res://factory/build_mode.gd").allows_tools():
		check(not ResourceLoader.exists(dir+"pearl/拘束衣.png"), "reserve art stays out of public exports")
		return
	for asset in ["铃铛项圈","拘束衣","震动棒","插入式震动棒","震动棒附皮带","背祷式单手套","肛勾","拉珠"]:
		var path: String = dir + asset + ".png"
		var white := Options.fabric(path)
		check(white.resource_path == dir+"pearl/"+asset+".png", asset+" reserve path")
		check(white.get_size() == load(path).get_size(), asset+" reserve alignment")
	var beads := Options.fabric(dir+"拉珠.png").get_image()
	var source: Image = load(dir+"拉珠.png").get_image()
	for point in [Vector2i(294,430),Vector2i(489,430),Vector2i(339,592),Vector2i(404,672)]:
		check(beads.get_pixelv(point).g > source.get_pixelv(point).g + .23, "reserve fabric edge " + str(point))
	for point in [Vector2i(405,394),Vector2i(402,504),Vector2i(403,603)]:
		for plate in [source,beads]:
			var tint: Color = plate.get_pixelv(point)
			check(tint.r > tint.b and tint.b > tint.g + .08 and tint.r > .69 and tint.a == 1.0, "pink crystal " + str(point))
	check(beads.get_pixel(402,504).g > source.get_pixel(402,504).g + .12, "crystal picks up backing")
	for point in [Vector2i(404,451),Vector2i(402,561),Vector2i(404,637),Vector2i(379,679),Vector2i(549,611),Vector2i(315,561)]:
		check(beads.get_pixelv(point) == source.get_pixelv(point), "reserve protected area " + str(point))
	var bell := Options.fabric(dir+"铃铛项圈.png").get_image()
	var dark_bell: Image = load(dir+"铃铛项圈.png").get_image()
	for pt in [Vector2i(16,10), Vector2i(12,33), Vector2i(13,36), Vector2i(68,33), Vector2i(71,64)]:
		check(bell.get_pixelv(pt) == dark_bell.get_pixelv(pt) and bell.get_pixelv(pt).a > 0.9, "collar contour and hardware " + str(pt))
	check(bell.get_pixel(41,49).g > dark_bell.get_pixel(41,49).g + .2, "collar contact shadow on white cloth")
	for asset in ["开口器","全身乳胶拘束衣2型"]:
		var path: String = dir + asset + ".png"
		check(Options.fabric_path(path) == path, asset+" retains material")

func check_collar(view: Art) -> void:
	var actor := preload("res://player/player.tscn").instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(actor)
	var body: Art.Body = actor.body
	body.equip_binding(&"neck",State.Binding.Kind.COLLAR)
	body.equip_binding(&"eyes",State.Binding.Kind.BLINDFOLD)
	view.show_equipment(body)
	var neck := body.binding_at(&"neck")
	check(view.collar.visible and view.blindfold.visible and view.collar.get_index() > view.blindfold.get_index(), "collar above ordinary layers")
	for kind in [State.Binding.Kind.JACKET,State.Binding.Kind.LATEX_SUIT,State.Binding.Kind.LATEX_SUIT_II]:
		var slot := &"armbinder" if kind == State.Binding.Kind.JACKET else &"suit"
		body.equip_binding(slot,kind)
		view.show_equipment(body)
		check(body.is_worn(slot) and not view.collar.visible and body.binding_at(&"neck") == neck, "outer neckline covers collar " + str(kind))
		if slot == &"armbinder":
			body.apply_tool(State.Binding.JACKET_UPPER,Method.CUT,1.0)
			view.show_equipment(body)
			check(body.jacket_wrist() and not body.jacket_upper() and not view.collar.visible, "light jacket covers collar")
		body.set_sample_worn(slot,false,kind)
		view.show_equipment(body)
		check(view.collar.visible and body.binding_at(&"neck") == neck, "collar reappears " + str(kind))
	actor.free()

func run() -> void:
	Options.settings_path = "user://outfit-test-%s-%s.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	var button: Button = current_scene.get_node("Menu/Outfit")
	check(not Options.pearl and button.text.begins_with("黑丝连体衣"), "default black outfit")
	check_sheet(current_scene.character.material.get_shader_parameter("outfit"), false)
	for white in [true, false, true]:
		if Options.pearl != white: button.pressed.emit()
		check(button.text.begins_with("白丝连体衣" if white else "黑丝连体衣"), "outfit label")
		check(button.tooltip_text == ("换成黑丝连体衣" if white else "换成白丝连体衣"), "outfit switch hint")
		check(Options.pearl == white and Options._saved_fabric() == white, "persisted fabric")
		check_sheet(current_scene.character.material.get_shader_parameter("outfit"), white)
		var cover: Image = current_scene.character.material.get_shader_parameter("outfit").get_image()
		for point in [Vector2i(468,1210), Vector2i(509,1200)]:
			check((cover.get_pixelv(point).g > .5) == white, "cover fold colour " + str(point))
		check(cover.get_pixel(533,1174).g < .18, "cover strap remains dark")
		check(Marker.base_sheet(Options.MarkerStyle.ORIGINAL,Marker.Actor.Posture.STANDING) == Marker.Field.Standing, "portrait palette preserves original map actor")
		var view := Art.new()
		root.add_child(view)
		check_sheet(view.figure.surface.texture, white)
		check_sheet(view.leg_material.get_shader_parameter("equipped_legs"), white)
		check_sheet(view.leg_material.get_shader_parameter("rope_legs"), white)
		var suit := Options.fabric(Art.SuitArt.resource_path)
		check_sheet(suit, white)
		check(Options.fabric(Art.SuitBack.resource_path) == Art.SuitBack, "latex back stays blue")
		var original := Art.SuitArt.get_image()
		var dressed := suit.get_image()
		check(dressed.get_size() == original.get_size(), "suit registration")
		# Import bleed can change RGB under zero alpha at the edge of the hem.
		var upper := Rect2i(0,0,662,2140)
		var a := original.get_region(upper)
		var b := dressed.get_region(upper)
		a.premultiply_alpha()
		b.premultiply_alpha()
		check(a.get_data() == b.get_data(), "keep blue suit above hem")
		for point in [Vector2i(305,2210),Vector2i(397,2210),Vector2i(273,2354),Vector2i(421,2354)]:
			check((dressed.get_pixelv(point).g > original.get_pixelv(point).g + .25) == white, "suit stocking " + str(point))
		for i in 3:
			var sheet: SpriteFrames = Art.NavyLayers if i == 2 else Art.Layers
			var frame: AtlasTexture = sheet.get_frame_texture("arms_black" if i == 1 else "arms", 0)
			view.arms.texture = frame
			view.arms.sync_art()
			check_sheet(view.arms.surface.texture, white)
			if white:
				var plate := view.arms.surface.texture.get_image()
				var corner := Vector2i(frame.region.position)
				check(plate.get_pixelv(corner+Vector2i(110, 12)).a < .04, "no diagonal strap on single band")
				check(plate.get_pixelv(corner+Vector2i(226, 34)).a > .9, "single band keeps its leather")
		if preload("res://factory/build_mode.gd").allows_tools(): check_collar(view)
		view.free()
	check_motion()
	check_footwear()
	check_reserve()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Options.settings_path))
	unload_current_scene()
	await process_frame
	print("PEARL ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
