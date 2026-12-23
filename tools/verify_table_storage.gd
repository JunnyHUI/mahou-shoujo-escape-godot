extends SceneTree

const Stage := preload("res://factory.gd")
const Tables := Stage.TableLayout
const FloorPlan := Stage.MapFloor
const State := Stage.RunState
const Actor := Stage.Actor
var errors := 0
var output := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		if errors < 12: push_error("Tables: " + message)

func sweep() -> void:
	var plan := FloorPlan.plan
	var old: Dictionary = plan.wall_layouts.duplicate(true)
	var counts := {}
	var sites := {}
	for room: String in Tables.SITES:
		var site: Vector2 = Tables.SITES[room]
		var area := Rect2(site - Tables.SIZE * 0.5, Tables.SIZE)
		for entry: Array in plan.furnishings:
			var dims: Array = plan.furniture_sizes[entry[0]]
			var size := Vector2(dims[0], dims[1])
			check(not area.grow(12).intersects(Rect2(Vector2(entry[1],entry[2])-size*0.5,size)), "furniture " + room)
		for cover: Array in plan.cover + plan.aisle_cover:
			var bounds := Rect2(cover[0], cover[1], cover[2], cover[3])
			check(not area.grow(12).grow_side(SIDE_BOTTOM,6).intersects(bounds), "cover " + room)
		for gate: Array in plan.doors:
			check(not area.grow(21).has_point(Vector2(gate[0],gate[1])), "door " + room)
	for i in 250:
		seed(i)
		var legacy := Tables.roll(plan, i, 4, Stage.FIXTURE_SCALE)
		var next := randi()
		seed(i)
		var rooms := Tables.roll(plan, i, 5, Stage.FIXTURE_SCALE)
		check(next == randi(), "loot stream")
		seed(i)
		check(rooms == Tables.roll(plan, i, 5, Stage.FIXTURE_SCALE), "repeatable layout")
		var count := 0
		for room: String in rooms:
			var layout: Array = rooms[room]
			check(layout.size() == legacy[room].size() and layout.size() in [1,2,3], "box count")
			var moved := 0
			for j in layout.size():
				var spot: Array = layout[j]
				check(spot[0] == legacy[room][j][0], "kind and order")
				if spot == legacy[room][j]: continue
				moved += 1
				sites[room] = true
				check(spot[0] in ["toolbox","crate"] and spot[3] == 0 and spot[4], "table selection")
				var area := Rect2(Vector2(spot[1], spot[2]) - Tables.SIZE * 0.5, Tables.SIZE)
				for k in layout.size():
					if j == k: continue
					var other: Array = layout[k]
					var size: Vector2 = Stage.Fixture.SOLIDS[other[0]] * 40 * Stage.FIXTURE_SCALE / FloorPlan.PLAN_SCALE
					if int(other[3]) % 2: size = Vector2(size.y,size.x)
					check(not area.grow(13).intersects(Rect2(Vector2(other[1],other[2])-size*0.5,size)), "clear lane")
			check(moved <= 1, "one per room")
			count += moved
		counts[count] = counts.get(count, 0) + 1
	check(old == plan.wall_layouts and sites.size() == Tables.SITES.size(), "immutable layout and all sites exercised")
	print("250 seeds ", counts, " sites ", sites.size())

func shot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await process_frame
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join(label + ".png")) == OK,"screenshot")

func interact(stage, box) -> void:
	var p = stage.player
	var door = box.door
	var hand := Actor.Inventory.Slot.LEFT_HAND
	var height: int = box.table.height_range(box.table.kind)
	check(height == box.contact_height() and height == door.height and stage.describe_fixture(box).back().height == height, "height range")
	check(box.survey_bounds().encloses(box.global_transform * box.footprint), "box on top")
	p.inventory.select(hand)
	p.marker.global_rotation = 0
	p.global_position = door.interaction_point() + Vector2.DOWN * 8
	p.force_update_transform()
	stage.camera.reset_smoothing()
	await physics_frame
	await process_frame
	stage.camera.reset_smoothing()
	await shot(box.kind)
	check(stage.nearest_container_or_duct() == box, "detect " + box.kind)
	check(stage.try_interact(door, &"interact") and p.inventory.handle_slot == hand, "grab " + box.kind)
	for tick in 22:
		p.perform_motion(door.axis())
		if door.opened: break
	check(door.opened, "open " + box.kind)
	door.release_grip()
	await physics_frame
	await process_frame
	await shot(box.kind + "-open")
	var item = box.loot.front()
	check(box.CONTACTS[box.kind].any(func(at): return stage.accessible_slot(box,box.to_global(at),item) == hand), "reach " + box.kind)
	stage._take_listed_item(box,item)
	stage._advance_hold(2.0)
	check(not box.loot.has(item) and p.inventory.item_at(hand) == item, "take " + box.kind)

func check_legacy() -> void:
	var stage = load(State.Slots.DEBUG_MAP).instantiate()
	stage.layout_revision = 4
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	var data := State.capture(stage)
	check(data.layout_revision == 4 and not stage.containers.any(func(box): return box.table != null), "legacy wall boxes")
	set_meta(State.Slots.PENDING, data)
	change_scene_to_file(State.Slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	check(not has_meta(&"load_error") and current_scene.run_seed == data.seed and current_scene.layout_revision == 4, "legacy reload")

func run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): output = OS.get_cmdline_user_args()[0]
	sweep()
	await check_legacy()
	var tested := {}
	for n in 8:
		seed(31415+n)
		change_scene_to_file(State.Slots.DEBUG_MAP)
		await scene_changed
		await physics_frame
		var stage = current_scene
		for box in stage.containers:
			if not box.table or tested.has(box.kind): continue
			tested[box.kind] = true
			await interact(stage,box)
			var data := State.capture(stage)
			var index: int = stage.containers.find(box)
			var remaining: int = box.loot.size()
			set_meta(State.Slots.PENDING, data)
			change_scene_to_file(State.Slots.DEBUG_MAP)
			await scene_changed
			await physics_frame
			check(not has_meta(&"load_error") and current_scene.run_seed == data.seed, "reload")
			var restored = current_scene.containers[index]
			check(restored.table != null and restored.door.opened and restored.loot.size() == remaining, "restore table stock and panel")
			break
		if tested.size() == 2: break
	check(tested.size() == 2,"both models")
	unload_current_scene()
	await create_timer(0.5).timeout
	print("TABLE STORAGE ",tested," errors ",errors)
	quit(int(errors > 0))
