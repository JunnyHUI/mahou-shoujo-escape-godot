extends Control

const Actor := preload("res://player/player.gd")
const Spell := Actor.Spell
enum Phase { READY, CAST, CHARGE, COOLDOWN }

const Face := preload("res://factory/command_face.gd")
const SpellSlot := preload("res://factory/spell_slot.gd")
const Vital := preload("res://factory/vital_meter.gd")
const ManaInk := Color("#c5b4ff")
const Warning := Color("#ff9589")

class PartMark:
	var required := false
	var blocked := false

	func display(needed: bool, available: bool) -> void:
		required = needed
		blocked = needed and not available

	func paint(canvas: CanvasItem, symbol: StringName, center: Vector2, edge: float) -> void:
		var ink := Warning if blocked else Color.WHITE
		if symbol == &"feet":
			canvas.draw_set_transform(center, 0, Vector2.ONE * edge / 40)
			Face.footprints(canvas, ink)
			canvas.draw_set_transform(Vector2.ZERO)
		else:
			var box := Rect2((center - Vector2.ONE * edge * .5).round(), Vector2.ONE * edge)
			canvas.draw_texture_rect(Face.symbol_texture(symbol), box, false, ink)
		if blocked:
			var slash := Vector2(.34,-.35) * edge
			canvas.draw_line(center - slash, center + slash, Face.Blocked, 4, true)
			canvas.draw_line(center - slash, center + slash, Warning, 2, true)

var mouth := PartMark.new()
var hands := PartMark.new()
var require_both := false
var method := Spell.Method.NONE
var using_toes := false
var summary_text := ""
var windup := -1.0
var chance := -1
var last_clock := Vector2i(-1, -1)
var has_state: bool:
	get: return clock.visible or (last_clock.y == Phase.READY and chance >= 0 and chance < 1000 and method != Spell.Method.NONE)
# GridContainer may resize children before fit_row has visited every button.
var double_row: bool:
	get: return size.y < Face.CommandHeight
var mana_cost := 0
var title := Label.new()
var shortcut := Label.new()
var cost := Label.new()
var odds := Label.new()
var clock := Label.new()
var parts_box := Rect2()
var low_mana := false
var _flash: Tween
var _intensity := 0.0
var cooldown_fraction := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for label: Label in [shortcut, cost, title, odds, clock]:
		add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
	shortcut.self_modulate = Face.Muted
	cost.self_modulate = ManaInk
	odds.self_modulate = Face.Style.Gold
	resized.connect(_resize)
	_resize()

func _resize() -> void:
	if size.x <= 4: return
	if title.visible:
		fit_title(title, Vector2(size.x * .5, 40 if double_row else 68), size.x - 4, 16 if double_row else 19)
	_layout()

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready(): _resize()

func set_input(key: String, named: bool) -> void:
	if shortcut.text != key or title.visible != named:
		shortcut.text = key
		title.visible = named
		_resize()
	queue_redraw()

func set_low_mana(low: bool) -> void:
	if low_mana == low: return
	low_mana = low
	cost.self_modulate = Warning if low else ManaInk
	queue_redraw()

func flash_restriction() -> void:
	if _flash: _flash.kill()
	_flash = create_tween()
	_flash.tween_method(_flash_frame, 1.0, 0.0, .35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _flash_frame(value: float) -> void:
	_intensity = value
	queue_redraw()

static func _place(label: Label, center: Vector2, points: int, width: float, available := INF) -> void:
	label.add_theme_font_size_override("font_size", points)
	label.size = Vector2(width, 0)
	label.scale.x = minf(1, available / maxf(1, width))
	label.position = (center - label.size * label.scale * .5).round()

func _width(text: String, points: int) -> float:
	return get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x

# Reserve a name line even at the tightest widths. Only compress beyond the readable font range.
static func fit_title(label: Label, center: Vector2, width: float, maximum: int) -> void:
	var font := label.get_theme_font("font")
	var caption := label.tr(label.text)
	var span := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, maximum).x
	var points := clampi(floori(maximum * width / maxf(span, 1)), 13, maximum)
	if points != maximum:
		span = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	_place(label, center, points, ceilf(span), width)

func _layout() -> void:
	if size.x <= 4: return
	var mid := size.x * .5
	var right := size.x - clampf(size.x * .27, 14, 33)
	var cost_points := 13 if size.x < 66 else (15 if double_row else 18)
	cost.text = str(mana_cost)
	var cost_width := _width(cost.text, cost_points)
	var cost_x := minf(right + 7, size.x - 2 - cost_width * .5) if double_row else size.x - 6 - cost_width * .5
	_place(cost, Vector2(cost_x, 8 if double_row else 12), cost_points, cost_width)
	var cap_width := 12 if double_row else 22
	if shortcut.text.length() > 1:
		cap_width = clampi(floori(cost_x - cost_width * .5 - 19), cap_width, 40)
	fit_title(shortcut, Vector2(cap_width * .5 + (0 if double_row else 2), 9 if double_row else 13), cap_width, 14 if double_row else 18)

	clock.visible = last_clock.y > Phase.READY
	odds.visible = title.visible and not clock.visible and has_state
	var state := clock if clock.visible else odds
	var slot := get_parent() as SpellSlot
	slot.set_layout(title.visible, title.visible and state.visible)
	if not title.visible:
		var both := mouth.required and hands.required
		var edge := clampf(floorf((size.x - 6) / 4.5), 10, 15) if double_row else 21.0
		parts_box.size = Vector2(edge * (2.4 if both else 1.0), edge)
		parts_box.position = size - parts_box.size - Vector2(4, 7)
		if clock.visible:
			var font_size := 12 if double_row else 16
			_place(clock, slot.glyph_center(), font_size, _width(clock.text, font_size), slot.get_theme_constant("icon_max_width"))
		queue_redraw()
		return
	var points := 12 if size.x < 90 else (14 if double_row else 16)
	var state_width := _width(state.text, points) if state.visible else 0.0
	var reserve := state_width + (3 if size.x < 90 else 5) if state.visible and not double_row else 0.0
	var parts_area := (size.x - right - 1) * 2 if double_row else size.x - reserve
	var factor := 2.4 if mouth.required and hands.required else 1.0
	var edge := minf(16 if double_row else 21, floorf(parts_area / factor))
	var part_center := Vector2(right, 22) if double_row else Vector2(mid - reserve * .5, 92)
	parts_box.size = Vector2(edge * factor, edge)
	parts_box.position = part_center - parts_box.size * .5

	if state.visible:
		if double_row:
			var space := parts_box.position.x - 4
			_place(state, Vector2(2 + space * .5, 23), points, state_width, space)
		else:
			var center := Vector2(mid + (parts_box.size.x + reserve - state_width) * .5, 92)
			_place(state, center, points, state_width)
	queue_redraw()

func draw_parts(canvas: CanvasItem, center: Vector2, edge: float) -> void:
	var shift := Vector2.ZERO
	if mouth.required and hands.required:
		shift.x = edge * .7
		var arm := edge * .18
		if require_both:
			for axis in [Vector2.RIGHT, Vector2.DOWN]:
				canvas.draw_line(center - axis * arm, center + axis * arm, Face.Paper, 1.6, true)
		else:
			var delta := Vector2(.12, -.28) * edge
			canvas.draw_line(center - delta, center + delta, Face.Muted, 1.5, true)
	if mouth.required: mouth.paint(canvas, &"mouth", center - shift, edge)
	if hands.required: hands.paint(canvas, &"feet" if using_toes else &"hands", center + shift, edge)

func draw_mana(canvas: CanvasItem, center: Vector2, height: float) -> void:
	var tint := Warning if low_mana else ManaInk
	Vital.mana_symbol(canvas, center, height, tint)
	if low_mana:
		var slash := Vector2(.43,-.43) * height
		canvas.draw_line(center - slash, center + slash, Face.Blocked, 3.5, true)
		canvas.draw_line(center - slash, center + slash, tint, 1.6, true)

func draw_requirements(canvas: CanvasItem, center: Vector2, mana: float, show_state := false) -> void:
	draw_parts(canvas, center, 24)
	draw_mana(canvas, center + Vector2(41, 0), 16)
	var value := "%d/%d" % [floori(mana), mana_cost] if low_mana else str(mana_cost)
	canvas.draw_string(Face.BodyFont, center + Vector2(51, 5), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, cost.self_modulate)
	if show_state and has_state:
		var state := clock if clock.visible else odds
		canvas.draw_string(Face.BodyFont,center + Vector2(94,5),state.text,HORIZONTAL_ALIGNMENT_RIGHT,48,15,Face.Style.Gold)

func _draw() -> void:
	title.self_modulate = Face.Disabled if (get_parent() as Button).disabled else Face.Paper
	if shortcut.text.is_empty():
		var dot := 2 if double_row else 3
		for x in [dot, dot * 3]:
			for y in [dot * 2, dot * 4, dot * 6]:
				draw_rect(Rect2(x, y, dot, dot), Face.Muted)
	elif not double_row:
		Face.keycap(self,Rect2(2,2,maxf(22, shortcut.size.x * shortcut.scale.x),22),shortcut.self_modulate)
	if not double_row and title.visible:
		var center := Vector2(roundf(size.x*.5),38)
		for side in [-1,1]:
			var start := center + Vector2(side*24,0)
			var end := Vector2(center.x+side*minf(45,center.x-6),38)
			Face.Night.line(self,start,end,Color(ManaInk,.54))
	if not title.visible and clock.visible:
		var slot := get_parent() as SpellSlot
		var radius := slot.get_theme_constant("icon_max_width") * .5
		if cooldown_fraction > 0:
			draw_cooldown(self, slot.glyph_center(), radius)
		else:
			draw_circle(slot.glyph_center(), radius, Color("#0a1026cf"), true, -1, true)
	var jewel := Vector2(cost.position.x - (8 if double_row else 11), 8 if double_row else 12)
	if _intensity > 0:
		if low_mana: draw_circle(jewel, 10, Color(Warning, .55 * _intensity), true, -1, true)
		if method == Spell.Method.NONE: draw_rect(parts_box, Color(Warning, .35 * _intensity))
		if clock.visible: draw_rect(clock.get_rect(), Color(Face.Style.Gold, .35 * _intensity))
	draw_mana(self, jewel, 12 if double_row else 16)
	draw_parts(self, parts_box.get_center(), parts_box.size.y)

func draw_cooldown(canvas: CanvasItem, center: Vector2, radius: float) -> void:
	if cooldown_fraction <= 0: return
	canvas.draw_circle(center, radius, Color("#0a1026c8"), true, -1, true)
	canvas.draw_arc(center, radius, 0, TAU, 48, Face.Track, 2, true)
	canvas.draw_arc(center, radius, -PI * .5, TAU * cooldown_fraction - PI * .5, 48, Face.Style.Gold, 2, true)

func refresh_parts(spell: Spell, body: Actor.Body) -> void:
	method = spell.best_method(body)
	require_both = spell.require_both
	using_toes = body.palm_finger_count > 0 and body.can_cast_with_toes
	mouth.display(bool(spell.conditions & Spell.Method.MOUTH), spell.part_chance(Spell.Method.MOUTH, body) > 0.0)
	hands.display(bool(spell.conditions & Spell.Method.HANDS), spell.part_chance(Spell.Method.HANDS, body) > 0.0)
	_layout()

func parts_text(spell: Spell) -> String:
	var parts := spell.required_parts_text()
	return parts.replace("手部","脚趾") if using_toes else parts

func blocked_parts(spell: Spell) -> String:
	if spell.conditions != Spell.Method.BOTH: return parts_text(spell) + "受限"
	if mouth.blocked and hands.blocked: return "口部和手部均受限"
	return "口部受限" if mouth.blocked else "手部受限"

func parts_hint(spell: Spell) -> String:
	var requirement := "施法部位　" + parts_text(spell)
	var either := spell.conditions == Spell.Method.BOTH
	if method == Spell.Method.NONE:
		if not either: return requirement + "（受限）"
		if mouth.blocked and hands.blocked: return requirement + "（均受限）"
		return requirement + "（" + blocked_parts(spell) + "）"
	if spell.require_both: return requirement
	if either:
		var using_part := "施法部位　" + (("脚趾" if using_toes else "手部") if method == Spell.Method.HANDS else "口部")
		if mouth.blocked or hands.blocked:
			using_part += " · " + ("口部受限" if mouth.blocked else "手部受限")
		return using_part if mouth.blocked or hands.blocked else requirement
	return requirement

static func chance_text(per_mille: int) -> String:
	return String.num(per_mille / 10.0, 1).trim_suffix(".0") + "%"

static func time_text(seconds: float) -> String:
	return "瞬发" if seconds <= 0.0 else seconds_label(seconds).trim_suffix("s") + "秒"

static func seconds_label(seconds: float) -> String:
	return String.num(maxf(0.0, snappedf(seconds, 0.1)), 1).trim_suffix(".0") + "s"

func refresh_stats(actor: Actor, spell: Spell) -> bool:
	var next_chance := roundi(actor.cast_chance(spell, method) * 1000)
	var seconds := actor.cast_windup_seconds(spell)
	if chance == next_chance and windup == seconds:
		return false
	chance = next_chance
	windup = seconds
	mana_cost = spell.mana_cost
	odds.text = chance_text(chance)
	_layout()
	summary_text = "%d 魔力 · %s · %s" % [spell.mana_cost, odds.text, time_text(windup)]
	if actor.casting != spell:
		display_clock(actor, spell)
	return true

func display_clock(actor: Actor, spell: Spell) -> void:
	var seconds := windup
	var phase := Phase.READY
	var fraction := 0.0
	var tenths := roundi(seconds * 10)
	if actor.casting == spell:
		if spell == Actor.BOLT and actor.cast_progress >= 1.0:
			phase = Phase.CHARGE
			seconds = (1.0 - actor.bolt_charge) * actor.cast_seconds(spell) * Actor.BOLT_CHARGE_CASTS
		else:
			phase = Phase.CAST
			seconds *= 1.0 - actor.cast_progress
		tenths = ceili(seconds * 10)
	elif actor.cooldown_left(spell) > 0.0:
		phase = Phase.COOLDOWN
		var left := actor.cooldown_left(spell)
		tenths = ceili(left) * 10 if left >= 1.0 else ceili(left * 10)
		fraction = clampf(left / maxf(.01, actor.skill_cooldown(spell.cooldown)), 0, 1)
	if cooldown_fraction != fraction:
		cooldown_fraction = fraction
		if not title.visible: queue_redraw()
	var clock_state := Vector2i(tenths, phase)
	if clock_state == last_clock:
		return
	if last_clock.y != phase:
		clock.add_theme_color_override("font_color", Face.Style.Gold if phase == Phase.COOLDOWN else Face.Style.Mint)
	last_clock = clock_state
	clock.text = "100%" if phase == Phase.CHARGE and tenths == 0 else seconds_label(tenths / 10.0)
	_layout()
