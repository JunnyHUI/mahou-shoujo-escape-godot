extends SceneTree

const Save := preload("res://factory/save_slots.gd")
const Binding := preload("res://player/restraint.gd")
const Gear := preload("res://factory/gear_marks.gd")
var checks := 0
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error("HUD: " + label)

func settle() -> void:
	for frame in 5:
		await process_frame

func tap(control: Control) -> void:
	var at := root.get_final_transform() * control.get_global_rect().get_center()
	for down in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await settle()

func point_at(at: Vector2, touch := false) -> void:
	var event := InputEventMouseMotion.new()
	event.device = InputEvent.DEVICE_ID_EMULATION if touch else 0
	event.position = at
	event.global_position = at
	event.relative = Vector2.RIGHT
	root.push_input(event, true)

func check_hover(panel, button: Button) -> void:
	point_at(button.get_global_rect().get_center())
	check(not panel.preview.visible, "brief pass does not open a preview")
	await create_timer(.25).timeout
	await settle()
	var preview = panel.preview
	check(preview.is_visible_in_tree() and preview.source == button and preview.heading.text == button.accessibility_name, "hover identifies " + button.accessibility_name)
	check(root.get_visible_rect().encloses(preview.get_global_rect()) and not preview.get_global_rect().intersects(button.get_parent().get_global_rect()), "preview clears action grid")
	check(root.gui_get_hovered_control() == button, "preview leaves button interactive")

func check_bar_icons(magic) -> void:
	for spell in magic.buttons:
		var info = magic.readouts[spell]
		var button: Button = magic.buttons[spell]
		var bounds := Rect2(Vector2.ZERO, button.size)
		check(not info.title.visible and not info.odds.visible and button.icon != null and button.accessibility_name == spell.resource_name, "named desktop glyph " + spell.resource_name)
		check(bounds.encloses(info.parts_box) and info.parts_box.has_area() and info.cost.is_visible_in_tree() and info.cost.text == str(spell.mana_cost), "visible desktop marks " + spell.resource_name)
		check(not info.parts_box.intersects(info.cost.get_rect()), "desktop method clears cost")
		if info.clock.visible:
			check(not info.clock.get_rect().intersects(info.parts_box), "timer clears casting method " + spell.resource_name)

func touch_layout(panel) -> void:
	point_at(Vector2(3,3), true)
	await settle()
	check(not panel.preview.visible and panel.spells.device.show_action_names, "touch dismisses hover and restores labels")

func check_layout(stage, panel, extent: Vector2i) -> void:
	root.content_scale_size = extent
	await settle()
	var screen := root.get_visible_rect()
	check(screen.size.is_equal_approx(Vector2(extent)), "logical viewport")
	var poses = panel.poses
	var bag = panel.bag
	var spells = panel.spells.actions
	var left := 0.0
	for block: Control in [poses, bag, panel.moves, spells]:
		var rect := block.get_global_rect()
		check(rect.position.x >= left and screen.encloses(rect), "distinct command block " + block.name)
		left = rect.end.x
	for pose: Button in poses.buttons.values():
		check(pose.size.x >= 120 and pose.size.y >= 54, "pose button " + pose.text)
		check(not pose.accessibility_name.is_empty() and pose.tooltip_text == pose.accessibility_name, "posture icon has name and hint")
	check(stage.minimap.get_global_rect().end.y < poses.global_position.y, "map clears raised poses")
	check(poses.buttons[stage.player.Posture.SITTING].global_position.y >= poses.buttons[stage.player.Posture.STANDING].get_global_rect().end.y, "poses in two rows")
	check(panel.moves.punch.size.y >= 100 and bag.manipulate.size.y >= 100 and bag.manipulate.size.x >= 80, "full-height attack and control")
	for slot in bag.Inventory.Slot.values():
		var button: Button = bag.buttons[slot]
		if button.visible:
			check(button.size.y >= 100 and button.size.x >= 64 and bag.panel_bounds.get_global_rect().encloses(button.get_global_rect()), "inventory slot " + str(slot))
			check(button.accessibility_name.begins_with(bag.inventory.slot_label(slot)) and button.tooltip_text.begins_with(bag.inventory.slot_label(slot)), "slot icon identifies location " + str(slot))
	check(panel.shift_home.get_global_rect().end.x <= panel.fold.global_position.x, "header clears fold toggle")
	check(not panel.anatomy.get_global_rect().intersects(panel.portrait.get_global_rect()), "portrait clears inspector")
	check(panel.portrait.get_global_rect().position.y >= panel.map_header.size.y - .01 and panel.portrait.get_global_rect().end.y <= panel.dock.position.y + .01, "portrait clears both bars")
	# Preserve the pre-redesign portrait size, including its separate flip control.
	var height := minf(extent.y - 171, (extent.x - roundf(extent.x*.65)) * .42 / .30)
	var flip := 40.0 if panel.portrait_flip.visible else 0.0
	var expected := Vector2(height * .30, minf(height, extent.y - 171 - flip))
	check(panel.portrait.size.distance_to(expected) < .05, "original portrait frame")
	for meter in [panel.endurance, panel.mana, panel.pleasure, panel.fall]:
		check(meter.tooltip_text == meter.caption and not meter.accessibility_description.is_empty(), "meter hint " + meter.caption)
	var slider: HSlider = panel.mana.limit
	var old_limit: float = stage.player.mana_refill_limit
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = slider.get_global_rect().get_center()
		click.pressed = down
		root.push_input(click, true)
	await settle()
	check(absf(stage.player.mana_refill_limit - slider.max_value * .5) <= 1.0, "mana marker tracks click on compact rail")
	stage.player.set_mana_refill_limit(old_limit)
	var magic = panel.spells
	magic.cast.grab_focus()
	await settle()
	check(panel.preview.is_visible_in_tree() and panel.preview.heading.text == magic.cast.accessibility_name, "focus reveals spell name")
	check(screen.encloses(panel.preview.get_global_rect()) and panel.preview.get_global_rect().end.y <= panel.dock.global_position.y, "focus hint clears dock")
	magic.cast.release_focus()
	await settle()
	check(not panel.preview.visible, "focus hint clears on release")
	check_bar_icons(magic)
	var before: float = panel.dock.size.x
	await tap(panel.fold)
	check(not panel.anatomy.visible and not panel.gear_surface.visible and panel.dock.size.x > before + 200, "fold gives map more space")
	check(panel.portrait.size.distance_to(expected) < .05, "fold keeps portrait dimensions")
	await tap(panel.portrait)
	check(paused and panel.sheet.backdrop.visible, "portrait still opens details when folded")
	await tap(panel.sheet.close_button)
	check(not paused and not panel.sheet.backdrop.visible and panel.fold.button_pressed, "close returns to folded field")
	await tap(panel.fold)
	check(panel.anatomy.visible and panel.dock.size.x == before, "restore map")
	await tap(panel.sheet.launcher)
	check(paused and panel.sheet.backdrop.visible, "all sites opens details")
	await tap(panel.sheet.close_button)

func clear_equipment(body) -> void:
	# Remove outer layers first so taking off rings or sleeves cannot relocate an inner piece.
	var slots: Array = body._worn.keys()
	slots.reverse()
	for slot in slots:
		body._remove_binding(slot)
	check(not body.has_bindings(), "clear equipment before fitting")

# Measure the visible text, not just the control's accessible name or the font's line padding.
func text_rect(label: Label) -> Rect2:
	var rect := label.get_global_rect()
	var points := label.get_theme_font_size("font_size")
	rect.position.y = rect.get_center().y - points * .5
	rect.size.y = points
	return rect

func check_caption(button: Button, label: Label, spell: Resource) -> Rect2:
	var name := spell.resource_name
	var rect := text_rect(label)
	var points := label.get_theme_font_size("font_size")
	var span := label.get_theme_font("font").get_string_size(label.tr(name), HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	check(label.is_visible_in_tree() and label.text == name and points >= 13, "visible full name " + name)
	check(label.size.x >= span and rect.has_area() and button.get_global_rect().encloses(rect), "name fits " + name)
	return rect

func check_bar_titles(magic) -> void:
	for spell in magic.buttons:
		var info = magic.readouts[spell]
		var title := check_caption(magic.buttons[spell], info.title, spell)
		var parts: Rect2 = info.parts_box
		parts.position += info.global_position
		check(not title.intersects(parts) and not title.intersects(info.cost.get_global_rect()), "spell marks clear " + spell.resource_name)
		for state: Label in [info.odds, info.clock]:
			if state.visible:
				var mark := text_rect(state)
				check(not mark.intersects(title) and not mark.intersects(parts), "state clears " + spell.resource_name)

func check_unlock_row(stage, panel) -> void:
	var actor = stage.player
	var sheet = panel.sheet
	var previous = actor.body.primary_family
	actor.body.primary_family = Binding.Family.LEATHER
	actor.body.equip_binding(&"mid_calf", Binding.Kind.BELT, false, true)
	sheet._select(&"mid_calf")
	var hands := [actor.Inventory.Slot.RIGHT_HAND, actor.Inventory.Slot.LEFT_HAND]
	await settle()
	check_caption(sheet.unlock_spell, sheet.unlock_title, actor.unlock_spell())
	for hand in hands:
		var height = actor.held_height(hand)
		check(actor.inventory.receive(stage.Loot.restraint_key(), hand, height, height), "key fixture")
		await settle()
		check(sheet.tool_buttons[hand].is_visible_in_tree() and sheet.unlock_spell.size.x < 160, "physical key shares row")
		var title := check_caption(sheet.unlock_spell, sheet.unlock_title, actor.unlock_spell())
		title.position -= sheet.unlock_spell.global_position
		check(not title.intersects(sheet._unlock_icon) and not title.grow(7).has_point(sheet._unlock_parts), "key glyph and method clear name")
		check(not title.intersects(Rect2(sheet._unlock_jewel - Vector2(6,7), Vector2(32,14))), "cost clears name")
	check(sheet.struggle.text == "挣扎" and sheet.slip.text == "滑脱", "touch action labels")
	await check_hover(panel, sheet.unlock_spell)
	check(not sheet.unlock_title.visible and sheet._unlock_icon.has_area() and not sheet._unlock_icon.has_point(sheet._unlock_jewel), "desktop unlock costs clear key")
	check(sheet.struggle.text.is_empty() and sheet.struggle.icon != null and sheet.slip.text.is_empty() and sheet.slip.icon != null, "desktop action glyphs")
	await check_hover(panel, sheet.tool_buttons[hands.front()])
	await check_hover(panel, sheet.struggle)
	await check_hover(panel, sheet.slip)
	await touch_layout(panel)
	check_caption(sheet.unlock_spell, sheet.unlock_title, actor.unlock_spell())
	for hand in hands: actor.inventory.remove_at(hand)
	actor.body._remove_binding(&"mid_calf")
	actor.body.primary_family = previous
	await settle()

func check_full_bar() -> void:
	var stage = load(ProjectSettings.get_setting_with_override("application/run/play_scene")).instantiate()
	var actor = stage.get_node("Player")
	actor.build.loadout.assign(actor.Talents.OPTIONS)
	actor.build.points = Vector3i(2,1,9)
	root.add_child(stage)
	current_scene = stage
	await physics_frame
	var panel = stage.get_node("Overlay/Location").console
	var magic = panel.spells
	clear_equipment(actor.body)
	await settle()
	check(actor.unlock_spell() == actor.Talents.REMOTE and magic.buttons.size() == actor.Talents.OPTIONS.size() + 2, "every optional spell on the bar")
	check_bar_icons(magic)
	await check_hover(panel, magic.unlock)
	check(panel.preview.tag.text.contains(str(actor.unlock_spell().mana_cost)) and panel.preview.facts.text.contains("成功率"), "desktop spell details include cost and chance")
	await touch_layout(panel)
	check_bar_titles(magic)
	await check_unlock_row(stage,panel)
	actor.body.equip_binding(&"thigh_root")
	await settle()
	var positions := {}
	for spell in magic.buttons:
		positions[spell] = magic.readouts[spell].title.get_global_rect()
	actor.pleasure.value = actor.pleasure.maximum * .634
	await settle()
	check(magic.readouts[actor.PERCEPTION].odds.visible, "compact success chance")
	check_bar_titles(magic)
	actor.mana = 0
	for spell in magic.buttons: actor._start_cooldown(spell.resource_path, 12)
	actor.invisible_cooldown = 12
	await settle()
	check(magic.readouts[actor.PERCEPTION].clock.visible and magic.cast.disabled, "compact cooldown")
	check_bar_titles(magic)
	for spell in magic.buttons:
		check(magic.readouts[spell].title.get_global_rect() == positions[spell], "stable name during cooldown " + spell.resource_name)
	await check_hover(panel, magic.cast)
	check_bar_icons(magic)
	check(not panel.preview.reason.text.is_empty() and magic.readouts[actor.PERCEPTION].cooldown_fraction > 0, "disabled hover and cooldown ring")
	check(actor.casting == null, "hover does not cast")
	point_at(Vector2(3,3))
	await settle()
	check(not panel.preview.visible, "pointer exit clears preview")
	unload_current_scene()

func check_spell_marks(actor, magic) -> void:
	var original: float = actor.mana
	var spell = actor.PERCEPTION
	var info = magic.spell_readout(spell)
	check(info.title.text == spell.resource_name and info.title.visible, "spell name without hover")
	check(info.mouth.required and info.hands.required and not info.require_both, "either casting method")
	check(info.parts_box.has_area() and not info.title.get_rect().intersects(info.parts_box.grow(-3)), "casting marks clear title")
	check(info.cost.text == str(spell.mana_cost) and magic.cast.tooltip_text.is_empty(), "numeric cost and no repeated popup")
	actor.mana = spell.mana_cost - 1
	await settle()
	check(info.low_mana and magic.cast.disabled, "missing mana before press")
	await tap(magic.cast)
	check(actor.casting == null and actor.mana < spell.mana_cost and info._intensity > 0.0, "blocked tap highlights cost without casting")
	var denied = actor.get_node("../Overlay/Location").event_log.entries.back()
	check(denied.compact() and denied.cue == &"blocked" and denied.brief == "魔力不足" and spell.resource_name in denied.words, "blocked spell tap shows reason and keeps spell in history")
	actor.mana = spell.mana_cost
	await settle()
	check(not info.low_mana and not magic.cast.disabled, "exact mana restores action")
	actor.mana = original

func check_field_actions(stage, hud) -> void:
	var p = stage.player
	var spell = p.unlock_spell()
	var prompt = hud.nudge_prompt
	var readout = hud.console.spells.spell_readout(spell)
	var mana: float = p.mana
	p.mana = spell.mana_cost - 1
	await settle()
	hud._alternate_prompt(stage.cell_gate,-1,true)
	check(prompt.visible and prompt._unlock == readout and readout.low_mana and prompt._key.is_empty(), "lock prompt shares blocked mana state")
	check(prompt.text == spell.resource_name and prompt._icon != null and readout.summary_text in prompt.accessibility_description, "lock prompt keeps cost and chance off the action name")
	p.mana = spell.mana_cost
	await settle()
	hud._alternate_prompt(stage.cell_gate,-1,true)
	check(not readout.low_mana and prompt.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "lock prompt restored at exact cost")
	prompt.present(hud.input_device,"移到身侧",true)
	check(prompt._hold and not prompt._unlock and prompt._detail.is_empty() and "长按" in prompt.accessibility_name, "hold hint replaces spell and clears cost")
	p.mana = mana
	var log = hud.event_log
	log.spell_result(spell,spell.Result.SUCCESS,0)
	var cast = log.entries.back()
	check(cast.icon and cast.brief == spell.resource_name and cast.words.contains("施放了"), "spell toast has a short title and full history")
	log.spell_result(spell,spell.Result.SUCCESS,0)
	check(log.entries.back() == cast and cast.short_text().ends_with("×2"), "repeated toast stacks without losing history")
	log._review()
	check(log.expanded and log._page().back() == cast and log.list.visible, "history retains expanded record")
	log._review()
	log.record("第一行\n第二行", &"info", "很长的道具名称".repeat(6), cast.icon)
	var long_row = log.entries.back()
	check(not long_row.compact() and long_row.row_height(false) > 32, "long briefs use wrapped full text")
	log.record("相同结果", &"info", "第一件", cast.icon)
	log.record("相同结果", &"info", "第二件", cast.icon)
	check(log.entries.back().count == 1, "distinct summaries cannot merge")
	p.action_reported.emit("你迈开了步子", &"walk")
	check(log.entries.back().brief == "第二件", "ignore movement spam")

func check_grid(panel, expected: Array) -> void:
	var area: Rect2 = panel.worn_grid.get_global_rect()
	var in_sheet: bool = panel.sheet.backdrop.is_visible_in_tree()
	var rail: Control = panel.sheet.region_home if in_sheet else panel.anatomy
	var actions: Control = panel.sheet.studio if in_sheet else panel.gear_surface
	check(rail.get_global_rect().grow(.01).encloses(area) and root.get_visible_rect().encloses(area), "grid fits visible host")
	check(not area.intersects(panel.sheet.effects.get_global_rect()) and not area.intersects(actions.get_global_rect()), "grid clears effects and actions")
	var occupied: Dictionary[StringName, Rect2] = {}
	for slot in expected:
		var button: Button = panel.quick_slots.get(slot)
		check(button != null and button.is_visible_in_tree(), "visible shortcut " + slot)
		if not button: continue
		var rect := button.get_global_rect()
		check(area.grow(.01).encloses(rect), "grid contains " + slot)
		check(rect.size.x >= 54 and rect.size.y >= 26, "shortcut dimensions %s %s" % [slot, rect.size])
		for other in occupied:
			if rect.intersects(occupied[other]):
				check(false, "overlapping shortcuts %s and %s" % [slot, other])
		occupied[slot] = rect

func check_dense(body, panel, family: Binding.Family) -> void:
	clear_equipment(body)
	body.primary_family = family
	var rope := family == Binding.Family.ROPE
	for slot in [&"eyes", &"mouth", &"neck"] + body.LIMBS[1]:
		body.equip_binding(slot)
	body.equip_binding(&"wrist", Binding.Kind.HANDCUFFS)
	body.equip_binding(Binding.TAPE_HANDS[0])
	body.equip_binding(Binding.TAPE_OUTER)
	if rope:
		check(body.equip_upper_rope(Binding.Upper.Front.BOX, Binding.Upper.Back.STRAIGHT), "straight upper rope under sleeve")
	else:
		for slot in Binding.Upper.CHEST_ANCHORS + [&"below_elbow", &"mid_forearm"]:
			body.equip_binding(slot)
	body.equip_binding(&"nipples", Binding.Kind.TENSION_RING)
	body.equip_binding(&"nipples")
	for i in 3:
		body.equip_egg(&"anus_inner" if i == 1 else &"vagina_inner")
	body.equip_binding(&"vagina_outer")
	body.equip_binding(&"armbinder", Binding.Kind.REINFORCED_ARMBINDER, false, true)
	body.equip_binding(Binding.SUIT_FRONT)
	check(body.add_lock(Binding.SUIT_BACK), "lock rear zipper independently")
	await settle()
	# Both zipper contacts and both sites covered by one belt must remain selectable.
	var expected: Array = panel.sheet.points.keys().filter(body.is_worn)
	print("FIELD GRID ", "rope" if rope else "leather", " ", expected.size(), " sites, ", panel.worn_slots.size(), " shortcuts")
	check(expected.size() == (34 if rope else 33), "dense fixture coverage")
	check(panel.worn_slots.size() == expected.size() and expected.all(panel.worn_slots.has), "all occupied sites listed")
	var grid = panel.worn_grid
	check(grid.icon_mode(), "dense field keeps site names out of the grid")
	var original: StringName = panel.sheet.selected
	for point in [&"above_knee",&"armbinder_wrist_band"]:
		var row: Button = panel.quick_slots[point]
		row.grab_focus()
		await settle()
		check(grid.hint.text == panel.sheet.names_by_point[point] and row.accessibility_name.contains(grid.hint.text), "focus identifies the site " + point)
		check(panel.sheet.selected == original, "preview preserves targeted equipment")
		check(grid.hint.get_theme_font("font").get_string_size(grid.hint.text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x <= grid.hint.size.x, "site preview fits the header")
	panel.quick_slots[&"armbinder_wrist_band"].release_focus()
	check(grid.hint.text.is_empty(), "clear site preview on focus exit")
	var parent: Node = panel.worn_grid
	while parent and parent != panel:
		check(not parent is ScrollContainer, "no scroll container around shortcuts")
		parent = parent.get_parent()
	check_grid(panel, expected)
	var initial := {}
	for point in expected:
		initial[point] = panel.quick_slots[point].get_global_rect()
	for slot in [&"toes", &"mouth", &"armbinder_upper_band", &"egg_3", Binding.SUIT_FRONT, Binding.SUIT_BACK]:
		if not panel.quick_slots.has(slot): continue
		await tap(panel.quick_slots[slot])
		check(not paused and panel.sheet.selected == slot, "select dense shortcut " + slot)
		for point in expected:
			check(panel.quick_slots[point].get_global_rect() == initial[point], "stable shortcut after selecting %s: %s" % [slot, point])
		check_grid(panel, expected)
	var sheet = panel.sheet
	# A newly fitted motor can briefly lock the player, including the equipment shortcut.
	for tick in Engine.physics_ticks_per_second:
		if sheet.actor.vibration_pause_left <= 0.0: break
		await physics_frame
	check(not sheet.actor.locked, "player can open equipment after motor startup")
	await tap(sheet.launcher)
	check(paused and sheet.equipped_home.is_visible_in_tree() and panel.worn_grid.get_parent() == sheet.equipped_home, "inspect all equipped sites")
	check(not grid.icon_mode(), "expanded equipment keeps names for lookup")
	check(root.get_visible_rect().encloses(sheet.sheet.get_global_rect()), "dense equipment sheet fits screen")
	check_grid(panel, expected)
	await tap(panel.quick_slots[&"ankle"])
	check(sheet.selected == &"ankle" and sheet.all_button.button_pressed and sheet.equipped_home.is_visible_in_tree(), "select without leaving overview")
	await tap(sheet.region_buttons[sheet.part_region[&"ankle"]])
	check(sheet.points[&"ankle"].is_visible_in_tree() and sheet.selected == &"ankle" and not panel.worn_grid.is_visible_in_tree(), "region remembers last selection")
	await tap(sheet.all_button)
	check(sheet.selected == &"ankle" and sheet.equipped_home.is_visible_in_tree(), "return to overview")
	await tap(sheet.close_button)
	check(not paused and panel.worn_grid.get_parent() == panel.anatomy_list, "restore field controls")
	for slot in expected:
		check(panel.quick_slots[slot].get_global_rect() == initial[slot], "field shortcut restored " + slot)

func run() -> void:
	for kind in Binding.Kind.values():
		check(Gear.ByKind.has(kind), "equipment glyph for " + str(kind))
	for mark in Gear.Mark.values():
		var icon := Gear.texture(mark)
		check(Rect2(Vector2.ZERO, icon.atlas.get_size()).encloses(icon.region), "glyph within atlas " + str(mark))
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	seed(31416)
	var debug := OS.get_cmdline_user_args().has("debug")
	var scene: String = Save.DEBUG_MAP if debug else ProjectSettings.get_setting_with_override("application/run/play_scene")
	change_scene_to_file(scene)
	await scene_changed
	await physics_frame
	var stage = current_scene
	var hud = stage.get_node("Overlay/Location")
	var panel = hud.console
	for extent in [Vector2i(1440,900),Vector2i(1600,900)]:
		await check_layout(stage, panel, extent)
	var actor = stage.player
	var body = actor.body
	clear_equipment(body)
	await settle()
	check(panel.worn_slots.is_empty() and not panel.gear_surface.visible, "empty equipment")
	check_bar_titles(panel.spells)
	await check_unlock_row(stage,panel)
	await check_spell_marks(actor, panel.spells)
	await check_field_actions(stage,hud)
	var bar = panel.bag
	var pos: Vector2 = bar.manipulate.global_position
	await tap(bar.manipulate)
	check(bar.manipulate.button_pressed, "enable control")
	await tap(bar.manipulate)
	check(not bar.manipulate.button_pressed, "disable control")
	var left = actor.Inventory.Slot.LEFT_HAND
	var height = actor.held_height(left)
	var item = stage.Loot.tool(4)
	check(actor.inventory.receive(item, left, height, height), "receive tool")
	actor.inventory.select(left)
	await settle()
	check(bar.manipulate.global_position == pos and bar.caption.is_visible_in_tree(), "tray does not move control")
	for action in [bar.discard,bar.transfer]:
		check(action.is_visible_in_tree() and action.size.x >= 56 and action.size.y >= 48 and action.text.length() <= 2 and not action.accessibility_name.is_empty(), "tray action keeps hit area and purpose")
	check(bar.item_row.get_global_rect().end.y <= pos.y and panel.field_corner().y <= bar.item_row.global_position.y, "tray clears slots and speech")
	await tap(bar.caption)
	check(paused and hud.detail_window.item == item, "tray opens selected item")
	await tap(hud.detail_window.close_button)
	for slot in [&"mid_thigh", &"ankle"]:
		body.equip_binding(slot)
	var entry = hud.event_log.entries.back()
	check(entry.brief == panel.sheet.names_by_point[&"ankle"] and entry.icon != null and entry.words.contains(body.binding_at(&"ankle").display_name), "new fitting condenses to site and gear icon")
	var gain = hud.value_feedback.changes.back()
	check(gain.kind == hud.value_feedback.Kind.EQUIPMENT and gain.icon != null and gain.text == "+2", "two fittings share one floating count")
	await settle()
	check(panel.worn_slots.size() == 2 and panel.gear_surface.visible, "equipped list tracks actual sites")
	var chosen: StringName = &"ankle" if panel.sheet.selected == &"mid_thigh" else &"mid_thigh"
	await tap(panel.quick_slots[chosen])
	check(panel.sheet.selected == chosen and not paused, "select equipped site on field")
	check(panel.equipment_marks.level == body.binding_at(chosen).level and panel.equipment_meta.text == panel.sheet.names_by_point[chosen], "selected item level and location")
	var meter = panel.sheet.struggle_meter
	var before: Rect2 = meter.get_global_rect()
	meter.grab_focus()
	await settle()
	check(meter.details.is_visible_in_tree() and meter.get_global_rect() == before and not meter.caption.visible, "focus reveals durability without shifting actions")
	meter.release_focus()
	await tap(panel.quick_slots[chosen])
	check(paused and panel.sheet.backdrop.visible and panel.sheet.selected == chosen, "repeat opens same site")
	check(not panel.worn_grid.icon_mode() and panel.worn_grid.diagram_bounds.has_area() and panel.sheet.studio.is_visible_in_tree(), "sparse equipment diagram and preview")
	check_grid(panel,panel.worn_slots)
	await tap(panel.sheet.struggle)
	var trial = hud.get_node("StruggleTrial")
	check(not paused and trial.shade.is_visible_in_tree() and trial.target_slot == chosen, "start trial from equipped site")
	check(panel.worn_grid.is_visible_in_tree() and panel.gear_surface.is_visible_in_tree(), "field equipment stays visible during trial")
	await tap(trial.close_button)
	await tap(trial.close_button)
	check(paused and panel.sheet.equipped_home.is_visible_in_tree() and panel.sheet.selected == chosen, "trial returns to selected equipment")
	await tap(panel.sheet.region_buttons[panel.sheet.part_region[&"eyes"]])
	await tap(panel.sheet.points[&"eyes"])
	check(panel.sheet.site_preview.is_visible_in_tree() and not panel.sheet.studio.visible and panel.sheet.selected == &"eyes", "empty site shows location only")
	await tap(panel.sheet.close_button)
	check(not paused and not panel.sheet.backdrop.visible, "back to play")
	root.content_scale_size = Vector2i(1440,900)
	for family in [Binding.Family.LEATHER, Binding.Family.ROPE]:
		await check_dense(body, panel, family)
	unload_current_scene()
	await create_timer(.6).timeout
	await check_full_bar()
	await create_timer(.6).timeout
	print("FIELD LAYOUT ",checks," checks ",errors," errors")
	quit(int(errors > 0))
