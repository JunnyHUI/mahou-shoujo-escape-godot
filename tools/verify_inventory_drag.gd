extends "res://tools/verify_telekinesis.gd"

const Inventory := preload("res://player/inventory.gd")
const Drag := preload("res://factory/inventory_drag.gd")
const Left := Inventory.Slot.LEFT_HAND
const Right := Inventory.Slot.RIGHT_HAND

func check_storage_layout(bar, both: bool) -> void:
	var rail: Rect2 = bar.manipulate.get_global_rect()
	var cells: Array[Rect2] = []
	for slot in range(Inventory.Slot.size(), bar.buttons.size()):
		var button: Button = bar.buttons[slot]
		if not button.is_visible_in_tree(): continue
		var cell := button.get_global_rect()
		check(cell.position.y >= rail.position.y and cell.end.y <= rail.end.y, "storage fits the command row")
		check(cell.size.x >= 48 and cell.size.y >= 48 and button.text.is_empty(), "compact storage touch area without inline count")
		for other in cells:
			check(not other.intersects(cell), "storage hit targets do not overlap")
		cells.append(cell)
	check(cells.size() == bar.inventory.pockets.size() + (2 if both else 0), "storage shows only accessible rows")
	if both and cells.size() == bar.inventory.pockets.size() + 2:
		for i in mini(2,bar.inventory.pockets.size()):
			var leg := cells[i+bar.inventory.pockets.size()]
			check(cells[i].position.x == leg.position.x and cells[i].end.y <= leg.position.y, "pockets aligned above thigh slots")

func check_pocket_touch(stage, bar) -> void:
	var actor = stage.get_node("Player")
	var bag: Inventory = actor.inventory
	var recording = stage.Loot.recording(&"sense", 1)
	var pocket := Inventory.Slot.size()
	actor.mana = 30
	var papers = stage.Loot.document(0)
	papers.quantity = 11
	bag.pockets[1] = papers
	actor.body.equip_binding(&"mid_thigh")
	bag.select(Right)
	check(bag.receive(recording, Right, actor.held_height(Right), actor.held_height(Right)), "recording in right hand")
	await refresh()
	tap(bar.manipulate)
	await refresh()
	check_storage_layout(bar,true)
	var badge: Label = bar.counts[pocket+1]
	var cell: Button = bar.buttons[pocket+1]
	check(badge.is_visible_in_tree() and badge.text == "11" and cell.get_global_rect().encloses(badge.get_global_rect()) and is_equal_approx(badge.get_rect().end.x,cell.size.x-3), "pocket stack count fits top right")
	var drag := Drag.new(actor, Right, bar.panel_bounds, bar.buttons)
	stage.get_node("Overlay/Location").add_child(drag)
	var preview := drag.make_preview()
	drag.touch = true
	drag._can_drop_data(bar.buttons[Inventory.THIGH_START].get_global_rect().get_center(), recording)
	check(drag.drop_label.visible and drag.drop_label.get_global_rect().end.y < cell.get_global_rect().position.y, "lower row hint clears upper pockets")
	preview.free()
	drag.free()
	var hand: Vector2 = bar.buttons[Right].get_global_rect().get_center()
	var store: Vector2 = bar.buttons[pocket].get_global_rect().get_center()
	var leg: Vector2 = bar.buttons[Inventory.THIGH_START].get_global_rect().get_center()
	var release := Vector2(leg.x - 4, store.y + 33)
	check(bar.manipulate.button_pressed and bar.buttons[Inventory.THIGH_START].get_global_rect().has_point(release), "touch preview above thigh slot with control active")
	var mana: float = actor.mana
	await swipe(hand, release)
	check(bag.pockets[0] == recording and not bag.item_at(Right) and not bag.thighs[0] and bag.pockets[1] == papers and actor.mana == mana - actor.POCKET_COST, "touch preview on pocket wins over unavailable thigh slot")
	if bag.pockets[0] != recording: return
	check(bar.buttons[pocket].get_global_rect().get_center() == store and bar.buttons[Inventory.THIGH_START].get_global_rect().get_center() == leg, "deposit leaves storage targets in place")
	await swipe(bar.buttons[pocket].get_global_rect().get_center(), hand)
	check(bag.item_at(Right) == recording and actor.mana == mana - 2 * actor.POCKET_COST, "touch withdraws recording once")
	await swipe(hand, bar.buttons[pocket + 1].get_global_rect().get_center())
	check(bag.item_at(Right) == recording and not bag.pockets[0] and bag.pockets[1] == papers, "direct drop on occupied pocket never redirects")
	await mouse_drag(hand, leg)
	check(bag.item_at(Right) == recording and not bag.pockets[0], "mouse keeps exact target in control mode")
	tap(bar.manipulate)
	await refresh()
	await swipe(hand, leg)
	check(bag.thighs[0] == recording and not bag.pockets[0], "ordinary touch still stores in thigh slot")
	await swipe(leg, hand)
	check(bag.item_at(Right) == recording, "ordinary touch withdraws from thigh slot")
	actor.mana = actor.POCKET_COST - 1
	tap(bar.buttons[pocket])
	await refresh()
	check(bag.item_at(Right) == recording and actor.mana == actor.POCKET_COST - 1, "touch deposit requires mana")
	actor.mana = actor.POCKET_COST
	tap(bar.buttons[pocket])
	await refresh()
	check(bag.pockets[0] == recording and not bag.item_at(Right) and actor.mana == 0, "tap empty pocket stores selected item once")
	actor.mana = actor.POCKET_COST
	check(actor.move_pocket(pocket+1,Right), "withdraw document stack")
	await refresh()
	check(bar.counts[Right].visible and bar.counts[Right].text == "11" and not badge.visible and bar._short_mana, "count follows stack and cost responds to withdrawal")
	actor.mana = actor.POCKET_COST
	check(not bar._short_mana, "exact pocket cost clears low mana indicator")

func check_discard_choice(stage, bar, held: Vector2, ground: Vector2) -> void:
	var p = stage.player
	var bag: Inventory = p.inventory
	var height: int = p.held_height(Left)
	var a = stage.Loot.key_for("A",&"room_A")
	var b = stage.Loot.key_for("B",&"room_B")
	var c = stage.Loot.key_for("C",&"room_C")
	bag.select(Left)
	for key in [a,b,c]:
		check(bag.receive(key,Left,height,height), "stack key for discard")
	await refresh()
	var menu: PopupMenu = bar.discard_menu
	await swipe(held,ground)
	check(menu.visible and menu.get_item_metadata(2)==b and a.quantity==3, "drag asks which key")
	menu.hide()
	check(a.quantity==3, "cancel keeps stack")
	bar.discard.pressed.emit()
	check(menu.visible and menu.size.y>100 and menu.position.y>=0, "discard menu fits")
	menu.index_pressed.emit(2)
	check(bag.item_at(Left)==a and a.quantity==2 and not a.has_key(b.key_for) and stage.pickups.any(func(x):return x.item==b), "discard middle key")
	await refresh()
	p.discard_selected()
	await refresh()
	var accept := InputEventKey.new()
	accept.keycode = KEY_ENTER
	accept.pressed = true
	root.push_input(accept)
	await refresh()
	check(bag.item_at(Left)==c and c.height==height and c.quantity==1 and a.quantity==1 and stage.pickups.any(func(x):return x.item==a), "discard leading key")
	p.discard_selected()
	check(not bag.item_at(Left) and not menu.visible, "single key drops directly")
	var card := bag.item_at(Inventory.Slot.MOUTH)
	var pin = stage.Loot.Vaults.card("监控室",23)
	check(bag.receive(pin,Left,height,height) and card.quantity==2 and not bag.item_at(Left), "stack with debug exit card")
	bag.select(Inventory.Slot.MOUTH)
	p.discard_selected()
	menu.index_pressed.emit(menu.item_count-1)
	check(not bag.item_at(Inventory.Slot.MOUTH) and card.quantity==2 and stage.pickups.any(func(x):return x.item==card), "whole stack discard")
	await refresh()

func run() -> void:
	root.size = Vector2i(1280, 576)
	await process_frame
	var stage = load(preload("res://factory/save_slots.gd").DEBUG_MAP).instantiate()
	var actor = stage.get_node("Player")
	actor.build.points = Vector3i(4, 3, 5)
	root.add_child(stage)
	current_scene = stage
	var hud = stage.get_node("Overlay/Location")
	var bar = hud.get_node("InventoryBar")
	var bag: Inventory = actor.inventory
	var knife = stage.Loot.tool(4)
	knife.uses_spent = 7
	check(bag.receive(knife, Left, actor.held_height(Left), actor.held_height(Left)), "held item fixture")
	bag.select(Left)
	await refresh()
	check_storage_layout(bar,false)
	check(bar._wear == knife.wear_label() and bar._item_icon.texture == knife.icon, "held tool shows remaining uses")
	var held: Vector2 = bar.buttons[Left].get_global_rect().get_center()
	var pocket: int = Inventory.Slot.size()
	var store: Vector2 = bar.buttons[pocket].get_global_rect().get_center()
	var mana: float = actor.mana
	var side: Vector2 = hud.console.side.get_global_rect().get_center()
	await mouse_drag(held, side)
	check(bag.item_at(Left) == knife, "releasing over the side panel never drops to ground")
	await swipe(held, hud.console.moves.get_global_rect().get_center())
	check(bag.item_at(Left) == knife, "swipe over action bar cancels")
	await swipe(held, hud.console.poses.buttons[actor.Posture.STANDING].get_global_rect().get_center())
	check(bag.item_at(Left) == knife, "swipe over raised pose controls cancels")
	await swipe(held, hud.console.spell_dock.global_position + Vector2(12,10))
	check(bag.item_at(Left) == knife, "swipe over raised spell controls cancels")
	await swipe(held, bar.item_row.get_global_rect().get_center())
	check(bag.item_at(Left) == knife, "swipe over floating item controls cancels")
	await swipe(held, stage.minimap.get_global_rect().get_center())
	check(bag.item_at(Left) == knife, "minimap is not a discard target")
	await swipe(held, store)
	check(bag.pockets[0] == knife and not bag.item_at(Left) and actor.mana == mana - actor.POCKET_COST, "touch stores item and pays once")
	actor.mana = 0
	await swipe(store, held)
	check(bag.pockets[0] == knife and not bag.item_at(Left), "insufficient mana preserves pocket contents")
	actor.mana = actor.POCKET_COST
	await mouse_drag(store, held)
	check(bag.item_at(Left) == knife and not bag.pockets[0] and actor.mana == 0, "mouse withdraws at exact mana cost")
	var drag := Drag.new(actor, Left, bar.panel_bounds, bar.buttons)
	hud.add_child(drag)
	var preview := drag.make_preview()
	check(not drag._can_drop_data(store, knife) and drag.drop_label.visible, "blocked deposit gives feedback")
	check(not drag._can_drop_data(held, knife) and not drag.drop_label.visible, "return to source clears feedback")
	var right: Vector2 = bar.buttons[Right].get_global_rect().get_center()
	check(drag._can_drop_data(right, knife) and drag.hover_valid and drag.drop_label.visible, "ordinary transfer highlights destination")
	check(not drag._can_drop_data(hud.console.map_header.get_global_rect().get_center(), knife), "status header is not a discard target")
	check(not drag._can_drop_data(stage.mission.get_global_rect().get_center(), knife), "mission is not a discard target")
	var ground := Vector2(360, 380)
	check(drag._can_drop_data(ground, knife) and drag.drop_label.visible, "field discard has preview")
	bag.remove_at(Left)
	var oil = stage.Loot.tool(3)
	bag.receive(oil, Left, actor.held_height(Left), actor.held_height(Left))
	drag._drop_data(ground, knife)
	check(bag.item_at(Left) == oil, "stale drag cannot discard a replacement")
	preview.free()
	drag.queue_free()
	await refresh()
	await swipe(held, ground)
	check(not bag.item_at(Left), "ordinary ground drop remains available")
	await check_discard_choice(stage, bar, held, ground)
	await check_pocket_touch(stage, bar)
	check(actor.move_pocket(pocket,Left), "retrieve recording before testing the one-slot backpack")
	for rank in [0,10]:
		actor.magic_proficiency = rank
		await refresh()
		check_storage_layout(bar,true)
		var count := 1 if rank == 0 else 3
		check(bag.pockets.size() == count and not actor.can_move_pocket(Right,pocket+count), "no overflow into hidden pocket or thigh")
		var target: Vector2 = bar.buttons[pocket+count-1].get_global_rect().get_center()
		var docs := bag.item_at(Right)
		var hand: Vector2 = bar.buttons[Right].get_global_rect().get_center()
		actor.mana = 10
		await swipe(hand,target)
		check(docs != null and bag.pockets.back() == docs and actor.mana == 5,"touch deposit at %d" % rank)
		await mouse_drag(target,hand)
		check(bag.item_at(Right) == docs and actor.mana == 0, "withdraw at %d" % rank)
	unload_current_scene()
	await create_timer(0.55).timeout
	print("Inventory drag checks ", checks, " errors ", errors)
	quit(int(errors > 0))
