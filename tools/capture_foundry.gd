extends SceneTree
# Offline views only. Keep both passes on a fixed simulation tick and the same map.
const Terms := preload("res://factory/terms.gd")
const Settings := preload("res://factory/display_options.gd")
const Field := preload("res://factory/playfield.gd")
const ROOMS := ["机体测试间","监控室","档案室"]
const MAP_SEED := 1493757781

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or DisplayServer.get_name()=="headless":
		push_error("Expected a graphics window, output prefix and quality 0/1/2")
		quit(1)
		return
	var dest := args[0]
	var quality := int(args[1])
	Settings.scene_quality = quality
	set_meta(Terms.DRAFT_SEED,MAP_SEED)
	seed(9876)
	change_scene_to_file("res://pixel_top/factory_top.tscn")
	await scene_changed
	var stage = current_scene
	for i in 14: await process_frame
	var render := stage.get_node_or_null("FoundryRender")
	if (render!=null)!=(quality!=Settings.Quality.CLASSIC) or stage.run_seed!=MAP_SEED:
		quit(2)
		return
	await capture(stage,dest)
	for room in ROOMS:
		for patch in stage.get_node("Floor").patches:
			if patch.name != room: continue
			stage.player.global_position=patch.area.get_center()
			stage.camera.reset_smoothing()
			stage.camera.force_update_scroll()
			for i in 12: await process_frame
			await capture(stage,dest+"-"+room)
			break
	unload_current_scene()
	for i in 10: await process_frame
	print("FOUNDRY COMPLETE")
	quit()

func capture(stage: Node2D, dest: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var field := Field.rect(root.get_visible_rect().size)
	var size := Vector2i((field.size * root.get_final_transform().get_scale()).round())
	print("FRAME ",dest.get_file()," ",stage.get_node("Player").global_position," ",root.canvas_transform," ",img.get_size())
	if img.save_png(dest+".png") != OK or img.get_region(Rect2i(Vector2i.ZERO,size)).save_png(dest+"-field.png")!=OK:
		push_error("Could not save capture")
		quit(3)
