extends RefCounted

const Body := preload("res://player/body_parts.gd")
const Binding := Body.Binding
const Upper := Body.Upper
const NAMES := ["无警戒", "低警戒", "中警戒", "高警戒"]
const INSPECTION_SECONDS := [240.0, 240.0, 180.0, 120.0]
const BASE := [&"mouth", &"wrist", &"ankle", &"vagina_outer"]
const LOW_START_EXTRA := [&"above_elbow", &"below_elbow", &"above_knee", &"below_knee"]
const MEDIUM := [&"above_knee", &"below_knee", &"thigh_root", &"above_elbow", &"below_elbow"]
const BASE_FIT := [0.60, 0.75, 1.00, 1.20]
# One category roll per action. The last two rows refine high alert at 90 and 100.
const LOADOUT := [
	{"cuff":10, "accessory":0,  "eggs":0, "limit":0, "notice":""},
	{"cuff":20, "accessory":15, "eggs":0, "limit":0, "notice":"乳环"},
	{"cuff":30, "accessory":20, "eggs":1, "limit":2, "notice":"三级拘束具、震动乳环、跳蛋和震动棒"},
	{"cuff":40, "accessory":25, "eggs":2, "limit":3, "notice":"四级拘束具和单手套"},
	{"cuff":50, "accessory":30, "eggs":2, "limit":3, "notice":"加固单手套"},
	{"cuff":50, "accessory":35, "eggs":3, "limit":3, "notice":"乳胶全身拘束衣Ⅰ型或Ⅱ型"},
]
# Read the current tier at contact, including for plates placed before a tier change.
const TRAPS := [
	{"bindings":2, "devices":2, "mark":600.0, "overdrive":60.0, "alarm":10},
	{"bindings":2, "devices":2, "mark":600.0, "overdrive":60.0, "alarm":10},
	{"bindings":3, "devices":2, "mark":720.0, "overdrive":75.0, "alarm":15},
	{"bindings":4, "devices":3, "mark":900.0, "overdrive":90.0, "alarm":20},
]
const TRAP_CUFF_ALTERNATIVE_FIT := 1.5
static var initial := 0
static var hardcore_requested := false
var value := 0
var tier: int:
	get: return tier_for(value)
var security_stage: int:
	get: return 5 if value >= 100 else (4 if value >= 90 else tier)
var loadout: Dictionary:
	get: return LOADOUT[security_stage]
var trap: Dictionary:
	get: return TRAPS[tier]
var sleeve_kind: int:
	get:
		if value >= 90: return Binding.Kind.REINFORCED_ARMBINDER
		return Binding.Kind.ARMBINDER if tier == 3 else -1
var fit: float:
	get: return BASE_FIT[tier] + maxi(0,value - 70) * 0.01

static func tier_for(points: int) -> int:
	if points >= 70: return 3
	if points >= 40: return 2
	return int(points >= 20)

func change(delta: int) -> void:
	value = clampi(value + delta, 70 if value >= 70 else 0, 100)

# One entry per set, independent of the number of occupied arm slots.
# Handcuffs can share the wrist with a rope set.
func _upper_site(body: Body, point: StringName) -> bool:
	return body.primary_family == Binding.Family.ROPE and (point in Upper.ALL_SLOTS or point == &"wrist")

func _can_add_upper(body: Body, wrist_will_be_cuffed := false, straight := false) -> bool:
	if straight and (not body.upper_rope or body.upper_rope.back != Upper.Back.STRAIGHT):
		return body.can_equip_upper_rope(Upper.Back.STRAIGHT, false, wrist_will_be_cuffed)
	if body.upper_rope: return body.can_refit_upper_rope(wrist_will_be_cuffed)
	return Upper.Back.values().any(body.can_equip_upper_rope.bind(false,wrist_will_be_cuffed))

func _fit_upper(body: Body, rng: RandomNumberGenerator, straight := false, trap := false) -> bool:
	var tightness := _trap_fit(&"") if trap else fit
	var wrist_fit := TRAP_CUFF_ALTERNATIVE_FIT if trap else fit
	if straight and (not body.upper_rope or body.upper_rope.back != Upper.Back.STRAIGHT):
		var face := body.upper_rope.front if body.upper_rope else rng.randi_range(0,Upper.Front.size()-1)
		return body.equip_upper_rope(face, Upper.Back.STRAIGHT, tier + 1, tightness, false, wrist_fit)
	if body.upper_rope: return body.refit_upper_rope(tightness, false, wrist_fit)
	var choices := Upper.Back.values().filter(body.can_equip_upper_rope)
	if choices.is_empty(): return false
	var front := rng.randi_range(0,Upper.Front.size()-1)
	var back: int = choices[rng.randi_range(0,choices.size()-1)]
	return body.equip_upper_rope(front,back,maxi(2,tier+1),tightness,false,wrist_fit)

# Older escort queues could place the chest wrap before the front tie.
func order_chest_rope(body: Body, points: Array) -> void:
	if body.primary_family != Binding.Family.ROPE or &"nipples_outer" not in points: return
	var tie := points.find_custom(func(point): return point in Upper.ALL_SLOTS)
	if tie < 0:
		if not body.can_equip_chest_rope(): points.erase(&"nipples_outer")
	elif points.find(&"nipples_outer") < tie:
		points.erase(&"nipples_outer")
		points.insert(tie, &"nipples_outer")

# Pick the hand configuration once, before adding sites to a queue or pool.
func _hand_points(body: Body, rng: RandomNumberGenerator, sets_only := false) -> Array:
	var rope := body.primary_family == Binding.Family.ROPE
	var options := []
	if (rope or tier >= 2) and body.can_equip_tape(Binding.Kind.TAPE_SEPARATE):
		options.append(Binding.TAPE_HANDS[0])
	if tier == 3 and body.can_equip_tape(Binding.Kind.TAPE_TOGETHER):
		options.append(Binding.TAPE_OUTER)
	if not options.is_empty():
		if sets_only or body.covered_by_tape(&"palm") or Binding.PALM_AND_FINGERS.all(body.is_worn) or rng.randi_range(0,99) < (75 if rope else 25):
			return [options.back() if rope else options[rng.randi_range(0,options.size()-1)]]
	return [] if sets_only else Binding.PALM_AND_FINGERS

func _roll_cuff(rng: RandomNumberGenerator) -> bool:
	return rng.randi_range(0,99) < loadout.cuff

func _random_site(point: StringName) -> bool:
	return point in Binding.CUFFS_BY_SLOT or point == &"palm" or point in Binding.TAPE_SLOTS

# Floor traps keep their own preset tension.
func _trap_fit(point: StringName) -> float:
	if point == &"ankle" and tier < 3: return 1.0
	if _random_site(point): return TRAP_CUFF_ALTERNATIVE_FIT
	return maxf(0.75, fit)

# Roll after choosing a site so extra variants do not increase its draw weight.
func _fit_limb(body: Body, point: StringName, rng: RandomNumberGenerator, locked: bool, with_upper := false, trap := false) -> void:
	var current := body.binding_at(point)
	if current and current.family == Binding.Family.CUFF: return
	var kind := body.default_kind(point)
	if point == &"wrist" and (with_upper or body.is_worn(Upper.WRIST_SLOT)):
		# A standalone wrist binding must give way to the incoming set.
		if not current and not _roll_cuff(rng): return
		kind = Binding.Kind.HANDCUFFS
	elif point in Binding.CUFFS_BY_SLOT:
		if _roll_cuff(rng):
			if point == &"ankle":
				kind = Binding.Kind.ANKLE_SHACKLES if tier == 3 else Binding.Kind.SHORT_ANKLE_SHACKLES
			else:
				kind = Binding.CUFFS_BY_SLOT[point][0]
		elif point == &"ankle" and body.allows_kind(Binding.Kind.LEATHER_ANKLE_CUFFS) and rng.randi_range(0,1) == 1:
			kind = Binding.Kind.LEATHER_ANKLE_CUFFS
	var tightness := _trap_fit(point) if trap else fit
	var metal: bool = Binding.TYPES[kind].get("family") == Binding.Family.CUFF
	body.equip_binding(point, kind, false, locked, tier == 2, tier == 3, 1.0 if metal else tightness)

# Equipment requests must not collide with egg placement sites in the queue.
const INSERT_FITTING := &"insert_wand"

func _uniform_points(body: Body, points: Array, rng: RandomNumberGenerator) -> Array:
	var result := []
	for point in points:
		if point in Binding.PALM_AND_FINGERS:
			if point == &"palm": result.append_array(_hand_points(body,rng))
		elif point != &"wrist" and _upper_site(body,point):
			if Upper.WRIST_SLOT in result: continue
			if _can_add_upper(body, &"wrist" in result, tier == 3):
				result.append(Upper.WRIST_SLOT)
		elif point == INSERT_FITTING or body.allows_kind(body.default_kind(point)):
			result.append(point)
	order_chest_rope(body,result)
	return result

func uniform_slots(body: Body, rng := RandomNumberGenerator.new()) -> Array:
	var slots := BASE.duplicate()
	if tier > 0: slots.append_array([&"nipples", &"nipples_outer"])
	if tier == 2:
		slots.append_array(MEDIUM)
	elif tier == 3:
		slots.append_array([&"eyes", &"neck"])
		for limb in Body.LIMBS:
			for point in limb:
				if point not in BASE: slots.append(point)
	if body.wearing_heels:
		slots.erase(&"toes")
	# Only fill vacancies on recapture. Keep each existing unit's clock and battery.
	if tier >= 2:
		var target: int = rng.randi_range(loadout.eggs,loadout.limit) if value >= 90 and value < 100 else loadout.eggs
		var missing := target - body.egg_slots().size()
		var sites := Binding.EGG_SITES.keys()
		for i in maxi(0,missing):
			slots.append(sites[rng.randi_range(0,sites.size()-1)])
	if tier >= 2 and not body.is_worn(Binding.WAND): slots.append(Binding.WAND)
	if tier == 3 and not body.is_worn(Binding.INSERT): slots.append(INSERT_FITTING)
	# The suit covers the other targets, so it must be fitted last.
	if sleeve_kind != -1: slots.append(&"armbinder")
	if value == 100: slots.append(Binding.SUIT_FRONT)
	return _uniform_points(body,slots,rng)

func _suit_kind(rng: RandomNumberGenerator) -> Binding.Kind:
	return Binding.Kind.LATEX_SUIT_II if value == 100 and rng.randi_range(0,1) == 1 else Binding.Kind.LATEX_SUIT

func fit_uniform_piece(body: Body, point: StringName, rng := RandomNumberGenerator.new()) -> void:
	if point == INSERT_FITTING:
		if tier == 3: body.equip_insert(tier)
		return
	if point == Binding.WAND:
		body.equip_wand(tier)
		return
	# Older saves can still have individual arm sites queued for recapture.
	if point != &"wrist" and _upper_site(body,point):
		_fit_upper(body,rng,tier == 3)
		return
	if point in Binding.EGG_SITES:
		body.equip_egg(point, tier)
		return
	if _random_site(point):
		var incoming := point == &"wrist" and tier >= 2 and body.primary_family == Binding.Family.ROPE and _can_add_upper(body,true,tier == 3)
		_fit_limb(body, point, rng, tier == 3, incoming)
		return
	var kind := body.default_kind(point)
	match point:
		Binding.SUIT_FRONT:
			if body.is_worn(point): return
			kind = _suit_kind(rng)
		&"armbinder":
			if sleeve_kind == -1: return
			kind = sleeve_kind
			var worn := body.binding_at(point)
			if worn and worn.kind == Binding.Kind.REINFORCED_ARMBINDER and kind != worn.kind: return
		&"nipples":
			if tier > 0:
				_equip_ring(body)
				return
		&"mouth":
			if tier >= 2: kind = Binding.Kind.HARNESS_GAG
	body.equip_binding(point, kind, point == &"mouth" and tier == 3, tier == 3, tier == 2, tier == 3, fit, tier)

func apply_uniform(body: Body, rng := RandomNumberGenerator.new()) -> void:
	body.refill_beads()
	if tier == 1:
		var points := BASE + LOW_START_EXTRA + [&"nipples", &"nipples_outer"]
		for point in _uniform_points(body,points,rng):
			if point == &"wrist" and body.primary_family == Binding.Family.ROPE:
				_fit_limb(body,point,rng,false,true)
			else:
				fit_uniform_piece(body,point,rng)
		return
	for point in uniform_slots(body,rng):
		fit_uniform_piece(body, point, rng)

func fit_trap_gear(body: Body, point: StringName, rng := RandomNumberGenerator.new()) -> void:
	if _upper_site(body,point) and (point != &"wrist" or _can_add_upper(body)):
		_fit_upper(body,rng,false,true)
		return
	if point in Binding.PALM_AND_FINGERS:
		var hands := _hand_points(body,rng)
		if hands.size() == 1: point = hands[0]
	_fit_limb(body,point,rng,true,false,true)

func head_trap(body: Body) -> void:
	var gag := body.binding_at(&"mouth")
	var harness := tier >= 2
	if not gag or gag.kind in Binding.LIGHT_GAGS or (harness and gag.kind in [Binding.Kind.BALL_GAG, Binding.Kind.OPENER, Binding.Kind.CLOTH_WAD]):
		var kind := Binding.Kind.HARNESS_GAG if harness else Binding.Kind.BALL_GAG
		body.equip_binding(&"mouth", kind, gag != null and gag.dildo_gag, true, false, false, _trap_fit(&"mouth"))
	else:
		body.add_lock(&"mouth")
	# Lock existing gear in place so another plate cannot repair it or lower its grade.
	var mask := body.binding_at(&"eyes")
	if not mask or mask.level < maxi(2, tier + 1):
		fit_trap_gear(body, &"eyes")
	else:
		body.add_lock(&"eyes")

func _equip_beads(body: Body) -> bool:
	return body.equip_beads(maxi(2,tier+1))

func stimulus_trap(body: Body, rng: RandomNumberGenerator) -> void:
	if body.covered_by_suit(&"nipples"): return
	var ring_added := false
	for i in trap.devices:
		# Roll again after each fitting. A ring and an outer wrap can share the chest.
		var choices: Array[Binding.Kind] = []
		if not ring_added:
			for ring in Binding.RINGS:
				if ring == Binding.Kind.BELL_RING and tier < 2: continue
				if body.can_fit_ring(ring): choices.append(ring)
		var chest := body.chest_belt_slot()
		var wrap := body.default_kind(chest)
		if not body.is_worn(chest) and (wrap != Binding.Kind.ROPE or body.can_equip_chest_rope()):
			choices.append(wrap)
		if not body.is_worn(&"vagina_outer"):
			choices.append(body.default_kind(&"vagina_outer"))
		if not body.is_worn(Binding.BEADS): choices.append(Binding.Kind.BEADS)
		if tier >= 2 and not body.is_worn(Binding.WAND): choices.append(Binding.Kind.WAND)
		if tier == 3 and not body.is_worn(Binding.INSERT): choices.append(Binding.Kind.INSERT_WAND)
		if body.egg_slots().size() < Binding.EGG_SLOTS.size():
			choices.append(Binding.Kind.VIBRATION_EGG)
		if choices.is_empty(): break
		var kind := choices[rng.randi_range(0, choices.size()-1)]
		if kind == Binding.Kind.BEADS:
			_equip_beads(body)
		elif kind == Binding.Kind.INSERT_WAND:
			body.equip_insert(tier)
		elif kind == Binding.Kind.WAND:
			body.equip_wand(tier)
		elif kind == Binding.Kind.VIBRATION_EGG:
			var sites := Binding.EGG_SITES.keys()
			body.equip_egg(sites[rng.randi_range(0, sites.size()-1)], tier)
		elif kind in Binding.RINGS:
			ring_added = true
			body.equip_binding(&"nipples", kind, false, false, tier == 2, tier == 3, _trap_fit(&"nipples"), tier)
		else:
			fit_trap_gear(body, &"vagina_outer" if kind in Binding.CROTCH_KINDS else chest, rng)

func _limb_pool(body: Body, rng: RandomNumberGenerator, projectile := false) -> Array:
	var pool := Body.LIMBS[0] + Body.LIMBS[1]
	for point in Binding.PALM_AND_FINGERS: pool.erase(point)
	# Keep sets that also cover the hands, including tape and sleeves.
	pool.append_array(_hand_points(body,rng,projectile))
	if projectile:
		pool.erase(&"sole")
		pool.erase(&"toes")
	return pool

func bind_trap(body: Body, rng: RandomNumberGenerator) -> void:
	# A full loadout can still be refastened. Preserve cuff types and never
	# replace a sleeve or reach through it to change a hidden piece.
	var vacant: Array[StringName] = []
	var occupied: Array[StringName] = []
	var add_upper := _can_add_upper(body)
	if add_upper: vacant.append(Upper.WRIST_SLOT)
	for point: StringName in _limb_pool(body,rng):
		if _upper_site(body,point) and (point != &"wrist" or add_upper): continue
		if body.covered_for_tools(point) or (point == &"toes" and body.wearing_heels): continue
		if body.is_worn(point) and body.binding_at(point).family == Binding.Family.CUFF: continue
		var pool := occupied if body.is_worn(point) and body.binding_at(point).kind != Binding.Kind.GARTER else vacant
		pool.append(point)
	var remaining: int = trap.bindings
	while remaining > 0:
		var pool := vacant
		if pool.is_empty(): pool = occupied
		if pool.is_empty(): break
		var j := pool.find(Upper.WRIST_SLOT if body.primary_family == Binding.Family.ROPE else &"wrist")
		var site: StringName = pool.pop_at(j if j >= 0 else rng.randi_range(0,pool.size()-1))
		var current := body.binding_at(site)
		if site == Upper.WRIST_SLOT:
			_fit_upper(body,rng,false,true)
		elif current and current.kind != Binding.Kind.GARTER:
			body.equip_binding(site, current.kind, false, true, tier == 2, tier == 3, _trap_fit(site))
		else:
			_fit_limb(body,site,rng,true,false,true)
			# A missed cuff roll over an existing wrist rope leaves this draw free.
			if not body.is_worn(site): continue
		remaining -= 1

func _ring_kind() -> Binding.Kind:
	return Binding.Kind.TENSION_RING if tier == 1 else Binding.Kind.VIBRATION_RING

func _equip_ring(body: Body, rng: RandomNumberGenerator = null) -> StringName:
	var kind := _ring_kind()
	# Fixed uniforms keep their preset. Only random draws split the ring weight.
	if rng and tier >= 2 and rng.randi_range(0,1) == 1: kind = Binding.Kind.BELL_RING
	if not body.can_fit_ring(kind): return &""
	body.equip_binding(&"nipples",kind,false,false,tier == 2,tier == 3,fit,tier)
	var worn := body.binding_at(&"nipples")
	return &"nipples" if worn and worn.kind == kind else &""

func _try_accessory(body: Body, rng: RandomNumberGenerator, other_available: bool) -> StringName:
	if tier == 0 or body.is_worn(Binding.SUIT_FRONT): return &""
	var ring := body.can_fit_ring(_ring_kind())
	var egg: bool = loadout.limit > 0 and body.egg_slots().size() < loadout.limit
	var wand := tier >= 2 and not body.is_worn(Binding.WAND)
	var beads := not body.is_worn(Binding.BEADS)
	var insert := tier == 3 and not body.is_worn(Binding.INSERT)
	if not ring and not egg and not wand and not beads and not insert: return &""
	if other_available and rng.randi_range(0,99) >= loadout.accessory: return &""
	if insert and rng.randi_range(0,int(ring)+int(egg)+int(wand)+int(beads)) == 0:
		return Binding.INSERT if body.equip_insert(tier) else &""
	if beads and rng.randi_range(0,int(ring)+int(egg)+int(wand)) == 0:
		return Binding.BEADS if _equip_beads(body) else &""
	if wand and rng.randi_range(0,int(ring)+int(egg)) == 0:
		return Binding.WAND if body.equip_wand(tier) else &""
	if ring and (not egg or rng.randi_range(0,1) == 0): return _equip_ring(body,rng)
	var sites := Binding.EGG_SITES.keys()
	return body.equip_egg(sites[rng.randi_range(0,sites.size()-1)],tier)

func add_random(body: Body, rng: RandomNumberGenerator, drone: bool, lock_added := false, projectile := false) -> StringName:
	var straight := not drone and sleeve_kind != -1
	var candidates := []
	var pool := _limb_pool(body,rng,projectile)
	if tier >= 2: pool.append_array([&"vagina_outer", body.chest_belt_slot()])
	pool.append(&"mouth")
	if not drone: pool.append_array([&"neck", Binding.MUZZLE])
	if tier >= 2: pool.append(&"eyes")
	if straight and not body.is_worn(Binding.SUIT_FRONT) and body.can_wear_armbinder():
		var sleeve := body.binding_at(&"armbinder")
		if not sleeve or (sleeve.kind == Binding.Kind.ARMBINDER and sleeve_kind == Binding.Kind.REINFORCED_ARMBINDER):
			candidates.append([&"armbinder", sleeve_kind])
	var add_upper := _can_add_upper(body, false, straight)
	if add_upper:
		candidates.append([Upper.WRIST_SLOT, Binding.Kind.UPPER_ROPE])
	for point in pool:
		if body.covered_for_tools(point) or (point == &"toes" and body.wearing_heels): continue
		if body.is_worn(point) and body.binding_at(point).kind != Binding.Kind.GARTER: continue
		var standard := body.default_kind(point)
		if not _upper_site(body,point) and body.allows_kind(standard) and standard in body.sample_kinds(point):
			candidates.append([point, standard])
		elif point == &"wrist" and body.primary_family == Binding.Family.ROPE:
			if body.is_worn(Upper.WRIST_SLOT):
				if _roll_cuff(rng): candidates.append([point, Binding.Kind.HANDCUFFS])
			elif not add_upper:
				candidates.append([point, standard])
	if not projectile:
		var accessory := _try_accessory(body, rng, not candidates.is_empty())
		if accessory: return accessory
	if candidates.is_empty():
		# An inspection adds one item. Finish the inner layers first.
		if drone or value != 100 or body.is_worn(Binding.SUIT_FRONT): return &""
		var sleeve := body.binding_at(&"armbinder")
		if not sleeve or sleeve.kind != Binding.Kind.REINFORCED_ARMBINDER: return &""
		candidates.append([Binding.SUIT_FRONT, _suit_kind(rng)])
	var choice: Array = candidates[rng.randi_range(0,candidates.size()-1)]
	var point: StringName = choice[0]
	var kind: int = choice[1]
	if kind == Binding.Kind.UPPER_ROPE:
		return point if _fit_upper(body,rng,straight) else &""
	if kind == Binding.Kind.HANDCUFFS:
		body.equip_binding(point, kind, false, true, false, false, 1.0)
		return point
	if _random_site(point):
		_fit_limb(body,point,rng,lock_added or tier == 3)
		return point if body.is_worn(point) else &""
	var variant_gag := false
	if point == &"mouth":
		if tier < 2:
			if not drone and rng.randi_range(0,1) == 1:
				kind = Binding.LIGHT_GAGS[rng.randi_range(0, Binding.LIGHT_GAGS.size() - 1)]
			elif not drone and rng.randi_range(0,1) == 1:
				kind = Binding.Kind.CLOTH_WAD
		else:
			variant_gag = tier == 3 or rng.randi_range(0,1) == 1
			if tier == 3 or not variant_gag: kind = Binding.Kind.HARNESS_GAG
			if tier == 2 and not drone and not variant_gag:
				kind = [Binding.Kind.HARNESS_GAG, Binding.Kind.OPENER, Binding.Kind.MOUTH_PLUG][rng.randi_range(0,2)]
	body.equip_binding(point, kind, variant_gag, lock_added or tier == 3, tier == 2, tier == 3, fit)
	return point if body.is_worn(point) else &""
