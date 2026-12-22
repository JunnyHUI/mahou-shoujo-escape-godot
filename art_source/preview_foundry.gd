extends SceneTree

# Use a separate user directory. This visits every room in a live, unsaved run.
const ROOMS := ["旧工具间","机体装配间","监控室","员工休息室","束具加工间","零件库","档案室","发货间","机体测试间","试制间","清洁杂物间","旧件间","整机测试间","退件库","包装杂物间","暂存间","环廊"]
# Framing offsets in this seed keep the actor beside the bench, floor trap and test rig.
const FRAMING := {"档案室":Vector2(34,0), "束具加工间":Vector2(9,-27), "整机测试间":Vector2(0,38)}
const FIELD := Rect2i(0,52,929,730)
var out: String
var failed := false

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for i in count: await process_frame
	await RenderingServer.frame_post_draw

func capture(name: String) -> void:
	var path := out.path_join(name+".png")
	if root.get_texture().get_image().get_region(FIELD).save_png(path)!=OK:
		push_error("Cannot write "+path)
		failed = true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_absolute_path() or DisplayServer.get_name()=="headless":
		push_error("Supply an absolute output directory after -- and use a graphical renderer.")
		quit(2)
		return
	preload("res://factory/display_options.gd").foundry = "classic" not in args
	out = args[0]
	if DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(2)
		return
	root.size = Vector2i(1440,900)
	root.content_scale_size = root.size
	var path: String = ProjectSettings.get_setting_with_override("application/run/play_scene")
	if "debug" in args: path = "res://pixel_top/debug_factory.tscn"
	var stage = load(path).instantiate()
	seed(43941)
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	await frames(14)
	var actor = stage.player
	var floor_node = stage.get_node("Floor")
	var cam = stage.camera
	print("SEED ",stage.run_seed," ",actor.position," cam ",cam.zoom," ",stage.get_canvas_transform()*actor.position," walls ",floor_node.walls.size())
	for child in stage.get_children():
		if child is CanvasLayer: child.hide()
	# Keep the hover outline off the playfield without moving the OS pointer.
	var motion := InputEventMouseMotion.new()
	motion.position = Vector2(1425,820)
	root.push_input(motion,true)
	await frames(6)
	capture("entrance")
	var taken := {}
	for patch in floor_node.patches:
		var idx := ROOMS.find(patch.name)
		if idx<0 or taken.has(idx): continue
		if patch.name=="环廊" and maxf(patch.area.size.x,patch.area.size.y)<210: continue
		taken[idx] = true
		actor.global_position = patch.area.get_center()+FRAMING.get(patch.name,Vector2.ZERO)
		cam.reset_smoothing()
		cam.force_update_scroll()
		await frames(8)
		print(idx," ",patch.name," ",patch.area," ",actor.global_position," ",stage.get_canvas_transform()*actor.global_position)
		capture("room"+str(idx))
	unload_current_scene()
	await frames(5)
	print("FOUNDRY ",taken.size()," rooms")
	quit(int(failed or taken.size()!=ROOMS.size()))
