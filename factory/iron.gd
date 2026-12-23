extends "res://factory/patrol.gd"

enum Act { FREE, CLAW, SWEEP, PULSE, WINDUP, CHARGE, HOLD, BREACH }
const Amber := Color("#ffae4b")
const Ink := Color("#111725")
const Steel := Color("#526176")
const GraspUI := preload("res://factory/capture_arm_controls.gd")
const REQUIRED_FIELDS := ["act","left","aim","cycle","upgrade","capture","hp","turn","fault","introduced","distant"]
const FIELDS := REQUIRED_FIELDS + ["recovery"]
const RECOVERY_PER_SECOND := 3.0
const HP := [24.0,24.0]
const INTERVAL := [4.0,3.0]
var tier: int:
	get: return int(upgrade >= 4)
var act := Act.FREE
var left := 0.0
var aim := Vector2.ZERO
var cycle := 0
var upgrade := 0
var capture := 0
var hp := 24.0
var turn := 0
var fault := 0.0
var introduced := false
var distant := 0.0
var recovery := 0.0
var panel
var controls
var world

static func valid_state(state: Variant, door_count: int) -> bool:
	if not state is Dictionary or not state.has_all(REQUIRED_FIELDS) or state.act not in Act.values(): return false
	if not state.aim is Vector2 or not state.aim.is_finite() or not state.introduced is bool: return false
	for key in ["left","hp","fault","distant"]:
		if not state[key] is float or not is_finite(state[key]) or state[key] < 0: return false
	var fraction = state.get("recovery",0.0)
	if not fraction is float or not is_finite(fraction) or fraction < 0 or fraction >= 1: return false
	for key in ["cycle","turn","upgrade","capture"]:
		if not state[key] is int or state[key]<0: return false
	if state.cycle>4 or state.turn>3 or state.upgrade>4 or state.capture>100: return false
	if state.has("grasp") != (state.act==Act.HOLD): return false
	if state.act==Act.BREACH and not state.has("panel_index"): return false
	if state.has("panel_index") and (not state.panel_index is int or state.panel_index<0 or state.panel_index>=door_count): return false
	return true

func _ready() -> void:
	iron = true
	max_health = 300
	speed = 25.6
	view_degrees = 210
	view_distance = 156
	world = get_parent().get_parent()
	super()
	if world.capture_arms.size():
		controls = world.capture_arms[0].controls
	else:
		controls = GraspUI.new()
		world.get_node("Overlay/Location").add_child(controls)

func take_hit(damage: int, knock_down: bool, duration := DOWN_SECONDS, from_dazzle := false) -> void:
	if fault > 0: damage = roundi(damage*1.5)
	if health <= damage or knock_down:
		release()
	super(damage,knock_down,duration,from_dazzle)
	if act == Act.HOLD:
		hp = maxf(0,hp-damage)
		if hp <= 0: break_free()

func release() -> void:
	if actor.capture_arm == self:
		actor.capture_arm = null
		controls.detach()
	act = Act.FREE
	panel = null
	attack_wait = 1.4
	capture = 0

func break_free() -> void:
	release()
	upgrade = maxi(0,upgrade-1)
	fault = 6
	down_left = 6
	down_duration = 6
	world.miracle.say("break")

func grip_damage(amount: float) -> void:
	take_hit(ceili(amount),false)

func grab() -> void:
	if actor.capture_arm or actor.being_escorted or actor.invisible_left > 0 or actor.body.miracle_rank: return
	act = Act.HOLD
	hp = HP[tier]
	capture = 30+upgrade*5
	left = INTERVAL[tier]
	cycle = 0
	actor.pin_to_arm(self)
	controls.attach(self)
	world.miracle.say("caught")

func _fit() -> void:
	var body := actor.body
	var rng: RandomNumberGenerator = encounter.rng
	var grade := clampi(2+int(upgrade>=2)+int(upgrade>=4),2,4)
	var point: StringName = encounter.alert.add_random(body,rng,false,upgrade>=3,grade)
	var piece = body.binding_at(point) if point else null
	if piece and upgrade:
		piece.set_fit(minf(piece.MAX_TIGHTEN_RATIO,encounter.alert.fit+.2))
		body.durability_changed.emit()

func _cycle() -> void:
	actor.preserve_arm_cast()
	match cycle:
		0: capture = mini(100,capture+10)
		1:
			_fit()
			_fit()
		2:
			if actor.body.can_wear_armbinder():
				var kind := Actor.Body.Binding.Kind.REINFORCED_ARMBINDER if upgrade>=2 else Actor.Body.Binding.Kind.ARMBINDER
				if actor.body.primary_family == Actor.Body.Binding.Family.ROPE:
					kind = encounter.alert.choose_sleeve(actor.body,kind,encounter.rng,3)
				actor.body.equip_binding(&"armbinder",kind,false,upgrade>=3,true)
			else: _fit()
		3:
			actor.body.refill_beads()
			actor.recharge_motors(true)
		4: upgrade = mini(upgrade+1,4)
	cycle = (cycle+1)%5
	left = 3.0 if capture>=100 else INTERVAL[tier]

func breach(door) -> void:
	if act != Act.FREE: return
	panel = door
	act = Act.BREACH
	rotation = global_position.angle_to_point(door.global_position)
	left = 4.0

func _physics_process(delta: float) -> void:
	fault = maxf(0,fault-delta)
	super(delta)
	_recover(delta)
	if not introduced and health>0 and visible:
		introduced = true
		world.miracle.say("sight")

func _recover(delta: float) -> void:
	if health <= 0 or health >= max_health or down_left > 0 or act != Act.FREE or mode not in [Mode.PATROL,Mode.RETURN,Mode.INVESTIGATE]:
		recovery = 0.0
		return
	recovery += delta * RECOVERY_PER_SECOND
	var gain := floori(recovery + 0.000001)
	if gain == 0: return
	health = mini(max_health,health + gain)
	recovery = 0.0 if health == max_health else maxf(0.0,recovery - gain)
	status_changed.emit()

func _update_behavior(delta: float) -> void:
	if act == Act.FREE:
		super(delta)
		return
	if not encounter.can_engage() or actor.being_escorted:
		release()
		return
	var active_delta := minf(left,delta)
	left = maxf(0,left-delta)
	var offset := actor.global_position-global_position
	if act == Act.BREACH:
		if panel.opened or global_position.distance_to(panel.global_position)>85:
			act = Act.FREE
		elif left<=0:
			panel.break_panel()
			act = Act.FREE
		if act == Act.FREE: panel = null
		return
	if act == Act.HOLD:
		if actor.capture_arm!=self or offset.length()>125 or not has_line_to(actor.global_position):
			release()
			return
		if offset.length()>22: actor.move_and_collide(-offset.normalized()*delta*18)
		controls.advance(delta)
		if act == Act.HOLD and left<=0:
			if capture>=100:
				encounter._start_escort(self)
			else: _cycle()
		return
	if act == Act.CHARGE:
		var hit := move_and_collide(aim*active_delta*210)
		if hit or left<=0:
			if hit and hit.get_collider()==actor:
				encounter.damage_player(22)
				actor._land_fall(Actor.Posture.SUPINE,true)
			elif hit:
				down_duration = 2.4
				down_left = down_duration
			release()
			face_last_sighting()
		return
	if actor.invisible_left>0 or not has_line_to(actor.global_position):
		release()
		return
	if left>0: return
	match act:
		Act.CLAW:
			if Geometry2D.get_closest_point_to_segment(offset,Vector2.ZERO,aim).distance_to(offset)<12 and not actor.step.active: grab()
			if act == Act.HOLD: return
		Act.PULSE:
			if offset.length()<=96:
				actor.cancel_cast()
				actor.mana = maxf(0,actor.mana-15)
		Act.SWEEP:
			if offset.length()<=47 and offset.dot(aim)>=0:
				encounter.damage_player(14)
				actor._land_fall(Actor.Posture.SUPINE,true)
		Act.WINDUP:
			act = Act.CHARGE
			left = minf(.84,(global_position.distance_to(last_seen)+8.0)/210.0)
			return
	release()

func plan_attack(offset: Vector2, delta: float) -> bool:
	# Door steering may already have committed this tick to a breach.
	if act == Act.BREACH: return true
	distant = distant+delta if offset.length()>attack_radius else 0.0
	if attack_wait>0: return false
	if distant>=1.5:
		# Check the full hull only before committing. A late dodge can still bait a crash.
		var obstacle := move_and_collide(offset,true)
		if obstacle and obstacle.get_collider() != actor: return false
		act = Act.WINDUP
		distant = 0
	elif offset.length()<=attack_radius:
		act = [Act.CLAW,Act.SWEEP,Act.CLAW,Act.PULSE][turn]
		if act == Act.SWEEP and offset.length()>44: act=Act.CLAW
		turn = (turn+1)%4
	else: return false
	rotation = offset.angle()
	aim = offset.normalized()
	if act == Act.CLAW: aim *= minf(98,offset.length()+10)
	left = .9 if act == Act.WINDUP else .72
	echo_action = true
	return true

func _box_action(delta: float) -> void:
	_animate_travel(delta,0)

func description() -> String:
	return super()+"\n捕缚强化  %d / 4" % upgrade

func _draw() -> void:
	draw_set_transform(Vector2.ZERO,-global_rotation)
	var point := actor.global_position-global_position
	var hot := Color("#fff2a4") if fault>0 else Amber
	if health<=0: hot=Steel
	if act == Act.PULSE: draw_arc(Vector2.ZERO,96,0,TAU,64,Color("#ba9eff"),1.3)
	if act == Act.SWEEP: draw_arc(Vector2.ZERO,47,rotation-PI/2,rotation+PI/2,32,Amber,2)
	if act in [Act.CLAW,Act.WINDUP]:
		var end := aim if act==Act.CLAW else aim*176
		draw_line(Vector2.ZERO,end,Color("#ff76582e"),18)
		draw_line(Vector2.ZERO,end,Color("#ff8769"),.8)
		draw_arc(end,9,0,TAU,24,Amber,1)
	if act == Act.BREACH:
		var hit: Vector2 = panel.global_position-global_position
		draw_line(Vector2.ZERO,hit,Amber,2)
		draw_arc(hit,13,-PI*.5,TAU*(1-left/4)-PI*.5,32,Amber,2)
	draw_circle(Vector2(0,6),14,Color("#0d102482"))
	for side in [-1,1]:
		var foot := Vector2(6*side,7+roundf(sin(_drive_phase)*_drive*2*side))
		draw_rect(Rect2(foot-Vector2(4,4),Vector2(9,10)),Ink)
		draw_rect(Rect2(foot-Vector2(3,3),Vector2(7,6)),Steel)
		var arm := Vector2(13*side,-5)
		var claw := arm+Vector2(2*side,11)
		if act==Act.HOLD: claw=point+Vector2(side*4,0)
		elif act==Act.CLAW: claw=claw.lerp(aim,clampf(1-left/.2,0,1))
		var elbow := arm.lerp(claw,.5)+Vector2(side*5,2)
		for width in [6,3]:
			draw_polyline(PackedVector2Array([arm,elbow,claw]),Ink if width==6 else Steel,width)
		draw_circle(claw,3,Ink)
		draw_circle(claw,1.7,hot)
		draw_rect(Rect2(arm-Vector2(5,7),Vector2(10,13)),Ink)
		draw_rect(Rect2(arm-Vector2(4,6),Vector2(8,10)),Steel)
		draw_rect(Rect2(arm-Vector2(4,6),Vector2(8,2)),hot)
	draw_rect(Rect2(-10,-11,20,19),Ink)
	draw_rect(Rect2(-8,-9,16,14),Color("#a9bfcb") if _flash_left>0 else Steel)
	draw_rect(Rect2(-6,-16,12,9),Ink)
	draw_rect(Rect2(-4,-13,8,2),hot)
	draw_circle(Vector2.ZERO,7,Ink)
	draw_circle(Vector2.ZERO,5.6,Color(hot,.5))
	draw_circle(Vector2.ZERO,3.5,hot)
	draw_circle(Vector2.ZERO,1.8,Color.WHITE)
	for i in upgrade: draw_rect(Rect2(-7+i*4,6,3,1.4),hot)
	_draw_status(-21)
