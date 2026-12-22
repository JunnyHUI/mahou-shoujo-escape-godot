extends Control

const Keys := preload("res://factory/key_bindings.gd")

const Feet := preload("res://factory/raised_feet.gd")
const Portrait := preload("res://factory/portrait_panel.gd")
const BuildMode := preload("res://factory/build_mode.gd")
static var reveal_hook := false
const FontFace := preload("res://factory/art/fonts/body.otf")
const FIELD := Vector2(1100, 620)
const LIFT_RANGE := 60.0
const MID_HOOK_Y := 309.0
const ZIP_REST_Y := MID_HOOK_Y + 24.0
var pin := Vector2(692, MID_HOOK_Y)
const GOLD := Color("#ffda90")
const MINT := Color("#8ff2dc")
const PAPER := Color("#ebeeff")
const INK := Color("#101624")
const EDGE := Color("#586686")
const Motion := preload("res://factory/portrait_motion.gd")
const HookClip := preload("res://factory/art/qte/armbinder_hook.res")
# Shared source paths belong to the immutable hook clip. Phase and gain are per trial.
static var _head_path: PackedVector2Array
static var _shoulder_path: PackedVector2Array
static var _hip_path: PackedVector2Array
var _frame := 0.0
var _bend_materials: Array[ShaderMaterial] = []
var _contact_y := 0.0
const Hook := preload("res://pixel_top/thin_hook.gd")

class Contact:
	var slot: StringName
	var zipper: bool
	var base_radius: float
	var radius: float
	var anchor: Vector2
	var path: PackedVector2Array
	var aim := Vector2.ZERO
	var previous := Vector2.ZERO
	var enabled := false
	var armed := false

	func hit(pin: Vector2, start: Vector2, end: Vector2) -> bool:
		if not enabled: return false
		if not zipper:
			return Geometry2D.get_closest_point_to_segment(pin, start, end).distance_to(pin) <= radius
		if absf(end.x - pin.x) > radius:
			armed = false
		elif end.y <= pin.y - radius:
			armed = true
		return armed and end.y >= pin.y and start.y < pin.y

var actor
var hook
var hud
var reference_item
var reference_slot := &"armbinder"
var back: bool
var points: Dictionary[StringName, Contact] = {}
const Monitor := preload("res://factory/trial_monitor.gd")
var monitor := Monitor.new()
var world_copy: BackBufferCopy:
	get: return monitor.world_copy
var _area: Rect2
var _reveal: Rect2
var _exit: Rect2
var _motion_scale := 1.0
var field: Control
var hook_symbol: Control
var portrait: Portrait
var feet: Feet
var _model: Control
var marks: Control
var x := 360.0
var lift := 0.0
var hop := 0.0
var hop_dx := 0.0
var bob := 0.0
var finished := false
var _feed_index: int
var _held := {}
var _released_mask := 0
var _stick_released := false
var _stride_phase := 0.0
var _stride_weight := 0.0
var _speed := 0.0
var _hopping := false
var _cooldown := 0.0
var _controls: Array[Rect2] = []

func begin(player, source) -> bool:
	if player.get_tree().paused or player.locked or player.restraint_controls or player.escape.target \
			or player.posture_target >= 0:
		return false
	reference_slot = source.first_available(player)
	if reference_slot == &"": return false
	actor = player
	hud = actor.get_node("../Overlay/Location")
	if reference_slot in Hook.Binding.FOOT_HOOKS:
		feet = Feet.new()
	elif reference_slot in actor.body.SHOULDERS:
		back = actor.marker.to_local(source.interaction_point()).y >= 0.0
		# Keep the rear sleeve animation registered to its zipper, even when locked.
		if back and actor.body.is_worn(&"armbinder"): reference_slot = &"armbinder"
	else:
		back = actor.body.binding_at(reference_slot).hook_target(reference_slot).back
	reference_item = actor.body.binding_at(reference_slot)
	hook = source
	if source.mount_height == source.Height.HIGH: pin.y = MID_HOOK_Y - LIFT_RANGE
	elif source.mount_height == source.Height.LOW: pin.y = MID_HOOK_Y + LIFT_RANGE
	if feet:
		# Keep the raised feet above the action feed and within a short supine scoot.
		x = 560.0
	else:
		lift = 1.0 if actor.body.wearing_heels else (0.0 if actor.posture == actor.Posture.STANDING else -1.0)
	hud.hook_trial = self
	hud.set_restraint_controls(true)
	hud.door_prompt.hide()
	monitor.watch(hud)
	hud.add_child(self)
	hud.move_child(self, hud.event_log.get_index())
	_feed_index = hud.action_feed.get_index()
	hud.move_child(hud.action_feed, get_index())
	actor.external_qte_release = _release_controls
	actor.actions_interrupted.connect(_close)
	actor.body.equipment_changed.connect(_refresh_portrait)
	return true

func _refresh_portrait() -> void:
	if finished: return
	if actor.body.binding_at(reference_slot) != reference_item or actor.body.covered_by_suit(reference_slot):
		_close()
		return
	if feet:
		feet.show_equipment(actor.body)
	else:
		portrait.show_equipment(actor.body)
		portrait.show_facing(actor.body, reference_slot, Portrait.Facing.BACK if back else Portrait.Facing.FRONT)
	var motion: Motion = feet if feet else portrait.armbinder_motion
	var local := Transform2D.IDENTITY
	if motion:
		_motion_scale = motion.scale.x
	else:
		var layer := portrait.figure
		if back: layer = portrait.rope_back if reference_item.upper_rope else portrait.suit_back
		local = layer.get_transform() * layer.surface.get_transform()
		_motion_scale = local.x.length()
		_contact_y = reference_item.hook_target(reference_slot, back).anchor.y
		_bend_materials.clear()
		if back:
			_bend_materials.append(layer.surface.material)
		else:
			_bend_materials.append_array(portrait.front_materials)
		if _shoulder_path.is_empty():
			_head_path = Motion.clip_path(HookClip, Vector2(755, 320))
			_shoulder_path = Motion.clip_path(HookClip, Vector2(755, 652))
			_hip_path = Motion.clip_path(HookClip, Vector2(755, 1720))
	for slot: StringName in Hook.SLOTS:
		if (feet != null) != (slot in Hook.Binding.FOOT_HOOKS): continue
		var item = actor.body.binding_at(slot)
		var spec: Dictionary = item.hook_target(slot, back) if item else {}
		if spec.is_empty() or spec.back != back or actor.body.covered_by_suit(slot):
			points.erase(slot)
			continue
		if points.has(slot): continue
		var contact := Contact.new()
		contact.slot = slot
		contact.zipper = item.ZIPPERS.has(item.kind)
		contact.base_radius = spec.radius
		if not motion:
			contact.anchor = local * spec.anchor
		else:
			contact.path = motion.track_anchor(spec.anchor)
			contact.anchor = motion.transform * spec.anchor
		points[slot] = contact

func _sync_conditions() -> bool:
	var hopping: bool = actor.uses_standing_hop()
	if hopping != _hopping:
		_hopping = hopping
		hop = 0.0
		_cooldown = 0.0
		_stride_weight = 0.0
	_speed = actor.movement_speed(not _hopping and not actor.uses_scoot(), actor.base_move_speed())
	var active := false
	for slot: StringName in points:
		var contact := points[slot]
		contact.enabled = hook.available(actor, slot)
		active = active or contact.enabled
		if not contact.enabled: contact.armed = false
		var bonus := 0.0 if contact.zipper else 0.5 * clampi(actor.dexterity_at(contact.slot), 0, 20)
		contact.radius = (contact.base_radius + bonus) * _motion_scale
	return active

func _ready() -> void:
	clip_contents = true
	field = Control.new()
	field.size = FIELD
	field.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(field)
	field.draw.connect(_draw_field)
	if feet:
		_model = Control.new()
		_model.mouse_filter = MOUSE_FILTER_IGNORE
		_model.add_child(feet)
		feet.scale = Vector2.ONE * 0.32
	else:
		portrait = Portrait.new()
		portrait.armbinder_clip = HookClip
		portrait.framed = false
		portrait.size = Vector2(530, 1050)
		if back and reference_item.upper_rope: portrait.size.y = 650
		elif back and reference_item.is_sleeve: portrait.size.y = 470
		_model = portrait
	field.add_child(_model)
	_refresh_portrait()
	_model.set_process(false)
	hook_symbol = Control.new()
	hook_symbol.mouse_filter = MOUSE_FILTER_IGNORE
	hook_symbol.size = FIELD
	field.add_child(hook_symbol)
	hook_symbol.draw.connect(_draw_hook)
	marks = Control.new()
	marks.mouse_filter = MOUSE_FILTER_IGNORE
	marks.size = FIELD
	field.add_child(marks)
	marks.draw.connect(_draw_marks)
	_order_hook()
	_sync_conditions()
	for pos in [142, 264, 610, 732]:
		_controls.append(Rect2(pos, 542, 110, 62))
	add_child(monitor)
	hud.resized.connect(_layout)
	hud.console.map_header.resized.connect(_layout)
	hud.console.dock.item_rect_changed.connect(_layout)
	_layout()
	_pose(0.0)

func _layout() -> void:
	if finished: return
	var dock: Control = hud.console.dock
	position = Vector2(0, hud.console.map_header.size.y)
	size = Vector2(dock.size.x, hud.size.y - position.y)
	if size.x <= 0 or size.y <= 0: return
	# Keep the anchor and hit tests in portrait coordinates on every aspect ratio.
	var zoom := minf(size.x / 900.0, size.y / FIELD.y)
	field.scale = Vector2.ONE * zoom
	hud.event_log.play_inset = 68.0 * zoom
	# Leave the right side clear for the pin and the lower edge for touch controls.
	hud.action_feed.play_corner = Vector2(366, position.y + size.y - 95.0 * zoom)
	field.position = Vector2((size.x - FIELD.x * zoom) * 0.5, size.y - FIELD.y * zoom)
	_area = Rect2(-field.position / zoom, size / zoom)
	if feet:
		var old_y := pin.y
		pin.y = _area.position.y + (232.0 if hook.mount_height == Hook.Height.LOW else 195.0)
		# Resizing moves the whole trial. Do not sweep a hit through the pin.
		for contact: Contact in points.values():
			contact.aim.y += pin.y - old_y
	_exit = Rect2(_area.end.x - 74, _area.position.y, 74, 68)
	_reveal = Rect2(_exit.position + Vector2(-250, 10), Vector2(150,48))
	monitor.position = (Vector2(16, 85) * zoom).round()
	monitor.fit(hud, Vector2(192,142) * zoom)
	field.queue_redraw()
	marks.queue_redraw()

func _label(canvas: Control, at: Vector2, text: String, width: float, px: int, color: Color = PAPER, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	canvas.draw_string(FontFace, at, text, align, width, px, color)

func _draw_field() -> void:
	Monitor.draw_bay(field, _area, _area.position.y + 68.0, 525.0)

static func hook_in_front(back: bool) -> bool:
	return not back or (BuildMode.allows_tools() and reveal_hook)

func _order_hook() -> void:
	# Only change the draw order. Keep the same contact point and motion.
	field.move_child(hook_symbol, 1 if hook_in_front(back) or actor.build.skill(&"eye")>=1 else 0)
	marks.queue_redraw()

func _toggle_reveal() -> void:
	if BuildMode.allows_tools() and back:
		reveal_hook = not reveal_hook
		_order_hook()

func _draw_hook() -> void:
	var base := pin + Vector2(-4,6)
	hook_symbol.draw_circle(base, 8, Color("#101624"), true, -1.0, true)
	hook_symbol.draw_arc(base, 7, 0, TAU, 24, EDGE, 1.5, true)
	var hook_path := PackedVector2Array([base, base+Vector2(0,4), pin+Vector2(0,10), pin])
	hook_symbol.draw_polyline(hook_path, INK, 5, true)
	hook_symbol.draw_polyline(hook_path, PAPER, 2.5, true)
	hook_symbol.draw_circle(pin, 2, GOLD, true, -1.0, true)

func _draw_marks() -> void:
	var origin := _area.position
	marks.draw_rect(Rect2(origin+Vector2(16,22),Vector2(3,24)), GOLD)
	_label(marks, origin+Vector2(31,43), ("后颈拉链" if back else "前颈拉链") if reference_slot in Hook.Binding.SUIT_ZIPS else "使用挂钩", 218, 24, GOLD)
	var touch: bool = hud.input_device.using_touch
	if BuildMode.allows_tools() and back:
		marks.draw_rect(_reveal, Color("#20494b") if reveal_hook else Color("#242e4a"))
		marks.draw_rect(_reveal, MINT if reveal_hook else EDGE, false, 1)
		var caption := ("✓  " if reveal_hook else "") + "显示挂钩" + ("" if touch else "  " + Keys.label(&"reveal"))
		_label(marks, _reveal.position+Vector2(0,31), caption, _reveal.size.x, 18, MINT if reveal_hook else PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_label(marks, _exit.position+Vector2(-78,41), "足部" if feet else ("背面" if back else "正面"), 74, 18, Color("#b6bfdc"))
	var center := _exit.get_center()
	for d in [Vector2(10,10),Vector2(10,-10)]:
		marks.draw_line(center-d, center+d, PAPER, 2.5, true)
	for slot: StringName in points:
		var contact := points[slot]
		var at := contact.aim
		var r := contact.radius
		marks.draw_arc(at, r, 0, TAU, 32, Color(INK, 0.92), 3.5, true)
		if contact.enabled:
			marks.draw_arc(at, r, 0, TAU, 32, MINT if contact.armed else GOLD, 1.8, true)
			if contact.armed:
				var tip := at + Vector2(0, r + 10)
				var arrow := PackedVector2Array([tip + Vector2(-6,-5), tip, tip + Vector2(6,-5)])
				marks.draw_polyline(arrow, INK, 5.0, true)
				marks.draw_polyline(arrow, MINT, 2.5, true)
		else:
			for i in 4:
				var angle := i * PI / 2.0
				marks.draw_arc(at, r, angle, angle + PI/3.0, 8, Color("#bbc3d4"), 1.3, true)
	var labels := ["←","→","↑","↓"]
	if not touch:
		for i in labels.size(): labels[i] = Keys.label(Keys.Movement[i]) + "  " + labels[i]
	for i in _controls.size():
		var r := _controls[i]
		var held := _down(i)
		marks.draw_rect(r, Color("#4b577c") if held else Color("#242e4a"))
		marks.draw_rect(r, GOLD if held else EDGE, false, 2)
		_label(marks, r.position + Vector2(0,37), labels[i], r.size.x, 21, PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	for i in 2:
		_label(marks, Vector2(_controls[i*2+1].end.x+16,580), ["蹦跳" if _hopping else "移动","抬腿 / 放低" if feet else "起身 / 蹲下"][i], 160, 18, Color("#c5cce5"))

func _release_controls() -> bool:
	if finished: return false
	var mask := 0
	for i in 4:
		if _down(i): mask |= 1 << i
	var stick := not _stick_released and not Input.get_connected_joypads().is_empty() and not _stick_direction().is_zero_approx()
	if mask == 0 and not stick: return false
	_released_mask |= mask
	_stick_released = _stick_released or stick
	marks.queue_redraw()
	return true

func _down(i: int) -> bool:
	return not (_released_mask & (1 << i)) and _raw_down(i)

func _stick_direction() -> Vector2:
	return Input.get_vector("move_west","move_east","move_north","move_south")

func _raw_down(i: int) -> bool:
	return _held.values().has(i) or Input.is_action_pressed(Keys.Movement[i])

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held.clear()
		_released_mask = 0
		_stick_released = false

func _refresh_releases() -> void:
	if not _released_mask: return
	for i in 4:
		if _released_mask & (1 << i) and not _raw_down(i):
			_released_mask &= ~(1 << i)

func _press_at(index: int, local: Vector2) -> void:
	_held.erase(index)
	for i in _controls.size():
		if _controls[i].has_point(local):
			_held[index] = i
			break

func _input(event: InputEvent) -> void:
	# The clock remains a normal GUI button. Don't consume its pointer events.
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		var clock: Button = hud.event_log.toggle
		if clock.is_visible_in_tree() and clock.get_global_rect().has_point(event.position):
			if not event.pressed:
				_held.erase(event.index if event is InputEventScreenTouch else -1)
			return
	get_viewport().set_input_as_handled()
	if finished: return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_B):
		_close()
	elif event is InputEventScreenDrag:
		_press_at(event.index, field.get_global_transform_with_canvas().affine_inverse() * event.position)
	elif event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		var index: int = event.index if event is InputEventScreenTouch else -1
		var local: Vector2 = field.get_global_transform_with_canvas().affine_inverse() * event.position
		if not event.pressed or event.canceled:
			_held.erase(index)
			_refresh_releases()
		elif _exit.has_point(local):
			_close()
		elif _reveal.has_point(local):
			_toggle_reveal()
		else:
			_press_at(index, local)
	elif event is InputEventKey and not event.pressed:
		_refresh_releases()
	elif event is InputEventKey and event.pressed:
		if not event.echo and Keys.matches(event, &"reveal"): _toggle_reveal()
		if Keys.matches(event, &"posture_stand"): lift = 0.0
		if Keys.matches(event, &"posture_crouch"): lift = -1.0

func _process(delta: float) -> void:
	if finished: return
	_refresh_releases()
	var direction := float(_down(1)) - float(_down(0))
	var vertical := float(_down(2)) - float(_down(3))
	if not Input.get_connected_joypads().is_empty():
		var stick := _stick_direction()
		if _stick_released:
			_stick_released = not stick.is_zero_approx()
			stick = Vector2.ZERO
		if direction == 0.0: direction = stick.x
		if vertical == 0.0: vertical = -stick.y
	advance(minf(delta,0.05), direction, vertical)

func advance(dt: float, direction: float, vertical: float) -> void:
	if finished: return
	if actor.locked or not is_instance_valid(hook) or hook.is_queued_for_deletion() \
			or actor.body.binding_at(reference_slot) != reference_item or actor.body.covered_by_suit(reference_slot) or not _sync_conditions():
		_close()
		return
	if actor.exhausted:
		direction = 0.0
		vertical = 0.0
	var start := Vector2(x, lift)
	lift = clampf(lift + vertical * dt * 1.65, -1.0, 1.0)
	# Vertical alignment never changes the map posture or turns a scoot into a jump.
	var scooting: bool = actor.posture in [actor.Posture.SITTING, actor.Posture.SUPINE]
	var movement: Dictionary = actor.POSTURE_MOVEMENT[actor.posture]
	var pace := _speed * 4.0 * (float(movement.move) if scooting else 1.0 + minf(lift,0.0)*0.5)
	if _hopping:
		_cooldown -= dt
		if hop <= 0.0 and _cooldown <= 0.0 and not is_zero_approx(direction):
			hop = 1.0
			actor.action_reported.emit("你跳了起来", &"hop")
			# A full crouch allows short hops even with a narrow zipper target.
			var stride := minf(actor.hop_distance() * 2.0, 38.0)
			hop_dx = direction * lerpf(stride, minf(stride, points[reference_slot].radius*1.8), maxf(0.0,-lift))
			_cooldown = maxf(0.22, absf(hop_dx)/pace)
		if hop > 0.0:
			var step := minf(hop, dt/0.22)
			x += hop_dx * step
			hop -= step
			if hop <= 0.0:
				actor.land_in_place()
				if finished: return
		bob = 56.0 * hop * (1.0 - hop)
	else:
		# Let each step settle on release, without delaying horizontal input.
		var next_x := clampf(x + direction * pace * dt, 180.0, 903.0)
		var distance := absf(next_x - x)
		x = next_x
		_stride_phase = fmod(_stride_phase + distance * TAU / 134.0, TAU)
		_stride_weight = move_toward(_stride_weight, absf(direction) if distance > 0 else 0.0, dt * 8.0)
		bob = sin(_stride_phase) * 2.5 * smoothstep(0.0, 1.0, _stride_weight)
	x = clampf(x, 180.0, 903.0)
	actor.restraint_moving = hop > 0.0 or start != Vector2(x,lift)
	if not _hopping and x != start.x and (scooting or lift < 0.0):
		var drain: float = movement.drain if scooting else actor.POSTURE_MOVEMENT[actor.Posture.CROUCHING].drain * -lift
		actor.spend_stamina(drain * absf(x - start.x) / pace, true)
		if finished: return
	_pose(dt)
	for slot: StringName in points:
		var contact := points[slot]
		if contact.hit(pin, contact.previous, contact.aim):
			_success(contact)
			return

func _layer_sway(dt: float, gain: float) -> Vector2:
	_frame = fmod(_frame + dt * float(HookClip.get_meta(&"fps")), _shoulder_path.size() - 1)
	# Match the rear sleeve's screen travel regardless of source image resolution.
	var shoulder := Motion.sample_path(_shoulder_path, _frame, gain)
	var head := Motion.sample_path(_head_path, _frame, gain) - shoulder
	var hips := Motion.sample_path(_hip_path, _frame, gain) - shoulder
	var scale_to_art := 0.2 / _motion_scale
	var bend := Vector4(head.x * scale_to_art, head.y * scale_to_art, hips.x * scale_to_art, _contact_y)
	for mat in _bend_materials:
		mat.set_shader_parameter(&"hook_bend", bend)
	return shoulder * 0.2

func _pose(dt: float) -> void:
	var motion: Motion = feet if feet else portrait.armbinder_motion
	var gain := 1.0 + clampf((actor.pleasure.value - 50.0) / 50.0, 0.0, 1.0)
	var sway := Vector2.ZERO
	if motion:
		motion.set_lateral_gain(gain)
		motion.advance_loop(dt)
	else:
		sway = _layer_sway(dt, gain)
	var reference := points[reference_slot]
	var rest_y := ZIP_REST_Y
	if feet:
		rest_y = pin.y
	elif not reference.zipper:
		# Allow both shoulders to cross the pin within the same vertical travel.
		rest_y = pin.y - (0.0 if hook.mount_height == Hook.Height.HIGH else 36.0)
	elif hook.mount_height == Hook.Height.HIGH and reference.enabled:
		# Extend only the upward stroke so shoulders stay aligned at rest.
		rest_y -= maxf(lift, 0.0) * LIFT_RANGE
	elif reference_item.is_sleeve and hook.mount_height == Hook.Height.LOW and not reference.enabled:
		rest_y += LIFT_RANGE
	var center := Feet.center * feet.scale if feet else Vector2(265.0, reference.anchor.y)
	_model.position = Vector2(x, rest_y - lift * LIFT_RANGE - bob) - center + sway
	for slot: StringName in points:
		var contact := points[slot]
		contact.previous = contact.aim
		var offset := motion.scale * motion.anchor_delta(contact.path) if motion else Vector2.ZERO
		contact.aim = _model.get_transform() * (contact.anchor + offset)
	marks.queue_redraw()

func _success(contact: Contact) -> void:
	if not hook.attach(actor,contact.slot):
		_close()
		return
	hud.ui_sounds.result(true)
	hud.hero_voice.moment(&"hooked")
	_close()

func _close() -> void:
	if finished: return
	finished = true
	actor.external_qte_release = Callable()
	_held.clear()
	hide()
	set_process_input(false)
	monitor.stop()
	hud.event_log.play_inset = 0.0
	hud.action_feed.play_corner = Vector2.ZERO
	hud.move_child(hud.action_feed, _feed_index)
	hud.hook_trial = null
	hud.set_restraint_controls(false)
	queue_free()
