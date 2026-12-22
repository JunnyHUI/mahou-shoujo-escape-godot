@tool
extends "res://player/footprint.gd"

const Actor := preload("res://player/player.gd")
const RIM_RADIUS := Actor.RIM_RADIUS
const Field := preload("res://player/field_poses.gd")
const Outfit := preload("res://factory/display_options.gd")
static var _costume: Texture2D
static var _pearl := false
static var Atlas: Texture2D:
	get:
		if not _costume or _pearl != Outfit.pearl:
			_pearl = Outfit.pearl
			_costume = Outfit.fabric("res://pixel_top/field_actor.png")
		return _costume
const CELL := Vector2(40,52)
const Kind := Actor.Body.Binding.Kind
enum Layer { CLOTH = 4, BIT, BALL, HARNESS, MASK, COLLAR }
const MouthLayers := {Kind.MOUTH_PLUG: Layer.BIT, Kind.CLOTH_WAD: Layer.CLOTH, Kind.X_GAG: Layer.CLOTH, Kind.OPENER: Layer.BALL, Kind.CLOTH_GAG: Layer.CLOTH, Kind.BIT_GAG: Layer.BIT, Kind.BALL_GAG: Layer.BALL, Kind.HARNESS_GAG: Layer.HARNESS}
# Only the sprite and its guide scale up. Contact tests still use the footprint.
const PIXEL_SIZE := RIM_RADIUS * 1.38 / 18.0
const PIXEL_RIM := PIXEL_SIZE * 23.0
const WALK := [3,0,6,0]
const DETAIL := 4.0
const DOT_RADIUS := 2.68
var pixel_mode := true
var _walk_distance := 0.0
var _stride := 0.0
var _frame_offset := 0

func _ready() -> void:
	super()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not Engine.is_editor_hint():
		var player := get_parent() as Actor
		player.walked.connect(_on_walked)
		player.posture_changed.connect(queue_redraw.unbind(1))
		player.inventory.changed.connect(queue_redraw)
		use_pixels(Outfit.pixel_enabled())
	else:
		set_physics_process(false)

func use_pixels(enabled: bool) -> void:
	pixel_mode = enabled
	_stride = 0.0
	_frame_offset = 0
	_walk_distance = 0.0
	set_notify_local_transform(enabled)
	set_physics_process(enabled)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
		queue_redraw()

func _on_walked(distance: float, _delta: float) -> void:
	if pixel_mode:
		_walk_distance = distance

# Only walking drives footsteps. A landing, teleport or change of pose must not start a stride.
func _physics_process(_delta: float) -> void:
	var next := 0
	if _walk_distance > 0.0:
		next = WALK[int(_stride / 4.0)]
		_stride = fmod(_stride + _walk_distance, 16.0)
		_walk_distance = 0.0
	else:
		_stride = 0.0
	if next != _frame_offset:
		_frame_offset = next
		queue_redraw()

static func _pose_row(body: Actor.Body, pr4 := false) -> int:
	if not body: return 0
	var arms := body.arm_grade > 0
	var legs := body.leg_grade() > 0 or body.is_worn(&"ankle")
	if pr4:
		# PR4 groups shoulder straps with arms and leaves toe-only bindings out.
		arms = arms or body.upper_rope != null or body.is_worn(&"shoulder_left") or body.is_worn(&"shoulder_right")
	else:
		legs = legs or body.feet_bound
	return int(arms) + 2 * int(legs)

static func _pose_frame(pose: int, view: int, stride: int, jumping := false) -> int:
	match pose:
		Actor.Posture.SUPINE: return 12
		Actor.Posture.SITTING: return 9 + view
		Actor.Posture.CROUCHING: return 13 + stride + view
		_: return (22 if jumping else stride) + view

static func base_sheet(style: int, pose: int) -> Texture2D:
	if style == Outfit.MarkerStyle.REDRAWN: return Atlas
	if style == Outfit.MarkerStyle.ORIGINAL and pose == Actor.Posture.STANDING: return Field.Standing
	return Field.Original

static func draw_actor(canvas: Node2D, pose: int, heading: float, center: Vector2, pixel_size: float, stride := 0, body: Actor.Body = null, jumping := false) -> void:
	var facing := Vector2.UP.rotated(heading)
	var view := 0 if facing.y > 0.6 else (2 if facing.y < -0.6 else 1)
	var style := Outfit.marker_style
	var lying := pose == Actor.Posture.SUPINE
	var pr4 := style == Outfit.MarkerStyle.PR4
	var rotate := lying and not pr4
	var flip := -1.0 if not rotate and view == 1 and facing.x < 0 else 1.0
	var angle := heading if rotate else 0.0
	var target := Rect2(-CELL * 0.5, CELL)
	var row := _pose_row(body, pr4) if pr4 or style == Outfit.MarkerStyle.REDRAWN else 0
	if pr4 and stride and (lying or (row & 2 and not jumping)):
		center += Vector2.UP.rotated(-canvas.global_rotation) * pixel_size
	canvas.draw_set_transform(center, angle - canvas.global_rotation, Vector2(flip, 1.0) * pixel_size)
	if pr4 and (row or pose != Actor.Posture.STANDING):
		Field.draw(canvas, pose, view, stride, row)
		return
	if style != Outfit.MarkerStyle.REDRAWN:
		if pose == Actor.Posture.CROUCHING:
			Field.draw_crouch(canvas, view)
		else:
			var tile := _pose_frame(pose, view, stride)
			canvas.draw_texture_rect_region(base_sheet(style, pose), target, Rect2(Vector2.RIGHT * tile * CELL.x, CELL))
		return
	var frame := _pose_frame(pose, view, stride, jumping)
	var source := Rect2(Vector2(frame, row) * CELL, CELL)
	var sprite := Atlas
	canvas.draw_texture_rect_region(sprite, target, source)
	if not body or (not lying and view == 2): return
	if body.blindfold_level > 0:
		source.position.y = Layer.MASK * CELL.y
		canvas.draw_texture_rect_region(sprite, target, source)
	var mouth := body.binding_at(&"mouth")
	if mouth and MouthLayers.has(mouth.kind):
		source.position.y = MouthLayers[mouth.kind] * CELL.y
		canvas.draw_texture_rect_region(sprite, target, source)
	if body.is_worn(&"neck"):
		source.position.y = Layer.COLLAR * CELL.y
		canvas.draw_texture_rect_region(sprite, target, source)

func _draw_pixel_rim(proportions: Vector2, half_arc: float, center: float) -> void:
	# The tip stays at the real interaction point. Leave room for it in the front arc.
	draw_set_transform(Vector2.ZERO, 0.0, proportions / DETAIL)
	var radius := PIXEL_RIM * DETAIL
	var start := -PI * 0.5 + 0.32
	var end := PI * 1.5 - 0.32
	var left := center - half_arc
	var right := center + half_arc
	draw_arc(Vector2.ZERO, radius, start, end, 96, Color("#101726d9"), 1.06 * DETAIL, true)
	draw_arc(Vector2.ZERO, radius, start, end, 96, Color("#c1cee684"), 0.24 * DETAIL, true)
	draw_arc(Vector2.ZERO, radius, left, right, 64, Color("#fff4da"), 0.61 * DETAIL, true)
	if half_arc == PI:
		return
	for angle in [left, right]:
		var dir := Vector2.from_angle(angle)
		draw_line(dir * (radius - 0.65 * DETAIL), dir * (radius + 0.65 * DETAIL), Color("#fff4da"), 0.44 * DETAIL, true)

func _draw_classic(lift: Vector2, proportions: Vector2, half_arc: float, dot_scale: float, center: float) -> void:
	draw_set_transform(lift, 0.0, proportions / DETAIL)
	var paper := Color("#fff6e8")
	var ink := Color("#131a29")
	draw_circle(Vector2.ZERO, RIM_RADIUS * DETAIL, Color("#29394822"), true, -1, true)
	draw_arc(Vector2.ZERO, RIM_RADIUS * DETAIL, 0, TAU, 96, Color("#273141c4"), 1.37 * DETAIL, true)
	draw_arc(Vector2.ZERO, RIM_RADIUS * DETAIL, 0, TAU, 96, paper, 0.92 * DETAIL, true)
	if half_arc < PI:
		draw_arc(Vector2.ZERO, RIM_RADIUS * DETAIL, center + half_arc, center + TAU - half_arc, 72, ink, 0.72 * DETAIL, true)
	draw_set_transform(lift, 0.0, proportions * dot_scale / DETAIL)
	draw_circle(Vector2.ZERO, (DOT_RADIUS + 0.42) * DETAIL, paper, true, -1, true)
	draw_circle(Vector2.ZERO, DOT_RADIUS * DETAIL, ink, true, -1, true)

func jump_guide_radius() -> float:
	return (PIXEL_RIM if pixel_mode else RIM_RADIUS) + 1.7

func _draw() -> void:
	var lift := Vector2.ZERO
	var proportions := Vector2.ONE
	var pose := Actor.Posture.STANDING
	var jumping := false
	var dot_scale := 1.0
	var half_arc := PI * 0.5
	var arc_center := PI * 0.5
	if not Engine.is_editor_hint():
		var player := get_parent() as Actor
		pose = player.posture
		proportions = Actor.BODY_PROPORTIONS[pose]
		if player.on_stool and pixel_mode:
			lift = Vector2.UP.rotated(-global_rotation) * 3.5
		if player.bounce_left > 0.0:
			var t := 1.0 - player.bounce_left / Actor.BOUNCE_SECONDS
			var first := t < 0.62
			var phase := t / 0.62 if first else (t - 0.62) / 0.38
			lift = Vector2.UP.rotated(-global_rotation) * (7.5 if first else 3.2) * 4.0 * phase * (1.0 - phase)
			draw_set_transform(Vector2.ZERO, -global_rotation, Vector2(1.0, 0.46))
			draw_circle(Vector2.ZERO, RIM_RADIUS, Color("#19203465"), true, -1, true)
		if Actor.Inventory.is_hand(player.inventory.selected) or (player.inventory.hand_capacity == 0 and player.inventory.selected != Actor.Inventory.Slot.FEET):
			var half_angle: float = Actor.HAND_HALF_ANGLE[player.body.arm_grade]
			var sources := Actor.Contact.hand_sources(pose, player.body.upper_back_method)
			if &"upper_arm" in sources:
				half_angle = PI * 0.5
				if pose == Actor.Posture.SUPINE: arc_center = -PI * 0.5
			elif &"shoulder_left" in sources:
				half_angle = PI if pose == Actor.Posture.STANDING else PI * 0.75
			half_arc = PI if half_angle == PI else atan2(sin(half_angle) * proportions.y, cos(half_angle) * proportions.x)
		if player.posture == Actor.Posture.CROUCHING:
			dot_scale = 0.68
		jumping = pose == Actor.Posture.STANDING and player.step.active
		if jumping:
			if pixel_mode:
				lift = Vector2.UP.rotated(-global_rotation) * 1.65 * sin(PI * player.step.phase)
			else:
				dot_scale += 0.18 * sin(PI * player.step.phase)
		if player.windup_elapsed > 0.0:
			draw_set_transform(Vector2.ZERO, -global_rotation)
			var radius := jump_guide_radius()
			var end := -PI * 0.5 + TAU * minf(1.0, player.windup_elapsed / player.hop_windup_duration())
			draw_arc(Vector2.ZERO, radius, 0, TAU, 96, Color("#15192bdd"), 1.45, true)
			draw_arc(Vector2.ZERO, radius, -PI * 0.5, end, 96, Color("#ffc267"), 0.8, true)
			draw_circle(Vector2.from_angle(end) * radius, 0.86, Color("#fff5ce"), true, -1, true)
	var ink := Color("#131a29")
	# A jumping sprite rises above its ground footprint.
	var origin := Vector2.ZERO if pixel_mode else lift
	if pixel_mode:
		_draw_pixel_rim(proportions, half_arc, arc_center)
		if not Engine.is_editor_hint():
			(get_parent() as Actor).techniques.draw_swing(self)
		var body: Actor.Body = null if Engine.is_editor_hint() else (get_parent() as Actor).body
		if pose == Actor.Posture.SUPINE and Outfit.marker_style != Outfit.MarkerStyle.PR4:
			lift += Vector2.DOWN * PIXEL_SIZE * 1.5
		draw_actor(self, pose, global_rotation, lift, PIXEL_SIZE, _frame_offset, body, jumping)
	else:
		_draw_classic(lift, proportions, half_arc, dot_scale, arc_center)
	# Shorten the pixel arrow from its base, keeping the tip on the interaction point.
	var arrow_tip := arrow_base(proportions) + ARROW_SHAPE[0] + origin
	var arrow_scale := Vector2(1.0, 0.72) if pixel_mode else Vector2.ONE
	draw_set_transform(arrow_tip - ARROW_SHAPE[0] * arrow_scale, 0.0, arrow_scale / DETAIL)
	var tip := PackedVector2Array()
	for corner: Vector2 in ARROW_SHAPE:
		tip.append(corner * DETAIL)
	draw_colored_polygon(tip, Color("#ffc267"))
	tip.append(tip[0])
	draw_polyline(tip, ink, 0.55 * DETAIL, true)
	if not Engine.is_editor_hint():
		var player := get_parent() as Actor
		if not pixel_mode:
			player.techniques.draw_swing(self)
		player.techniques.draw_contact(self)
		if player.casting == Actor.BOLT:
			draw_set_transform(arrow_tip)
			var radius := (1.0 + 1.6 * player.bolt_charge) * player.cast_progress
			draw_circle(Vector2.ZERO, radius + 1.0, Color("#b38aef6a"), true, -1, true)
			draw_circle(Vector2.ZERO, radius, Color("#f3e8ff"), true, -1, true)
			if player.bolt_charge > 0.0:
				draw_arc(Vector2.ZERO, radius + 1.6, -PI/2, -PI/2 + TAU * player.bolt_charge, 32, Color("#dcbdff"), 0.5, true)
