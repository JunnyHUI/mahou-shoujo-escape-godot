extends "res://factory/patrol.gd"

const Playfield := preload("res://factory/playfield.gd")
const Art := preload("res://factory/art/restraint_turret.svg")
const HEALTH := 18
const RANGE := [120.0, 140.0, 160.0, 180.0]
const TRACK := [0.45, 0.36, 0.28, 0.20]
const CAPACITY := [4, 5, 6, 8, 9, 10]
const RELOAD := [8.0, 8.0, 7.0, 7.0, 6.0, 6.0]
const INTERVAL := 0.45
const WARNING := 0.55
const SPEED := 320.0
const FOLLOW_RATE := 6.0
const COMMON_FIELDS := ["health", "down_left", "down_duration", "attack_wait", "spotted_for",
	"pursuing_decoy", "last_seen", "warning_left", "stock", "reload_left", "reload_duration"]
const SAVE_FIELDS := COMMON_FIELDS + ["firing", "rounds"]

var reload_duration := 0.0
var warning_left := 0.0
var firing := false
var rounds: Array = []

static func valid_snapshot(row: Variant, stage: int) -> bool:
	if not row is Dictionary or not row.has_all(COMMON_FIELDS): return false
	if not row.health is int or row.health < 0 or row.health > HEALTH: return false
	if not row.stock is int or row.stock < 0 or row.stock > CAPACITY[stage]: return false
	if not row.last_seen is Vector2 or not row.last_seen.is_finite() or not row.pursuing_decoy is bool: return false
	for field in ["reload_left","reload_duration","warning_left","down_left","down_duration","attack_wait","spotted_for"]:
		if not row[field] is float or not is_finite(row[field]) or row[field] < 0.0: return false
	if row.reload_left > row.reload_duration or row.reload_duration > RELOAD.max() or (row.stock == 0) != (row.reload_left > 0.0): return false
	if row.warning_left > WARNING or row.down_left > row.down_duration: return false
	if not row.has("rounds"):
		return not row.has("firing") and _valid_flight(row, true)
	if not row.get("firing") is bool or not row.rounds is Array: return false
	if row.firing and (row.health == 0 or row.down_left > 0.0 or row.stock == 0 or row.warning_left > 0.0 or row.spotted_for == 0.0): return false
	if row.rounds.size() > ceili(RANGE.back() / (SPEED * INTERVAL)): return false
	for shot in row.rounds:
		if not shot is Dictionary or not _valid_flight(shot): return false
		if not shot.get("dir") is Vector2 or not shot.dir.is_normalized(): return false
	return true

static func _valid_flight(shot: Dictionary, legacy := false) -> bool:
	if not shot.get("reach") is float or not is_finite(shot.reach) or shot.reach < 0.0 or shot.reach > RANGE.back(): return false
	if not shot.get("travel") is float: return false
	return (legacy and shot.travel == -1.0) or (shot.travel >= 0.0 and shot.travel < shot.reach)

func restore_flight(row: Dictionary) -> void:
	# Older saves used the barrel direction for a single projectile.
	if not row.has("rounds") and row.travel >= 0.0:
		rounds.append({"dir":_direction(), "travel":row.travel, "reach":row.reach})
	_sync_collision()

func _init() -> void:
	kind = Kind.TURRET
	max_health = HEALTH
	speed = 0.0

func _ready() -> void:
	super()
	encounter.draw.connect(_draw_round)

func _sync_collision() -> void:
	# A recessed mount is targetable by bolts but never obstructs a doorway.
	collision_layer = AIRBORNE_LAYER if health > 0 else 0
	collision_mask = 0

func apply_alert(tier: int) -> void:
	var capacity: int = CAPACITY[encounter.alert.security_stage]
	stock = capacity if stock == stock_limit else mini(stock, capacity)
	stock_limit = capacity
	view_distance = RANGE[tier]
	_sector.clear()
	for i in 48:
		_sector.append(Vector2.from_angle(i * TAU / 48.0) * view_distance)
	if health > 0: _beam_revision = -1
	status_changed.emit()

func _sees(point: Vector2) -> bool:
	return global_position.distance_squared_to(point) <= view_distance * view_distance and has_line_to(point)

func disengage() -> void:
	var was_locked := warning_left > 0.0 or firing
	warning_left = 0.0
	firing = false
	super()
	if was_locked: status_changed.emit()

func _physics_process(delta: float) -> void:
	# Shots keep their launch direction even as the barrel turns or shuts down.
	if not rounds.is_empty():
		if not encounter.can_engage() or encounter.is_towing():
			rounds.clear()
		else:
			for i in range(rounds.size() - 1, -1, -1):
				if _advance_round(rounds[i], delta): rounds.remove_at(i)
		encounter.queue_redraw()
	super(delta)

func _in_player_view() -> bool:
	# CanvasItem.visible is updated after targeting. Exclude the opaque HUD above the map.
	return get_global_transform_with_canvas().origin.y >= Playfield.HEADER and sight.can_see(global_position, false, true)

func _update_behavior(delta: float) -> void:
	attack_wait = maxf(0.0, attack_wait - delta)
	if reload_left > 0.0: return
	if not encounter.can_engage() or encounter.is_towing():
		disengage()
		return
	var lure: Node2D = encounter.decoy
	var use_lure := lure != null and _sees(lure.global_position)
	if (not use_lure and not sees_actor()) or (encounter.alert.tier < 3 and not _in_player_view()):
		if spotted_for > 0.0: disengage()
		return
	if pursuing_decoy != use_lure: disengage()
	pursuing_decoy = use_lure
	var target := lure.global_position if use_lure else actor.global_position
	var offset := target - global_position
	if spotted_for == 0.0:
		last_seen = target
	elif not offset.is_zero_approx():
		var angle := lerp_angle(_direction().angle(), offset.angle(), 1.0 - exp(-FOLLOW_RATE * delta))
		last_seen = global_position + Vector2.from_angle(angle) * offset.length()
	if not firing:
		if warning_left <= 0.0:
			spotted_for += delta
			if spotted_for >= TRACK[encounter.alert.tier]:
				warning_left = WARNING
				status_changed.emit()
			return
		warning_left = maxf(0.0, warning_left - delta)
		if warning_left > 0.0: return
		firing = true
	if attack_wait < 0.000001:
		_fire()

func _fire() -> void:
	rounds.append({"dir":_direction(), "travel":0.0, "reach":view_distance})
	stock -= 1
	if stock == 0:
		reload_duration = RELOAD[encounter.alert.security_stage]
		reload_left = reload_duration
		disengage()
	else:
		attack_wait = INTERVAL
		status_changed.emit()

func _direction() -> Vector2:
	var dir := global_position.direction_to(last_seen) if last_seen != Vector2.ZERO else Vector2.RIGHT
	return Vector2.RIGHT if dir == Vector2.ZERO else dir

# Return true when the round has hit something or exhausted its range.
func _advance_round(shot: Dictionary, delta: float) -> bool:
	var dir: Vector2 = shot.dir
	var start: Vector2 = global_position + dir * shot.travel
	shot.travel = minf(shot.reach, shot.travel + SPEED * delta)
	var end: Vector2 = global_position + dir * shot.travel
	var lure: Node2D = encounter.decoy
	if lure and Geometry2D.get_closest_point_to_segment(lure.global_position, start, end).distance_to(lure.global_position) <= Actor.RIM_RADIUS:
		return true
	var at := actor.global_position
	var closest := Geometry2D.get_closest_point_to_segment(at, start, end)
	if actor.invisible_left <= 0.0 and closest.distance_to(at) <= Actor.RIM_RADIUS + 1.5:
		if sight.room.clear_between(start, at, eye_height) and not actor.dodge_attack():
			var slot: StringName = encounter.alert.add_random(actor.body, encounter.rng, false, false, true)
			if slot != &"":
				show_contact(true)
				actor.action_reported.emit("炮台命中 · " + actor.body.binding_at(slot).display_name, &"enemy")
		return true
	return shot.travel >= shot.reach or not sight.room.clear_between(start, end, eye_height)

func description() -> String:
	var state := "警戒中"
	if health <= 0: state = "停机"
	elif down_left > 0.0: state = "眩晕"
	elif firing: state = "连射中"
	elif warning_left > 0.0: state = "已锁定"
	elif reload_left > 0.0: state = "装填中"
	return "%s　生命 %d / %d\n射程 %s 米　余弹 %d / %d\n横向移动躲避连射，躲到掩体后可中断锁定。" % [
		state, health, max_health, String.num(view_distance / UNITS_PER_METRE, 1), stock, stock_limit]

func _draw_beam() -> void:
	_beam.draw_set_transform_matrix(_beam.global_transform.affine_inverse())
	Geometry.paint_regions(_beam, _visible_sector, Color("#ffa65512"))

func _draw() -> void:
	var red := Color("#ff544a")
	var gold := Color("#ffc65a")
	var tint := Color("#6d7782") if health <= 0 else Color.WHITE.lerp(Color("#ff8778"), _flash_left / HIT_FLASH)
	draw_texture_rect(Art, Rect2(-11,-11,22,22), false, tint)
	var dir := _direction()
	var locked := firing or warning_left > 0.0
	if spotted_for > 0.0:
		var endpoint := to_local(last_seen)
		if locked:
			draw_line(Vector2.ZERO, endpoint, Color("#ff403a4d"), 3.0 if firing else 5.0, true)
			draw_line(Vector2.ZERO, endpoint, red, 1.3, true)
			draw_arc(endpoint, 5 + 7 * warning_left / WARNING, 0, TAU, 24, red, 1.3, true)
		else:
			draw_dashed_line(Vector2.ZERO, endpoint, gold, 0.85, 4.0, true)
			draw_arc(Vector2.ZERO, 12, -PI/2, TAU * spotted_for / TRACK[encounter.alert.tier] - PI/2, 32, gold, 1.5, true)
	var flash := 0.0 if rounds.is_empty() else maxf(0.0, 1.0 - rounds.back().travel / (SPEED * 0.08))
	if flash > 0.0:
		var muzzle: Vector2 = rounds.back().dir * 14.0
		draw_circle(muzzle, flash * 6.0, Color(1.0,0.58,0.15,flash * 0.6))
		draw_circle(muzzle, flash * 3.0, Color("#fff4cb"))
	draw_set_transform(Vector2.ZERO, dir.angle())
	draw_rect(Rect2(0,-3.6,14,7.2), Color("#142534"))
	draw_rect(Rect2(1,-2.4,12,4.8), Color("#728d98") * tint)
	draw_rect(Rect2(9,-3.2,3,6.4), (red if locked else gold) * tint)
	draw_circle(Vector2.ZERO, 5.0, Color("#1b3041"))
	draw_circle(Vector2.ZERO, 3.3, (red if locked else gold) if health > 0 and down_left <= 0 else Color("#485460"))
	draw_set_transform(Vector2.ZERO, 0)
	_draw_status(13.0)
	if health <= 0: return
	draw_rect(Rect2(-10,16,20,3.5), Color("#152334"))
	if reload_left > 0.0:
		draw_rect(Rect2(-9.5,16.5,19 * (1.0 - reload_left / reload_duration),2.5), Color("#77d6e0"))
	else:
		var step := 19.0 / stock_limit
		for i in stock_limit:
			draw_rect(Rect2(-9.4 + step * i,16.5,step - 0.6,2.5), gold if i < stock else Color("#435461"))

func _draw_round() -> void:
	for shot in rounds:
		_draw_projectile(shot.dir, shot.travel)

func _draw_projectile(dir: Vector2, travel: float) -> void:
	var point := global_position + dir * travel
	if not sight.can_see(point, false, true): return
	var at: Vector2 = encounter.to_local(point)
	encounter.draw_line(at - dir * minf(travel, 13.0), at, Color("#ff9255a0"), 3.0, true)
	encounter.draw_circle(at, 4.6, Color("#312635"))
	encounter.draw_arc(at, 3.3, 0, TAU, 16, Color("#ffc264"), 1.7, true)
	encounter.draw_circle(at + dir * 3, 1.7, Color.WHITE)
