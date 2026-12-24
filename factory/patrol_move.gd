extends RefCounted

enum Phase { IDLE, AIM, DASH, HOOK, PULL }
const FIELDS := ["phase", "cooldown", "left", "duration", "axis", "travel"]
const RATE := [1.0,1.0,0.85,0.75]
const DASH_RANGE := 100.0
const IRON_RANGE := 160.0
const IRON_PULL := 1.8
const HOOK_RANGE := 80.0
const PULL_RANGE := 48.0
const PULL_TIME := 0.8
var phase := Phase.IDLE
var cooldown := 0.0
var left := 0.0
var duration := 0.0
var axis := Vector2.RIGHT
var travel := 0.0

static func valid(data: Variant, drone: bool, iron := false) -> bool:
	if not data is Dictionary or not data.has_all(FIELDS): return false
	if not data.phase is int or data.phase not in Phase.values(): return false
	if not data.axis is Vector2 or not data.axis.is_normalized(): return false
	for field in ["left","duration","travel","cooldown"]:
		if not data[field] is float or not is_finite(data[field]) or data[field] < 0: return false
	if data.cooldown > 18 or data.duration > 1 or data.left > (IRON_PULL if iron and data.phase == Phase.PULL else 1.0): return false
	if data.phase == Phase.AIM and (data.duration <= 0 or data.left > data.duration): return false
	if iron: return data.phase != Phase.DASH and data.travel <= IRON_RANGE
	if data.phase == Phase.PULL and (data.left > PULL_TIME or data.travel > PULL_RANGE): return false
	if drone: return data.phase not in [Phase.PULL,Phase.HOOK] and data.travel <= DASH_RANGE
	return data.phase != Phase.DASH and data.travel <= HOOK_RANGE

func cancel(unit) -> void:
	if phase == Phase.IDLE: return
	if phase == Phase.PULL and is_instance_valid(unit.actor) and unit.actor.tow_source == unit:
		unit.actor.tow_source = null
	if unit.iron: unit.finish_anchor(phase == Phase.PULL)
	phase = Phase.IDLE
	left = 0.0
	travel = 0.0
	unit.queue_redraw()

func begin(unit, offset: Vector2) -> bool:
	if unit.iron:
		if cooldown > 0 or is_instance_valid(unit.actor.tow_source) or offset.length() > IRON_RANGE: return false
		axis = offset.normalized()
		unit.rotation = axis.angle()
		duration = .8
		left = duration
		travel = 0
		cooldown = 16
		phase = Phase.AIM
		return true
	var e = unit.encounter
	var tier: int = e.alert.tier
	if tier == 0 or cooldown > 0 or e.special_wait > 0 or unit.attack_wait > 0: return false
	var drone: bool = unit.kind == unit.Kind.DRONE
	var distance := offset.length()
	if distance <= (48.0 if drone else unit.attack_radius) or distance > (DASH_RANGE if drone else HOOK_RANGE): return false
	if not drone and is_instance_valid(unit.actor.tow_source): return false
	axis = offset.normalized()
	unit.rotation = axis.angle()
	duration = (0.8 if drone else 1.0) - (0.15 if tier == 3 else 0.0)
	left = duration
	travel = 0.0
	cooldown = (12.0 if drone else 18.0) * RATE[tier]
	e.special_wait = 2.0
	phase = Phase.AIM
	return true

func advance(unit, delta: float) -> void:
	var p = unit.actor
	if unit.mode != unit.Mode.CHASE or not unit.encounter.can_engage() or unit.encounter.on_assignment(unit) or p.invisible_left > 0:
		cancel(unit)
		return
	unit.memory_left = unit.tracking_seconds()
	match phase:
		Phase.AIM:
			left = maxf(0.0,left-delta)
			if left <= 0.00001:
				phase = Phase.DASH if unit.kind == unit.Kind.DRONE else Phase.HOOK
		Phase.DASH: _dash(unit,p,delta)
		Phase.HOOK: _hook(unit,p,delta)
		Phase.PULL: _pull(unit,p,delta)

func _dash_remaining(unit) -> float:
	return clampf((unit.last_seen-unit.global_position).dot(axis)+8.0,0.0,DASH_RANGE-travel)

func _dash(unit,p,delta: float) -> void:
	var start: Vector2 = unit.global_position
	var hit: KinematicCollision2D = unit.move_and_collide(axis * minf(270.0*delta,_dash_remaining(unit)))
	var end: Vector2 = unit.global_position
	travel += start.distance_to(end)
	unit._animate_travel(delta,start.distance_to(end))
	var near := Geometry2D.get_closest_point_to_segment(p.global_position,start,end)
	if (hit and hit.get_collider()==p) or (near.distance_to(p.global_position) <= unit.hull_radius+p.RIM_RADIUS+0.3 and unit.has_line_to(p.global_position)):
		cancel(unit)
		unit.attack_wait = unit.attack_interval
		if not p.dodge_attack():
			unit.show_contact(false)
			unit.encounter.damage_player(12.0)
			p.take_dive_impact()
			p.action_reported.emit("俯冲命中 · 体力 −12", &"enemy")
	elif hit:
		cancel(unit)
		if hit.get_collider() is StaticBody2D or hit.get_collider() is AnimatableBody2D:
			unit.take_hit(0,true,0.75)
	elif _dash_remaining(unit) <= 0.001:
		cancel(unit)
	if phase == Phase.IDLE: unit.face_last_sighting()

func _hook(unit,p,delta: float) -> void:
	var start: Vector2 = unit.global_position + axis*travel
	var limit := IRON_RANGE if unit.iron else HOOK_RANGE
	travel = minf(limit,travel+210.0*delta)
	var end: Vector2 = unit.global_position + axis*travel
	if not unit.has_line_to(end):
		cancel(unit)
		return
	var closest := Geometry2D.get_closest_point_to_segment(p.global_position,start,end)
	var contact: bool = closest.distance_to(p.global_position) <= 3.0+p.RIM_RADIUS
	var stop: Vector2 = closest if contact else end
	var point: Vector2 = unit.encounter.intercept_wave(start,stop,delta)
	if point.is_finite():
		cancel(unit)
		return
	if contact:
		if not unit.has_line_to(p.global_position) or p.capture_arm or p.zipper_hook or is_instance_valid(p.tow_source) or (unit.iron and p.step.active) or p.dodge_attack():
			cancel(unit)
			return
		phase = Phase.PULL
		left = IRON_PULL if unit.iron else PULL_TIME
		travel = minf(IRON_RANGE if unit.iron else PULL_RANGE,maxf(0,unit.global_position.distance_to(p.global_position)-17.5))
		p.tow_source = unit
		p.velocity = Vector2.ZERO
		p.step.active = false
		p._cancel_windup()
		p.grip_invalidated.emit()
		p.action_reported.emit("牵引索命中",&"enemy")
	elif travel >= limit: cancel(unit)

func _pull(unit,p,delta: float) -> void:
	if p.tow_source != unit or not unit.has_line_to(p.global_position) or p.capture_arm or p.zipper_hook:
		cancel(unit)
		return
	var offset: Vector2 = unit.global_position-p.global_position
	var step := minf(maxf(0,offset.length()-17.5),travel*minf(delta,left)/(IRON_PULL if unit.iron else PULL_TIME))
	if step > 0.0 and p.perform_motion(offset.normalized()*step):
		cancel(unit)
		return
	left -= delta
	if left <= 0.00001:
		cancel(unit)
		if not unit.iron and unit.global_position.distance_to(p.global_position) <= unit.attack_radius and unit.has_line_to(p.global_position):
			unit._box_action(delta)

func draw(unit) -> void:
	if phase == Phase.IDLE: return
	var drone: bool = unit.kind == unit.Kind.DRONE
	var tint := Color("#ff535e") if drone else Color("#ffbd54")
	var at := Vector2.RIGHT*10.0
	if not drone and not unit.iron:
		var open := 1.0-left/duration if phase == Phase.AIM else 1.0
		for side in [-1,1]:
			var arm := PackedVector2Array([Vector2(4,side*6),Vector2(7,side*(6+4*open)),Vector2(10+4*open,side*5)])
			unit.draw_polyline(arm,Color("#222634"),4.2,true)
			unit.draw_polyline(arm,Color("#b3caca"),2.4,true)
			unit.draw_circle(arm[1],1.6,tint)
			unit.draw_circle(arm[2],1.4,Color("#ffe1ad"))
	if phase == Phase.AIM:
		var tip := Vector2.RIGHT*(_dash_remaining(unit) if drone else IRON_RANGE if unit.iron else HOOK_RANGE)
		var progress := 1.0-left/duration
		var w := 8.0 if drone else 4.0
		unit.draw_line(at,tip,Color(tint,0.12+0.14*progress),2*w)
		for side in [-1,1]:
			var shift := Vector2(0,side*w)
			unit.draw_line(at+shift,tip+shift,Color(tint,0.75),0.6,true)
			unit.draw_line(at+shift,at.lerp(tip,progress)+shift,tint,1.4,true)
		for i in 4:
			var v := at.lerp(tip,fposmod(i*0.25+progress*0.5,1.0))
			unit.draw_polyline(PackedVector2Array([v+Vector2(-3,-3),v,v+Vector2(-3,3)]),tint,1.1,true)
		unit.draw_arc(Vector2.ZERO,14,-PI/2,TAU*progress-PI/2,36,tint,1.6,true)
	elif phase == Phase.DASH:
		for i in [-1,0,1]:
			unit.draw_line(Vector2(-6,i*6),Vector2(-minf(travel,32-abs(i)*8),i*6),Color(tint,0.65),2,true)
	else:
		var tip: Vector2 = unit.to_local(unit.actor.global_position) if phase == Phase.PULL else Vector2.RIGHT*travel
		unit.draw_line(at,tip,Color("#24212d"),3.5,true)
		unit.draw_line(at,tip,Color("#d4ecff"),1.4,true)
		unit.draw_dashed_line(at,tip,tint,1.6,3,true)
		unit.draw_circle(tip,3.4,Color("#302433"))
		unit.draw_arc(tip,3.4,-2.4,2.4,14,tint,1.6,true)
