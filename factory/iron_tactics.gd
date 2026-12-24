extends RefCounted

# Keep tactical memory local to the last obstacle. Door identity is the same
# openables index used by the breach animation in a run snapshot.
const MEMORY := 15.0
const REPEAT := 10.0
const STALL := 3.0
const SAMPLE := .25
enum Move { NONE, FLANK, COVER }
const TIMERS := {"site_left":MEMORY,"hit_left":STALL,"blocked":STALL,"move_left":6.0}
const POINTS := ["site","goal","threat"]
var gates := {}
var site_left := 0.0
var hit_left := 0.0
var blocked := 0.0
var move_left := 0.0
var site := Vector2.ZERO
var goal := Vector2.ZERO
var threat := Vector2.ZERO
var move := Move.NONE
var _clear_time := 0.0
var _sample := 0.0
var _baseline := INF
var _origin := Vector2.ZERO
var _previous := Vector2.INF

func snapshot() -> Dictionary:
	var row := {"gates":gates.duplicate(true),"move":move}
	for key in TIMERS: row[key] = get(key)
	for key in POINTS: row[key] = get(key)
	return row

static func valid(row: Variant, doors: int) -> bool:
	if not row is Dictionary or not row.get("gates") is Dictionary: return false
	if not row.get("move") is int or row.move not in Move.values(): return false
	for id in row.gates:
		if not id is int or id<0 or id>=doors: return false
		var gate = row.gates[id]
		if not gate is Dictionary or not gate.get("passed") is bool or not gate.get("committed") is bool: return false
		if not gate.get("left") is float or not is_finite(gate.left) or gate.left<=0 or gate.left>MEMORY: return false
	for key in TIMERS:
		if not row.get(key) is float or not is_finite(row[key]) or row[key]<0 or row[key]>TIMERS[key]: return false
	for key in POINTS:
		if not row.get(key) is Vector2 or not row[key].is_finite(): return false
	return (row.move!=Move.NONE)==(row.move_left>0)

func restore(row: Dictionary) -> void:
	for key in snapshot(): set(key,row[key].duplicate(true) if key=="gates" else row[key])
	_baseline = INF
	_previous = Vector2.INF
	_sample = 0

func obstructed(u, door) -> bool:
	if u.mode!=u.Mode.CHASE or u.pursuing_decoy or door==u.encounter.exit_gate: return false
	var id: int = u.world.openables.find(door)
	if id<0: return false
	if not gates.has(id):
		_reset_progress()
		gates[id] = {"left":REPEAT,"passed":false,"committed":false}
	var gate: Dictionary = gates[id]
	if gate.passed:
		_reset_progress()
		gate.passed = false
		gate.left = MEMORY
		gate.committed = true
	return gate.committed

func opened(u, door) -> void:
	for id in gates:
		if u.world.openables[id]==door: gates[id].passed = true

func forcing(u, door) -> bool:
	for id in gates:
		if u.world.openables[id]==door: return gates[id].committed
	return false

func _reset_progress() -> void:
	_clear_time = 0
	blocked = 0
	_sample = 0
	_baseline = INF

func _stop_move() -> void:
	move = Move.NONE
	move_left = 0
	_reset_progress()

func end_pursuit() -> void:
	_stop_move()
	_previous = Vector2.INF
	hit_left = 0

func advance(u, delta: float) -> void:
	if u.health<=0 or not u.encounter.can_engage() or u.mode==u.Mode.ESCORT or u.encounter.on_assignment(u):
		gates.clear()
		end_pursuit()
		site_left = 0
		return
	if not gates.is_empty():
		for id in gates.keys():
			var door = u.world.openables[id]
			var gate: Dictionary = gates[id]
			gate.left -= delta
			if gate.left<=.000001 or door.breached:
				gates.erase(id)
			elif door.opened:
				gate.passed = true
	site_left = maxf(0,site_left-delta)
	if u.mode!=u.Mode.CHASE or u.pursuing_decoy or u.withdraw>0 or u.actor.invisible_left>0:
		end_pursuit()
		return
	if u.down_left>0 or u.rest>0 or u.special.phase!=u.special.Phase.IDLE or u.act not in [u.Act.FREE,u.Act.BREACH]:
		return
	var under_fire := hit_left>0
	hit_left = maxf(0,hit_left-delta)
	if move!=Move.NONE: return
	_sample += delta
	if _sample+.000001<SAMPLE: return
	var dt := _sample
	_sample = 0
	var target: Vector2 = u.actor.global_position if u.sees_actor() else u.last_seen
	var here: Vector2 = u.global_position
	var distance := here.distance_to(target)
	var grid = u.encounter.grid_for(u)
	# The grid cannot see a queue at a doorway. Measure the body's own
	# progress so a retreating player or a moving patrol can't fake a stall.
	var advancing := not _previous.is_finite() or (here-_previous).dot(_previous.direction_to(target))>1.0
	_previous = here
	# Count only obstructed pursuit. Recovery frames and open ground do not
	# punish normal combat. The dedicated lane guard handles narrow branches.
	if u.lanes.mouth(target).is_finite() or (u.act!=u.Act.BREACH and distance<=u.BOX_REACH and u.has_line_to(target)):
		_reset_progress()
		return
	if u.act!=u.Act.BREACH and advancing and grid.clear_between(here,target):
		# A glimpse around a corner need not end a loop around furniture.
		_clear_time += dt
		if _clear_time>=.75 or distance<=40: _reset_progress()
		return
	_clear_time = 0
	if is_inf(_baseline) or (u.act!=u.Act.BREACH and distance<_baseline-10 and here.distance_to(_origin)>10):
		if not is_inf(_baseline): blocked = 0
		_baseline = distance
		_origin = here
	blocked = minf(STALL,blocked+dt)
	if blocked+.000001<STALL: return
	var repeat := site_left>0 and site.distance_to(here)<=72
	if not under_fire and u.act==u.Act.BREACH: return
	if under_fire: u.raise_shield(target)
	if u.act==u.Act.BREACH:
		_reset_progress()
		return
	site = here
	site_left = MEMORY
	threat = target
	hit_left = 0
	# A queue can return our own position even after the passage clears.
	# Try one short approach with normal hull collisions before giving up.
	if not repeat and grid.clear_between(here,target):
		_start(u,Move.FLANK,here.move_toward(target,32.0),1.5)
		return
	# Give the opposite side a chance before abandoning this approach.
	var flank := Vector2.INF if repeat else _flank(u,grid,here,target)
	if flank.is_finite():
		_start(u,Move.FLANK,flank,3.0)
	else:
		_retreat(u,grid)

func _flank(u, grid, here: Vector2, target: Vector2) -> Vector2:
	var axis := here.direction_to(target)
	var side := axis.orthogonal()
	if side.dot(here-_origin)>0: side = -side
	for sign in [1,-1]:
		for span in [28,48,68]:
			# A narrow hall may only admit a diagonal past the obstacle.
			for pivot: Vector2 in [here.lerp(target,.5),here]:
				var point := pivot+side*float(sign*span)
				if not grid.can_stand(point) or not grid.clear_between(here,point): continue
				if grid.clear_between(point,target) and not u.test_move(u.global_transform,point-here): return point
	return Vector2.INF

func _start(u, kind: Move, point: Vector2, duration: float) -> void:
	move = kind
	move_left = duration
	goal = point
	u.paths.invalidate()
	_reset_progress()

# Navigation excludes mobile bodies. Check the final hull position separately
# so a unit crossing the route can pass without spoiling a clear destination.
func _occupied(u, point: Vector2) -> bool:
	var pose: Transform2D = u.global_transform
	pose.origin = point
	return u.test_move(pose,Vector2.ZERO,null,u.safe_margin,true)

func _retreat(u, grid) -> void:
	var here: Vector2 = u.global_position
	var back := threat.direction_to(here)
	var fallback := Vector2.INF
	for length in [36,64,96]:
		for angle in [0,.8,-.8,1.57,-1.57,2.1,-2.1]:
			var point := here+back.rotated(angle)*float(length)
			if not grid.clear_between(here,point) or _occupied(u,point): continue
			if not u.sight.room.clear_between(point,threat,u.eye_height):
				_start(u,Move.COVER,point,6.0)
				return
			if point.distance_to(threat)>here.distance_to(threat)+20: fallback = point
	_start(u,Move.COVER,fallback if fallback.is_finite() else here,6.0)

func steer(u,delta: float) -> bool:
	if move==Move.NONE: return false
	var here: Vector2 = u.global_position
	# Ending a maneuver is not a new sighting. The chase owns its own timeout.
	var reached := here.distance_to(goal)<2
	_sample += delta
	var check_goal := _sample+.000001>=SAMPLE
	if check_goal: _sample = 0
	if (move==Move.COVER and move_left<=delta) or (check_goal and not reached and _occupied(u,goal)):
		_stop_move()
		return false
	var seen: bool = u.sees_actor()
	if seen:
		u.last_seen = u.actor.global_position
		u.memory_left = u.tracking_seconds()
		if reached or here.distance_to(u.last_seen)<=u.BOX_REACH or threat.distance_to(u.last_seen)>64:
			_stop_move()
			return false
	move_left = maxf(0,move_left-delta)
	if move==Move.FLANK and (reached or move_left<=0):
		if u.encounter.grid_for(u).clear_between(here,u.last_seen):
			_stop_move()
			return false
		_retreat(u,u.encounter.grid_for(u))
		reached = here.distance_to(goal)<2
	# Only consume time if steering owns this tick. Otherwise the chase does.
	if not seen and u.age_sighting(delta):
		u.disengage()
		return true
	u.attack_wait = maxf(0,u.attack_wait-delta)
	if reached:
		u._scan_sighting(u.last_seen-here,u.rotation,delta)
	else:
		u.move_toward_point(goal,delta)
		u.rotation = u.global_position.angle_to_point(u.last_seen)
	return true
