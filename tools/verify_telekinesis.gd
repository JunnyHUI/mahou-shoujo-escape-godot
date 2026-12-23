extends "res://tools/verify_touch.gd"

func refresh() -> void:
	await physics_frame
	await process_frame
	await process_frame

func move_finger(from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = root.get_final_transform() * to
	event.relative = event.position - root.get_final_transform() * from
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func swipe(start: Vector2, end: Vector2) -> void:
	finger(0, start, true)
	move_finger(start, start.lerp(end, 0.3))
	await process_frame
	move_finger(start.lerp(end, 0.3),end)
	await process_frame
	finger(0, end, false)
	await refresh()

func mouse_drag(start: Vector2, end: Vector2) -> void:
	var a := root.get_final_transform() * start
	var b := root.get_final_transform() * end
	var event := InputEventMouseButton.new()
	event.position = a
	event.global_position = a
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	for point: Vector2 in [a.lerp(b, 0.5), b]:
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		move.position = point
		move.global_position = point
		move.relative = (b - a) * 0.5
		Input.parse_input_event(move)
		Input.flush_buffered_events()
		await process_frame
	event = event.duplicate()
	event.position = b
	event.global_position=b
	event.button_mask=0
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await refresh()

func run() -> void:
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.content_scale_size = Vector2i(1440,900)
	await process_frame
	var slots = load("res://factory/save_slots.gd")
	change_scene_to_file(slots.DEBUG_MAP)
	await scene_changed
	await physics_frame
	var stage = current_scene
	var actor = stage.player
	actor.body.primary_family = actor.body.Binding.Family.LEATHER
	var hud = stage.get_node("Overlay/Location")
	var bar = hud.get_node("InventoryBar")
	var sheet = hud.get_node("BodyInspector")
	var bag = actor.inventory
	var left = bag.Slot.LEFT_HAND
	var right = bag.Slot.RIGHT_HAND
	var knife = preload("res://items/sharp_knife.tres").duplicate()
	actor.body.equip_binding(&"ankle")
	actor.body.equip_binding(&"mid_thigh")
	var ankle = actor.body.binding_at(&"ankle")
	var thigh = actor.body.binding_at(&"mid_thigh")
	sheet._select(&"ankle")
	check(bag.receive(knife, left, actor.held_height(left), actor.held_height(left)), "knife fixture")
	await refresh()
	var original_mana = actor.mana
	await swipe(bar.buttons[left].get_global_rect().get_center(), bar.buttons[right].get_global_rect().get_center())
	check(bag.item_at(right) == knife and actor.mana == original_mana, "ordinary drag still transfers without mana")
	await swipe(bar.buttons[right].get_global_rect().get_center(), bar.buttons[left].get_global_rect().get_center())
	check(bag.item_at(left) == knife, "ordinary return transfer")
	tap(bar.manipulate)
	check(bar.manipulate.button_pressed, "control enabled")
	var energy: float = actor.mana
	var hp: float = ankle.max_durability
	await mouse_drag(bar.buttons[left].get_global_rect().get_center(), hud.console.gear_surface.get_global_rect().get_center())
	check(actor.escape.target == ankle and sheet.field_read, "held knife starts timed cut")
	actor.escape.advance(12.0)
	check(ankle.max_durability < hp and knife.uses_spent == 1 and actor.mana == energy - 1, "held cut spends one use and mana")
	await refresh()
	check(bar.manipulate.text == "控物" and bar._control_clock > 0, "control label remains during cooldown")
	actor._advance_cooldowns(actor.CONTROL_COOLDOWN)
	await refresh()
	check(bar._control_clock == 0, "control countdown clears on recovery")
	var drop = stage.GroundPickup.new()
	stage.get_node("GroundItems").add_child(drop)
	drop.global_position = actor.global_position + Vector2(32,0)
	drop.stock(knife, actor.support_height_at)
	stage._register_ground(drop)
	await refresh()
	var world_tool = drop.item
	var world_at = drop.get_global_transform_with_canvas().origin
	var before: float = actor.mana
	var previous: int = world_tool.uses_spent
	await swipe(world_at, hud.console.quick_slots[&"mid_thigh"].get_global_rect().get_center())
	check(sheet.selected == &"mid_thigh" and actor.escape.target == thigh, "world tool targets another point")
	actor.escape.advance(12.0)
	check(world_tool.uses_spent == previous + 1 and actor.mana == before - 2, "world tool spends distance cost")
	actor._advance_cooldowns(actor.CONTROL_COOLDOWN)
	await refresh()
	await swipe(drop.get_global_transform_with_canvas().origin, bar.buttons[right].get_global_rect().get_center())
	check(bag.item_at(right) == world_tool, "world pickup into explicit slot")
	actor._advance_cooldowns(actor.CONTROL_COOLDOWN)
	var control = actor.escape.telekinesis
	var control_cost: float = actor.mana
	await swipe(bar.buttons[left].get_global_rect().get_center(), Vector2(360,350))
	check(bag.item_at(left) == knife and actor.mana == control_cost, "empty drop cancels without discarding")
	check(not control.use(left, knife, &"eyes") and actor.mana == control_cost, "empty slot rejected")
	actor.mana = 0
	check(not control.use(left, knife, &"ankle") and actor.mana == 0, "no mana")
	actor.mana = control_cost
	check(control.use(left, knife, &"ankle"), "start before cancel")
	sheet._cancel_action()
	check(actor.mana == control_cost and knife.uses_spent == 1, "cancelled action spends nothing")
	actor.apply_fitted_posture(actor.Posture.SUPINE, actor.global_position)
	bag.select(bag.Slot.MOUTH)
	var pile = []
	for id in [4,3]:
		var pickup = stage.GroundPickup.new()
		stage.get_node("GroundItems").add_child(pickup)
		pickup.global_position = actor.global_position
		pickup.stock(stage.Loot.tool(id), actor.support_height_at)
		stage._register_ground(pickup)
		pile.append(pickup)
	await refresh()
	var list: ItemList = hud.pickup_list
	check(list.visible and list.item_count == 2, "two reachable items")
	if list.visible:
		var oil = pile[1].item
		await swipe(list.global_position + list.get_item_rect(1).get_center(), hud.console.quick_slots[&"ankle"].get_global_rect().get_center())
		check(actor.escape._tool == oil and actor.escape.slot == &"ankle", "second row drag uses that oil")
		actor.escape.advance(15.0)
		await refresh()
		check(oil.remaining_uses == 0 and not is_instance_valid(pile[1]) and is_instance_valid(pile[0]), "consumed world tool is removed")
		actor._advance_cooldowns(actor.CONTROL_COOLDOWN)
	var prop = stage.Fixture.new()
	prop.prepare("toolbox", true)
	prop.scale = Vector2.ONE * stage.FIXTURE_SCALE
	prop.position = actor.position + Vector2(0,-32)
	stage.add_child(prop)
	prop.install_door()
	var scissors = stage.Loot.tool(1)
	prop.loot.assign([scissors])
	check(not control.use(prop, scissors, &"ankle"), "shut toolbox rejected")
	prop.door.opened = true
	var panel = preload("res://container_contents.gd").new()
	panel.drag_item = bar.drag_container_item
	hud.add_child(panel)
	panel.display(prop, Rect2(400,100,230,36))
	await refresh()
	await swipe(panel.buttons[scissors].get_global_rect().get_center(), hud.console.gear_surface.get_global_rect().get_center())
	check(actor.escape._tool == scissors, "drag directly from an open container")
	prop.door.opened = false
	actor.escape.advance(15.0)
	check(not actor.escape.target and scissors.uses_spent == 0, "source closed before completion")
	panel.queue_free()
	prop.queue_free()
	await refresh()
	var site = stage.crevices[0]
	site.global_position = actor.global_position + Vector2(14, 0)
	check(control.use(left, knife, site) and site.item == knife and not bag.item_at(left), "install tool in wall")
	var fx = stage.spell_fx
	var sent = fx.flashes.back()
	check(sent.effect == fx.Cue.TRANSFER and sent.travel == Vector2(14,0) and site.is_processing(), "outgoing tool and blade glint")
	check(not control.use(site, knife, left) and site.item == knife,"cannot retrieve while control cools")
	actor._advance_cooldowns(actor.CONTROL_COOLDOWN)
	check(control.use(site, knife, left) and site.item == null and bag.item_at(left) == knife, "retrieve tool")
	check(fx.flashes.back().travel == -sent.travel and not site.is_processing(), "reversed tool path clears glint")
	actor._advance_cooldowns(actor.CONTROL_COOLDOWN)
	var count: int = fx.flashes.size()
	check(not control.use(site, knife, left) and fx.flashes.size() == count, "empty crevice has no trail")
	actor.magic_proficiency = 5
	var oil = stage.Loot.tool(3)
	bag.pockets[0] = oil
	var mana_before: float = actor.mana
	check(control.use(bag.Slot.size(), oil, &"ankle"), "start from pocket")
	actor.escape.advance(15.0)
	check(not bag.pockets[0] and actor.mana == mana_before - 1 - actor.POCKET_COST, "pocket cost and tool exhaustion")
	actor._advance_cooldowns(actor.CONTROL_COOLDOWN)
	await refresh()
	actor.body.equip_binding(&"eyes")
	check(bar.manipulate.disabled and not bar.manipulate.button_pressed, "blindfold turns control off")
	check(not control.use(left, knife, &"ankle"), "no use while blind")
	actor.body.set_sample_worn(&"eyes", false)
	await refresh()
	check(not bar.manipulate.disabled and not bar.manipulate.button_pressed, "mode stays off")
	actor.body.equip_binding(&"wrist")
	actor.body.equip_binding(&"armbinder")
	check(not control.use(left, knife, &"wrist"), "covered equipment rejected")
	# Use an original stock item so the serialized ID belongs to the real run.
	change_scene_to_file(slots.DEBUG_MAP)
	await scene_changed
	await refresh()
	stage = current_scene
	actor = stage.player
	hud = stage.get_node("Overlay/Location")
	actor.body.equip_binding(&"ankle")
	var original
	for box in stage.containers:
		for item in box.loot:
			if item.use_method == Method.CUT and item.can_use_on(actor.body.binding_at(&"ankle")):
				original = item
				box.loot.erase(item)
				break
		if original: break
	check(original != null, "stock cutter")
	if original:
		actor.item_to_ground.emit(original, true)
		var ground = stage.get_node("GroundItems").get_child(-1)
		await refresh()
		var cost = actor.escape.telekinesis.offer(ground, original, &"ankle").get("cost", 0)
		check(actor.escape.telekinesis.use(ground, original, &"ankle"), "start a saved tool action")
		actor.escape.advance(0.2)
		var saved = State.capture(stage)
		check(slots.load_run(self, saved), "restore mid-action")
		await scene_changed
		hud = current_scene.get_node("Overlay/Location")
		actor = current_scene.player
		var restored = actor.escape._tool
		check(restored and actor.escape.telekinesis.origin.item == restored and actor.escape.progress > 0, "restore original source and progress")
		var before_load_finish = actor.mana
		actor.escape.advance(20.0)
		check(restored and restored.uses_spent == 1 and actor.mana == before_load_finish - cost, "restored tool pays once")
	hud.get_node("PauseMenu")._return_to_title()
	await scene_changed
	await create_timer(0.4).timeout
	print("CONTROL ",checks," checks ",errors," errors")
	quit(int(errors > 0))
