extends "res://tools/verify_touch.gd"

const Settings := preload("res://factory/display_options.gd")
const Title := "res://factory/title_screen.tscn"

func check_style(foundry: bool) -> void:
	var stage = current_scene
	var floor_node = stage.get_node("Floor")
	var lit := foundry and Settings.scene_quality!=Settings.Quality.CLASSIC and DisplayServer.get_name()!="headless"
	check(stage.has_node("FoundryRender")==lit,"lighting: renderer follows quality and backend")
	check(root.get_canvas_cull_mask_bit(1)!=lit,"lighting: only active renderer isolates stage")
	check((floor_node.lamps != null) == foundry and (floor_node.material != null) == foundry, "lighting")
	check(floor_node.patches.front().sheet.resource_path.contains("/foundry/") == foundry, "floor texture")
	check(stage.stools.front().picture.resource_path.contains("/foundry/") == foundry, "stool texture")
	var info = stage.describe_fixture(stage.stools.front())
	check(info[4].ends_with("/stool.glb") and info[4].contains("/classic/") != foundry and load(info[4]) is PackedScene, "stool exhibit")
	check(stage.get_node("Doors").get_child(0).visual_panel.resource_path.contains("/foundry/") == foundry, "door texture")
	for box in stage.containers:
		if box.passcode:
			check(box.picture.resource_path.ends_with("electronic-safe.svg" if foundry else "classic-safe.svg"), "vault lid")

func check_bolt_light(stage: Node2D) -> void:
	var render = stage.get_node_or_null("FoundryRender")
	if not render: return
	stage._launch_bolt(Vector2.UP,null,.5,4)
	check(render.bolts.size()==1,"lighting: register one new bolt")
	if render.bolts.is_empty(): return
	var shot = render.bolts.front()
	var view := Rect2(shot.global_position-Vector2(40,40),Vector2(80,80))
	shot.show()
	check(render._spell_lights(view,8)==9,"lighting: bolt preserves full fixture budget")
	check(render._spell_lights(Rect2(),8)==8,"lighting: offscreen bolt omitted")
	shot.gun_rank = shot.Moves.Firearm.RIFLE
	check(render._spell_lights(view,8)==9 and render.hues[8].z>render.hues[8].x,"lighting: rifle tracer")
	shot.gun_rank = 0
	shot.wave = true
	check(render._spell_lights(view,8)==9 and render.hues[8].y>render.hues[8].x,"lighting: shock wave")
	shot.wave = false
	shot.hide()
	check(render._spell_lights(view,8)==8,"lighting: hidden bolt omitted")
	shot.queue_free()
	await process_frame
	await process_frame
	check(render.bolts.is_empty(),"lighting: release projectile reference")
	var fx = stage.spell_fx
	for effect in [fx.Effect.DAZZLE,fx.Effect.BURST,fx.Effect.PERCEPTION]:
		fx.flash(effect,stage.player.global_position,20.)
	check(render._spell_lights(view,8)==10,"lighting: simultaneous spells share two lights")
	fx._process(1.)
	check(render._spell_lights(view,8)==8,"lighting: finished spells release both lights")
	var geometry = render.geometry
	check(geometry.finishes.size()==stage.get_node("Floor").patches.size(),"lighting: all ground patches have a finish")
	check(geometry.FINISH.weave.b > geometry.FINISH.deck.b and geometry.FINISH.deck.g > geometry.FINISH.ceramic.g,"lighting: porous and metallic floors differ")
	var encounter = stage.get_node("PatrolEncounter")
	var drone = encounter._create_unit(stage.Patrol.Kind.DRONE)
	drone.global_position = stage.player.global_position
	drone.show()
	drone.take_hit(1,false)
	check(render._combat_lights(view,14)==15,"lighting: hit with full fixture and spell budgets")
	check(render._combat_lights(Rect2(),14)==14,"lighting: offscreen hit omitted")
	var unseen := Rect2(Vector2(-1500,-1500),Vector2(80,80))
	drone.global_position = unseen.get_center()
	check(render._combat_lights(unseen,14)==14,"lighting: unexplored hit omitted even inside camera bounds")
	drone.global_position = stage.player.global_position
	drone.hide()
	check(render._combat_lights(view,14)==14,"lighting: hidden hit omitted")
	var box = encounter._create_unit(stage.Patrol.Kind.BOX)
	box.global_position = stage.player.global_position
	box.show()
	box.special.phase = box.special.Phase.HOOK
	box.special.axis = Vector2.RIGHT
	box.special.travel = 12.
	check(render._combat_lights(view,14)==15 and is_equal_approx(render.lamps[14].x,box.global_position.x+12.),"lighting: follow hook head")
	box.special.cancel(box)
	check(render._combat_lights(view,14)==14,"lighting: cancelled hook leaves no glow")
	box.hide()
	var gun = encounter.turrets.front()
	gun.global_position = stage.player.global_position-Vector2.RIGHT*22.
	gun.rounds.append({"dir":Vector2.RIGHT,"travel":22.,"grade":3,"reach":120.})
	gun.hide()
	check(render._combat_lights(view,14)==15 and render.hues[14].z > render.hues[14].x,"lighting: dark shell has steel tracer independent of mount visibility")
	check(render._combat_lights(Rect2(),14)==14,"lighting: no offscreen tracer")
	gun._impact(gun.rounds.pop_front(),stage.player.global_position,true)
	check(render._combat_lights(view,14)==15 and render.hues[14].w > 1.,"lighting: direct impact replaces tracer")
	gun._sparks.clear()
	var boss = encounter._create_unit(stage.Patrol.Kind.BOX,true)
	boss.global_position = stage.player.global_position
	boss.show()
	boss._start_attack(boss.Act.PULSE,Vector2.RIGHT)
	boss.left *= .5
	check(render._combat_lights(view,14)==15 and render.hues[14].z > render.hues[14].x,"lighting: violet pulse windup")
	boss._start_attack(boss.Act.SWEEP,Vector2.RIGHT)
	boss.left *= .5
	check(render._combat_lights(view,14)==15 and render.hues[14].x > render.hues[14].z,"lighting: amber sweep windup")

func check_live_switch(stage: Node2D) -> void:
	var pause = stage.get_node("Overlay/Location/PauseMenu")
	check(pause.open_menu(),"lighting: open pause")
	await process_frame
	await process_frame
	var at: Vector2 = stage.player.global_position
	var seed_before = stage.vault_seed
	tap(pause.home.get_node("Audio"))
	await process_frame
	var menu = pause.get_node("AudioMenu")
	await process_frame
	tap(menu.video_tab)
	await process_frame
	await process_frame
	for level in [Settings.Quality.BALANCED,Settings.Quality.CLASSIC,Settings.Quality.HIGH,Settings.Quality.CLASSIC,Settings.Quality.BALANCED,Settings.Quality.HIGH]:
		tap(menu.qualities[level])
		await process_frame
		await process_frame
		check(Settings.scene_quality==level and menu.qualities[level].button_pressed,"lighting: live choice")
		check(paused and current_scene==stage and stage.vault_seed==seed_before and stage.player.global_position==at,"lighting: same paused run")
		check_style(true)
		var render = stage.get_node_or_null("FoundryRender")
		if render:
			check(render.compact==(level==Settings.Quality.BALANCED) and render.frame>0,"lighting: quality applied during pause")
	menu._back()
	await process_frame
	pause._resume()
	await process_frame
	check(not paused,"lighting: resume after live change")

func run() -> void:
	Settings.settings_path = "user://scene-test-%d.cfg" % Time.get_ticks_usec()
	check(Settings.foundry, "foundry default")
	check(Settings.store_option("map","pixel_actor",false), "existing preference")
	check(Settings.store_option("map","foundry",false), "legacy map preference")
	Settings.settings_path = Settings.settings_path
	change_scene_to_file(Title)
	await scene_changed
	await process_frame
	check(not current_scene.has_node("Menu/SceneStyle"), "classic switch retired")
	check(Settings.foundry and not Settings.pixel_enabled(), "legacy style ignored independently of marker")
	tap(current_scene.more)
	await process_frame
	tap(current_scene.get_node("Menu/Audio"))
	await process_frame
	var menu = current_scene.get_node("AudioMenu")
	await process_frame
	tap(menu.video_tab)
	await process_frame
	await process_frame
	check(menu.video_page.is_visible_in_tree() and not menu.audio_page.visible, "lighting: video tab in settings")
	for quality in [Settings.Quality.CLASSIC,Settings.Quality.BALANCED,Settings.Quality.HIGH]:
		tap(menu.qualities[quality])
		await process_frame
		Settings.settings_path = Settings.settings_path
		check(Settings.scene_quality==quality and not Settings.pixel_enabled(),"lighting: choice persists independently of marker")
		check(menu.qualities[quality].button_pressed and menu.qualities.filter(func(b):return b.button_pressed).size()==1,"lighting: one selection")
	change_scene_to_file(ProjectSettings.get_setting_with_override("application/run/play_scene"))
	await scene_changed
	await physics_frame
	check_style(true)
	var snapshot := State.capture(current_scene)
	for foundry in [false,true]:
		# Exercise the archived renderer only through the offline override.
		Settings.foundry = foundry
		if not State.Slots.load_run(self,bytes_to_var(var_to_bytes(snapshot))):
			check(false,"load into new style")
			break
		await scene_changed
		await physics_frame
		check_style(foundry)
		check(current_scene.vault_seed == snapshot.vault_seed, "same vault seed")
		snapshot = State.capture(current_scene)
	await check_live_switch(current_scene)
	await check_bolt_light(current_scene)
	Settings.scene_quality = Settings.Quality.CLASSIC
	change_scene_to_file("res://pixel_top/debug_factory.tscn")
	await scene_changed
	await physics_frame
	check_style(true)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.settings_path))
	print("SCENE STYLE ", checks, " checks ", errors, " errors")
	quit(int(errors > 0))
