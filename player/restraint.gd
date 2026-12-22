extends RefCounted

const SensitiveEquipment := preload("res://player/sensitive_equipment.gd")
const Upper := preload("res://player/upper_rope_set.gd")
enum Kind { BELT, FINE_BELT, BALL_GAG, BLINDFOLD, CROTCH_BELT, HANDCUFFS, HARNESS_GAG, COLLAR, LEATHER_ANKLE_CUFFS, TOE_CUFFS, HIGH_HEELS, ARMBINDER, SHOULDER_STRAP, REINFORCED_ARMBINDER, REINFORCEMENT_BELT, LATEX_SUIT, BIT_GAG, VIBRATION_RING, ROPE, FINE_ROPE, VIBRATION_EGG, FINGER_CUFFS, SHORT_ANKLE_SHACKLES, ANKLE_SHACKLES, UPPER_ROPE, TENSION_RING, TAPE_SEPARATE, TAPE_TOGETHER, CROTCH_ROPE, GARTER, CLOTH_GAG, CHASTITY_BELT, WAND, BEADS, X_GAG, OPENER, MUZZLE, CLOTH_WAD, MOUTH_PLUG, PLUG_CORE, BELL_RING, LATEX_SUIT_II, INSERT_WAND }
# Neutral points on the 1488 x 2208 raised-leg canvas, including its 28 px border.
const FOOT_HOOKS := {
	&"toes": {"profile": &"foot", "back": false, "anchor": Vector2(1232,125), "radius": 16.0},
	&"sole": {"profile": &"foot", "back": false, "anchor": Vector2(1166,272), "radius": 20.0},
}
const HOOK_ASSISTS := [&"toes", &"sole"] + Upper.SHOULDERS
const TAPE_HANDS := [&"tape_left", &"tape_right"]
const TAPE_OUTER := &"tape_together"
const TAPE_SLOTS := TAPE_HANDS + [TAPE_OUTER]
const TAPE_KINDS := [Kind.TAPE_SEPARATE, Kind.TAPE_TOGETHER]
const PALM_AND_FINGERS := [&"palm", &"fingers"]
const SUIT_HANDS := [&"wrist", Upper.WRIST_SLOT] + PALM_AND_FINGERS + TAPE_SLOTS
const CHEST_SLOTS := [&"nipples", &"nipples_outer"]
const PASSIVE_RINGS := [Kind.TENSION_RING, Kind.BELL_RING]
const RINGS := [Kind.TENSION_RING, Kind.VIBRATION_RING, Kind.BELL_RING]
const BELL_PULL := {3:0.3, 4:0.5}
enum Family { OTHER, LEATHER, CUFF, COLLAR, ROPE }
enum State { TIGHT, FITTED, LOOSE, FAILING }
enum Method { STRUGGLE, SLIP, UNTIE, CUT, OIL, KEY, PICK }
const CHEST_ROPE_METHODS := [Method.CUT, Method.UNTIE]
const STATE_NAMES := ["紧勒", "贴身", "松脱", "即将失效"]
const LIGHT_GAGS := [Kind.BIT_GAG, Kind.CLOTH_GAG, Kind.X_GAG]
const MOUTH_KINDS := [Kind.BALL_GAG, Kind.HARNESS_GAG, Kind.OPENER, Kind.CLOTH_WAD, Kind.MOUTH_PLUG] + LIGHT_GAGS
const BIT_GAG_PENALTY_PERCENT := 20
const METAL_CUFF_DURABILITY := 999.0
const SHACKLES := [Kind.HANDCUFFS, Kind.FINGER_CUFFS, Kind.SHORT_ANKLE_SHACKLES, Kind.ANKLE_SHACKLES]
const CUFFS_BY_SLOT := {
	&"wrist": [Kind.HANDCUFFS],
	&"fingers": [Kind.FINGER_CUFFS],
	&"ankle": [Kind.LEATHER_ANKLE_CUFFS, Kind.SHORT_ANKLE_SHACKLES, Kind.ANKLE_SHACKLES],
	&"toes": [Kind.TOE_CUFFS],
}
const BELT_GRADES := ["普通", "高级", "强化"]
const BELT_NAMES := {Kind.BELT: "拘束皮带", Kind.FINE_BELT: "细拘束皮带"}
const ROPE_COLORS := ["浅棕", "红色", "蓝色"]
const ROPE_NAMES := {Kind.ROPE: "拘束绳", Kind.FINE_ROPE: "细拘束绳", Kind.UPPER_ROPE: "上身绳缚", Kind.CROTCH_ROPE: "股绳"}
const CROTCH_KINDS := [Kind.CROTCH_BELT, Kind.CROTCH_ROPE, Kind.CHASTITY_BELT]
const CrotchGear := preload("res://items/crotch_belt.tres")
const Motor := preload("res://player/vibration/motor.gd")
const BEADS := &"anus_inner"
const BEAD_SIZES := {
	2: {"label":"小型","strength":7,"gain":3,"pulse":1.0},
	3: {"label":"中型","strength":10,"gain":5,"pulse":1.5},
	4: {"label":"大型","strength":13,"gain":7,"pulse":2.0},
}
const PLUG_CORE := &"plug_core"
const MUZZLE := &"muzzle"
const MUZZLE_STRUGGLE := [0.0, 0.25, 0.5, 0.75]
const INSERT := &"vagina_inner"
const INSERT_PULL := [0.0, 0.50, 0.65, 0.80]
const WAND := &"wand"
const EGG_SLOTS := [&"egg_1", &"egg_2", &"egg_3"]
const EGG_SITES := {&"anus_inner":"后庭内", &"vagina_inner":"小穴内"}
var egg_site := &""
const RING_RELEASE_GAIN := {Kind.TENSION_RING: 2.0, Kind.BELL_RING: 2.0, Kind.VIBRATION_RING: Motor.RELEASE_GAIN}
var motor: Motor
var is_accessory: bool:
	get: return kind in RINGS or kind in [Kind.VIBRATION_EGG, Kind.GARTER, Kind.WAND, Kind.INSERT_WAND, Kind.BEADS]
const TYPES := {
	Kind.BEADS: {"name":"拉珠", "level":3, "maximum":100.0, "ordinary_lock":false},
	Kind.INSERT_WAND: {"name":"插入式震动棒", "level":4, "maximum":1.0, "ordinary_lock":false},
	Kind.WAND: {"name":"震动棒", "level":3, "maximum":1.0, "ordinary_lock":false},
	Kind.GARTER: {"name":"腿环", "level":2, "maximum":1.0, "ordinary_lock":false},
	Kind.TAPE_SEPARATE: {"name": "胶带·分别包裹", "level": 2, "maximum": 36.0, "ordinary_lock": false},
	Kind.TAPE_TOGETHER: {"name": "胶带·全部包裹", "level": 2, "maximum": 36.0, "ordinary_lock": false},
	Kind.VIBRATION_EGG: {"name":"跳蛋", "level":2, "maximum":1.0, "ordinary_lock":false},
	Kind.BELL_RING: {"name":"铃铛乳环", "level":3, "maximum":1.0, "ordinary_lock":false},
	Kind.TENSION_RING: {"name":"乳环", "level":2, "maximum":1.0, "ordinary_lock":false},
	Kind.VIBRATION_RING: {"name":"震动乳环", "level":2, "maximum":1.0, "ordinary_lock":false},
	Kind.LATEX_SUIT_II: {"name":"乳胶全身拘束衣Ⅱ型", "level":5, "maximum":999.0, "ordinary_lock":false},
	Kind.LATEX_SUIT: {"name": "乳胶全身拘束衣", "level": 5, "maximum": 999.0},
	Kind.BELT: {"name": BELT_GRADES[0] + BELT_NAMES[Kind.BELT], "family": Family.LEATHER, "level": 2, "maximum": 60.0},
	Kind.FINE_BELT: {"name": BELT_GRADES[0] + BELT_NAMES[Kind.FINE_BELT], "family": Family.LEATHER, "level": 2, "maximum": 36.0},
	Kind.ROPE: {"name": BELT_GRADES[0] + ROPE_NAMES[Kind.ROPE], "family": Family.ROPE, "level": 2, "maximum": 60.0},
	Kind.UPPER_ROPE: {"name": BELT_GRADES[0] + ROPE_NAMES[Kind.UPPER_ROPE], "family": Family.ROPE, "level": 2, "maximum": 60.0},
	Kind.FINE_ROPE: {"name": BELT_GRADES[0] + ROPE_NAMES[Kind.FINE_ROPE], "family": Family.ROPE, "level": 2, "maximum": 36.0},
	Kind.CLOTH_GAG: {"name": "白布口塞", "level": 1, "maximum": 30.0},
	Kind.MOUTH_PLUG: {"name": "口栓", "level": 3, "maximum": 60.0},
	Kind.PLUG_CORE: {"name": "口栓内件", "level": 3, "maximum": 24.0, "ordinary_lock": false},
	Kind.CLOTH_WAD: {"name": "布团", "level": 2, "maximum": 45.0},
	Kind.MUZZLE: {"name": "口套", "level": 3, "maximum": 60.0},
	Kind.X_GAG: {"name": "X形胶带堵嘴", "level": 1, "maximum": 30.0},
	Kind.OPENER: {"name": "开口器", "level": 3, "maximum": 45.0},
	Kind.BIT_GAG: {"name": "口衔", "level": 1, "maximum": 30.0},
	Kind.BALL_GAG: {"name": "普通口球", "dildo_name": "普通假阳具口球", "level": 2, "maximum": 45.0},
	Kind.BLINDFOLD: {"name": "皮革眼罩", "family": Family.LEATHER, "level": 2, "maximum": 60.0},
	Kind.CROTCH_ROPE: {"name": BELT_GRADES[0] + ROPE_NAMES[Kind.CROTCH_ROPE], "family": Family.ROPE, "level": 2, "maximum": 60.0, "gear": CrotchGear},
	Kind.CROTCH_BELT: {"name": "股间皮带", "family": Family.LEATHER, "ordinary_lock": true, "level": 2, "maximum": 60.0, "gear": CrotchGear},
	Kind.CHASTITY_BELT: {"name": "贞操带", "family": Family.LEATHER, "ordinary_lock": true, "level": 2, "maximum": 60.0, "gear": CrotchGear},
	Kind.FINGER_CUFFS: {"name": "手指铐", "family": Family.CUFF, "level": 0, "maximum": METAL_CUFF_DURABILITY},
	Kind.SHORT_ANKLE_SHACKLES: {"name": "踝短镣", "family": Family.CUFF, "level": 0, "maximum": METAL_CUFF_DURABILITY},
	Kind.ANKLE_SHACKLES: {"name": "踝镣铐", "family": Family.CUFF, "level": 0, "maximum": METAL_CUFF_DURABILITY},
	Kind.HANDCUFFS: {"name": "手铐", "family": Family.CUFF, "level": 0, "maximum": METAL_CUFF_DURABILITY},
	Kind.ARMBINDER: {"name": "单手套", "family": Family.LEATHER, "level": 3, "maximum": 180.0},
	Kind.REINFORCED_ARMBINDER: {"name": "加固单手套", "family": Family.LEATHER, "level": 3, "maximum": 180.0},
	Kind.REINFORCEMENT_BELT: {"name": "加固拘束皮带", "family": Family.LEATHER, "level": 3, "maximum": 60.0},
	Kind.SHOULDER_STRAP: {"name": "单手套肩带", "family": Family.LEATHER, "level": 2, "maximum": 45.0},
	Kind.HIGH_HEELS: {"name": "高跟鞋", "level": 2, "maximum": 60.0},
	Kind.TOE_CUFFS: {"name": "趾铐", "family": Family.CUFF, "level": 0, "maximum": METAL_CUFF_DURABILITY},
	Kind.HARNESS_GAG: {"name": "马具口球", "dildo_name": "马具假阳具口球", "level": 3, "maximum": 60.0},
	Kind.COLLAR: {"name": "普通皮革项圈", "family": Family.COLLAR, "level": 2, "maximum": 60.0},
	Kind.LEATHER_ANKLE_CUFFS: {"name": "皮革踝铐", "family": Family.LEATHER, "level": 2, "maximum": 90.0},
}
const SLIP_BASE_THRESHOLD := 0.50
const SLIP_THRESHOLD_PER_DEX := 0.04
const SLIP_PROGRESS_BONUS := 1.0
const COLLAR_STAMINA_FACTORS := [1.5, 1.25, 1.0, 1.0]
const STRUGGLE_SCALE := 2.0
const LOCK_BREAK_STRENGTH := 10
const MAX_TIGHTEN_RATIO := 2.0
const FITTED_RATIO := 0.75
const LOOSE_RATIO := 0.50
const MAX_LEVEL := 5
const ADVANCED_BELT_NAME := "高级皮革拘束带"
const ADVANCED_BELT_LEVEL := 3

var kind: Kind
var is_tape: bool:
	get: return kind in TAPE_KINDS
var is_chest_rope := false:
	set(value):
		is_chest_rope = value and kind == Kind.ROPE
		if is_chest_rope:
			slip_max_durability = 0.0
			slip_durability = 0.0
			oiled_slips = 0
var upper_rope: Upper
var is_sleeve: bool:
	get: return kind in [Kind.ARMBINDER, Kind.REINFORCED_ARMBINDER]
var reinforcements: Array = []
var navy := false:
	set(value): navy = value and supports_advanced_belt(kind)
var advanced := false:
	set(value): advanced = value and supports_advanced_belt(kind)
var dildo_gag := false
# Reconstructed from the independently saved core when the equipment set is refreshed.
var plug_open := false
var deep_gag: bool:
	get: return kind == Kind.LATEX_SUIT_II or dildo_gag or (kind == Kind.MOUTH_PLUG and not plug_open)
var leaking := false

func puncture() -> bool:
	if kind != Kind.LATEX_SUIT_II or leaking: return false
	leaking = true
	durability = original_durability * FITTED_RATIO
	return true

var display_name: String:
	get:
		if leaking: return "漏气的拘束衣"
		if kind == Kind.BEADS: return BEAD_SIZES[level].label + TYPES[kind].name
		if upper_rope:
			return BELT_GRADES[level - 2] + Upper.FRONT_LABELS[upper_rope.front] + "＋" + Upper.BACK_LABELS[upper_rope.back]
		if BELT_NAMES.has(kind) or ROPE_NAMES.has(kind):
			return belt_name(kind, level == ADVANCED_BELT_LEVEL, level == 4, CHEST_SLOTS[0] if is_chest_rope else &"")
		if navy or advanced: return belt_name(kind, advanced, navy)
		return TYPES[kind].dildo_name if dildo_gag else TYPES[kind].name
var gear: SensitiveEquipment
# The contact profile is independent of the sleeve's normal tool reach.
const SLEEVE_ZIP := {"profile": &"sleeve_zip", "back": true, "anchor": Vector2(762, 1067), "radius": 20.0, "blocker": &"armbinder_upper_band"}
const SUIT_FRONT := &"suit"
const SUIT_BACK := &"suit_back"
const SUIT_ZIPS := {
	SUIT_FRONT: {"profile": &"neck_front", "back": false, "anchor": Vector2(331, 463), "radius": 32.0},
	SUIT_BACK: {"profile": &"neck_back", "back": true, "anchor": Vector2(784, 879), "radius": 40.0},
}
const ZIPPERS := {Kind.LATEX_SUIT: SUIT_ZIPS, Kind.ARMBINDER: SLEEVE_ZIP, Kind.REINFORCED_ARMBINDER: SLEEVE_ZIP}
const STRAP_ANCHORS := {&"shoulder_left": Vector2(615, 655), &"shoulder_right": Vector2(886, 649)}
# Source pixels, in anatomical left/right order. The front view reverses screen sides.
const FRONT_STRAPS := [Vector2(456, 500), Vector2(207, 500)]
const FRONT_ROPES := [
	[Vector2(420, 497), Vector2(238, 500)],
	[Vector2(391, 499), Vector2(263, 504)],
]
const REAR_ROPES := [
	[Vector2(520, 505), Vector2(659, 550)],
	[Vector2(540, 520), Vector2(688, 553)],
	[Vector2(443, 550), Vector2(663, 582)],
]
var zipper_open := false
var upper_band := false
var assist_hook: Node2D
var hook_assisted: bool:
	get: return is_instance_valid(assist_hook)

var suit_locks := 0

# Both zipper contacts address the same garment. A lock only blocks its own slider.
static func zipper_label(slot: StringName) -> String:
	if slot == SUIT_FRONT: return "前颈拉链"
	if slot == SUIT_BACK: return "后颈拉链"
	return "单手套拉链"

# Individual results describe just the affected piece, not its entire set.
func target_name(slot: StringName, site: String) -> String:
	if upper_rope and slot != &"":
		if slot in Upper.SHOULDERS: return site + "绳"
		if slot == Upper.WRIST_SLOT: return "腕绳"
		return site + "的绳索"
	if kind == Kind.TAPE_SEPARATE: return site + "的胶带"
	if kind == Kind.TAPE_TOGETHER: return "缠住双手的胶带"
	if kind == Kind.SHOULDER_STRAP: return site + "带"
	if kind == Kind.REINFORCEMENT_BELT: return site
	return display_name

func locked_at(slot: StringName) -> bool:
	if kind != Kind.LATEX_SUIT: return has_lock
	return (suit_locks & (2 if slot == SUIT_BACK else 1)) != 0

func set_locked_at(slot: StringName, locked: bool) -> void:
	if kind != Kind.LATEX_SUIT:
		has_lock = locked
		return
	var bit := 2 if slot == SUIT_BACK else 1
	suit_locks = (suit_locks | bit) if locked else (suit_locks & ~bit)

func can_unzip(slot: StringName = SUIT_FRONT) -> bool:
	if kind == Kind.LATEX_SUIT:
		return SUIT_ZIPS.has(slot) and not locked_at(slot)
	return ZIPPERS.has(kind) and not has_lock and not zipper_open

func hook_target(slot: StringName, rear := true) -> Dictionary:
	if kind == Kind.LATEX_SUIT: return SUIT_ZIPS.get(slot, {})
	if ZIPPERS.has(kind):
		return ZIPPERS[kind]
	if FOOT_HOOKS.has(slot): return FOOT_HOOKS[slot]
	var side := Upper.SHOULDERS.find(slot)
	if side >= 0:
		var anchor: Vector2 = STRAP_ANCHORS[slot] if rear else FRONT_STRAPS[side]
		if upper_rope:
			anchor = REAR_ROPES[upper_rope.back][side] if rear else FRONT_ROPES[upper_rope.front][side]
		return {"profile": slot, "back": rear, "anchor": anchor, "radius": 21.0 if rear and not upper_rope else 12.0}
	return {}

var is_shackle: bool:
	get: return kind in SHACKLES
var has_lock := false:
	get: return suit_locks != 0 if kind == Kind.LATEX_SUIT else has_lock
	set(value):
		if kind == Kind.LATEX_SUIT: suit_locks = 3 if value else 0
		else: has_lock = value and kind != Kind.LATEX_SUIT_II and family != Family.ROPE and not is_tape
var lock_kind: StringName:
	get:
		if not has_lock:
			return &""
		return &"restraint" if TYPES[kind].get("ordinary_lock", gear == null) else &"special_restraint"
var family: Family:
	get: return TYPES[kind].get("family", Family.OTHER)
var lockable: bool:
	get: return family != Family.ROPE and TYPES[kind].get("ordinary_lock", gear == null)
var has_hand_fastening: bool:
	get: return not is_tape and kind not in [Kind.PLUG_CORE, Kind.SHOULDER_STRAP, Kind.LATEX_SUIT, Kind.LATEX_SUIT_II] and family != Family.CUFF and (not gear or (gear.escape_methods & (1 << Method.UNTIE)) != 0)
var has_slip_track: bool:
	get: return not is_chest_rope and not is_tape and kind not in [Kind.PLUG_CORE, Kind.LATEX_SUIT, Kind.LATEX_SUIT_II] and not is_shackle and not upper_band and not is_accessory and not gear and family != Family.COLLAR and kind != Kind.LEATHER_ANKLE_CUFFS
var difficulty: int:
	get: return level if level > 0 else 2
var _practice_level: int
var level: int:
	get:
		if kind in MOUTH_KINDS: return TYPES[kind].level
		if navy: return 4
		if _practice_level > 0: return _practice_level
		return ADVANCED_BELT_LEVEL if advanced else TYPES[kind].level
var original_durability: float:
	get: return TYPES[kind].maximum
var max_durability: float
var durability: float
var slip_max_durability: float
var slip_durability: float
var oiled_slips := 0

func _init(type: Kind, practice_level := 0, advanced_belt := false) -> void:
	kind = type
	if kind == Kind.BELL_RING and practice_level not in BELL_PULL: practice_level = 3
	if kind == Kind.BEADS and practice_level not in BEAD_SIZES: practice_level = 3
	advanced = advanced_belt
	has_lock = family == Family.CUFF or type == Kind.LEATHER_ANKLE_CUFFS
	if TYPES[kind].has("gear"):
		gear = TYPES[kind].gear.duplicate()
	_practice_level = 0 if is_tape or is_shackle or kind in [Kind.LATEX_SUIT, Kind.LATEX_SUIT_II, Kind.INSERT_WAND] else clampi(practice_level, 0, MAX_LEVEL)
	if kind in [Kind.VIBRATION_RING, Kind.VIBRATION_EGG, Kind.WAND, Kind.INSERT_WAND]: motor = Motor.new(level,kind in [Kind.WAND, Kind.INSERT_WAND])
	max_durability = initial_for(Method.STRUGGLE)
	durability = max_durability
	slip_max_durability = original_durability if has_slip_track else 0.0
	slip_durability = slip_max_durability

static func belt_name(type: Kind, high: bool, blue := false, slot := &"") -> String:
	var grade: String = BELT_GRADES[2 if blue else (1 if high else 0)]
	if is_chest_rope_at(slot, type): return grade + "胸绳"
	if type == Kind.CHASTITY_BELT: return (grade if high or blue else "") + TYPES[type].name
	if ROPE_NAMES.has(type):
		return grade + ROPE_NAMES[type]
	if BELT_NAMES.has(type):
		return grade + BELT_NAMES[type]
	if type == Kind.LEATHER_ANKLE_CUFFS:
		return "深蓝皮革踝铐" if blue else ("高级皮革踝铐" if high else TYPES[type].name)
	return "深蓝皮革拘束带" if blue else (ADVANCED_BELT_NAME if high else TYPES[type].name)

static func is_ordinary(type: Kind) -> bool:
	return BELT_NAMES.has(type) or (type in [Kind.ROPE, Kind.FINE_ROPE])

static func supports_advanced_belt(type: Kind) -> bool:
	return is_ordinary(type) or type in CROTCH_KINDS or type in [Kind.COLLAR, Kind.LEATHER_ANKLE_CUFFS]

static func is_chest_rope_at(slot: StringName, type: int) -> bool:
	return type == Kind.ROPE and slot in CHEST_SLOTS

static func chest_rope_supported(worn: Dictionary) -> bool:
	# Saved rows share the enclosing set. Live anchors must share the actual instance.
	var combo: Upper
	for point in Upper.CHEST_ANCHORS:
		var piece = worn.get(point)
		if piece is Dictionary:
			if piece.get("kind") != Kind.UPPER_ROPE: return false
		else:
			if not piece or piece.kind != Kind.UPPER_ROPE or not piece.upper_rope: return false
			if combo and piece.upper_rope != combo: return false
			combo = piece.upper_rope
	return true

static func has_separate_tape(worn: Dictionary) -> bool:
	return worn.has(TAPE_HANDS[0]) or worn.has(TAPE_HANDS[1])

static func covered_by_tape(worn: Dictionary, slot: StringName) -> bool:
	if slot in TAPE_HANDS: return worn.has(TAPE_OUTER)
	return slot in PALM_AND_FINGERS and (worn.has(TAPE_OUTER) or has_separate_tape(worn))

static func hand_capacity(worn: Dictionary) -> int:
	if worn.has(SUIT_FRONT) or worn.has(&"armbinder") or worn.has(TAPE_OUTER): return 0
	if has_separate_tape(worn): return 1
	return 2 - int(worn.has(&"palm")) - int(worn.has(&"fingers"))

static func kind_for(slot: StringName, primary := Family.LEATHER) -> Kind:
	if slot in TAPE_HANDS: return Kind.TAPE_SEPARATE
	if slot == TAPE_OUTER: return Kind.TAPE_TOGETHER
	if slot == WAND: return Kind.WAND
	if slot in EGG_SLOTS or slot in EGG_SITES: return Kind.VIBRATION_EGG
	match slot:
		&"vagina_outer", &"anus": return Kind.CROTCH_ROPE if primary == Family.ROPE else Kind.CROTCH_BELT
		&"armbinder": return Kind.ARMBINDER
		Upper.WRIST_SLOT: return Kind.UPPER_ROPE
		&"armbinder_upper_band", &"armbinder_wrist_band": return Kind.REINFORCEMENT_BELT
		&"shoulder_left", &"shoulder_right": return Kind.SHOULDER_STRAP
		&"footwear": return Kind.HIGH_HEELS
		&"suit": return Kind.LATEX_SUIT
		&"eyes": return Kind.BLINDFOLD
		PLUG_CORE: return Kind.PLUG_CORE
		MUZZLE: return Kind.MUZZLE
		&"mouth": return Kind.BALL_GAG
		&"neck": return Kind.COLLAR
		&"palm", &"fingers", &"sole", &"toes": return Kind.FINE_ROPE if primary == Family.ROPE else Kind.FINE_BELT
	return Kind.ROPE if primary == Family.ROPE else Kind.BELT

func remaining_for(method: Method) -> float:
	return slip_durability if method == Method.SLIP else durability

func bead_strength() -> int:
	return ceili(bead_count() * int(BEAD_SIZES[level].strength) / 10.)

func bead_count() -> int:
	return clampi(ceili(durability / 10.0),0,10)

func initial_for(method: Method) -> float:
	if kind == Kind.BEADS: return 100.0
	if family == Family.CUFF or kind in [Kind.LATEX_SUIT, Kind.LATEX_SUIT_II]:
		return original_durability
	return original_durability if method in [Method.SLIP, Method.OIL] else original_durability * STRUGGLE_SCALE

func set_fit(ratio: float, keep_modifiers := false) -> void:
	if kind in [Kind.LATEX_SUIT, Kind.LATEX_SUIT_II]: return
	durability = initial_for(Method.STRUGGLE) * ratio
	max_durability = maxf(durability, max_durability if keep_modifiers else initial_for(Method.STRUGGLE))
	if has_slip_track:
		slip_durability = initial_for(Method.SLIP) * ratio
		slip_max_durability = maxf(slip_durability, slip_max_durability if keep_modifiers else initial_for(Method.SLIP))
	if not keep_modifiers: oiled_slips = 0

# A finite limit also keeps the lock on if linked wear exhausts the slip track.
func struggle_damage_limit(strength: int) -> float:
	if not has_lock or strength >= LOCK_BREAK_STRENGTH:
		return INF
	if strength <= 0:
		return 0.0
	var floor_amount := initial_for(Method.STRUGGLE) * (LOCK_BREAK_STRENGTH - strength) / LOCK_BREAK_STRENGTH
	return maxf(0.0, snappedf(durability - floor_amount, 0.000001))

func remaining_ratio(method: Method) -> float:
	return remaining_for(method) / initial_for(method)

func action_dexterity(player_dexterity: int) -> int:
	return 0 if kind == Kind.REINFORCEMENT_BELT else player_dexterity

func slip_floor_ratio() -> float:
	var floor_ratio := 0.0
	for belt in reinforcements:
		floor_ratio = maxf(floor_ratio, belt.state_ratio(Method.STRUGGLE))
	return floor_ratio

func state_ratio(method: Method) -> float:
	var raw := remaining_ratio(method)
	return maxf(raw, slip_floor_ratio()) if method == Method.SLIP else raw

func slip_room() -> float:
	return maxf(0.0, slip_durability - slip_floor_ratio() * initial_for(Method.SLIP))

func slip_progress() -> float:
	return clampf(1.0 - state_ratio(Method.SLIP), 0.0, 1.0)

func slip_damage_factor() -> float:
	return 1.0 + SLIP_PROGRESS_BONUS * slip_progress()

func released_by(method: Method) -> bool:
	if is_tape: return method == Method.STRUGGLE and durability <= 0.0
	if is_chest_rope: return method == Method.CUT and durability <= 0.0
	if is_shackle:
		return false
	if method == Method.SLIP:
		return state_ratio(method) <= 0.0
	return durability <= 0.0 or (has_slip_track and slip_max_durability <= 0.0 and slip_floor_ratio() <= 0.0)

func state(method := Method.STRUGGLE) -> State:
	var ratio := state_ratio(method)
	if ratio > FITTED_RATIO: return State.TIGHT
	if ratio > LOOSE_RATIO: return State.FITTED
	if ratio > 0.25: return State.LOOSE
	return State.FAILING

func gag_cast_chance(by_hand := false) -> float:
	if kind in LIGHT_GAGS and (not by_hand or kind == Kind.CLOTH_GAG):
		return 1.0 - BIT_GAG_PENALTY_PERCENT / 100.0
	if by_hand:
		return 1.0
	if kind == Kind.LATEX_SUIT_II: return 0.0
	if not deep_gag:
		return 0.5
	return 0.25 if state(Method.STRUGGLE) >= State.LOOSE or state(Method.SLIP) >= State.LOOSE else 0.0

# Record the actual gain on each track so the 200% cap cannot be used to
# loosen an already tight binding by repeatedly moving the same item.
var storage_gains: Array[Vector4] = []

func set_storage_load(count: int) -> void:
	while storage_gains.size() < count:
		var before := Vector4(durability, max_durability, slip_durability, slip_max_durability)
		receive_escape_damage(-0.2 * initial_for(Method.STRUGGLE), Method.STRUGGLE, true)
		storage_gains.append(Vector4(durability, max_durability, slip_durability, slip_max_durability) - before)
	while storage_gains.size() > count:
		var gain: Vector4 = storage_gains.pop_back()
		max_durability = maxf(0.0, snappedf(max_durability - gain.y, 0.0001))
		durability = clampf(snappedf(durability - gain.x, 0.0001), 0.0, max_durability)
		slip_max_durability = maxf(0.0, snappedf(slip_max_durability - gain.w, 0.0001))
		slip_durability = clampf(snappedf(slip_durability - gain.z, 0.0001), 0.0, slip_max_durability)

func receive_escape_damage(amount: float, method: Method, direct: bool) -> void:
	if leaking:
		if method == Method.STRUGGLE and amount > 0.0:
			durability = maxf(0.0,snappedf(durability - amount,0.000001))
		return
	if kind in [Kind.LATEX_SUIT, Kind.LATEX_SUIT_II] or (is_chest_rope and amount >= 0.0): return
	if method == Method.STRUGGLE:
		if amount < 0.0:
			if direct:
				var gain := -amount
				max_durability = minf(initial_for(method) * MAX_TIGHTEN_RATIO, snappedf(max_durability + gain, 0.000001))
				durability = minf(max_durability, snappedf(durability + gain, 0.000001))
				if has_slip_track:
					var slip_gain := gain / STRUGGLE_SCALE
					slip_max_durability = minf(original_durability * MAX_TIGHTEN_RATIO, snappedf(slip_max_durability + slip_gain, 0.000001))
					slip_durability = minf(slip_max_durability, snappedf(slip_durability + slip_gain, 0.000001))
			return
		_lower_struggle_limit(amount)
		if has_slip_track:
			_lower_slip_limit(amount / STRUGGLE_SCALE)
		return
	if not has_slip_track:
		return
	if method == Method.SLIP and amount < 0.0:
		if direct:
			slip_durability = minf(slip_max_durability, slip_durability - amount)
		return
	var bonus := direct and oiled_slips > 0 and amount > 0.0 and slip_durability > 0.0
	slip_durability -= minf(slip_room(), amount * (2.0 if bonus else 1.0))
	if bonus:
		oiled_slips -= 1

func apply_tool(method: Method, fraction: float) -> bool:
	if method not in [Method.CUT, Method.OIL] or not allows(method):
		return false
	var loss := initial_for(method) * (6 - difficulty) * fraction
	if leaking:
		receive_escape_damage(loss,Method.STRUGGLE,true)
		return durability <= 0.0
	if method == Method.OIL:
		_lower_slip_limit(loss)
		oiled_slips = 3
		return slip_max_durability == 0.0 and not is_sleeve and kind not in [Kind.HIGH_HEELS, Kind.SHOULDER_STRAP]
	_lower_struggle_limit(loss * (2.0 if family == Family.ROPE else 1.0))
	return max_durability == 0.0

func _lower_struggle_limit(loss: float) -> void:
	max_durability = maxf(0.0, snappedf(max_durability - loss, 0.000001))
	durability = minf(durability, max_durability)

func _lower_slip_limit(loss: float) -> void:
	slip_max_durability = maxf(0.0, snappedf(slip_max_durability - loss, 0.000001))
	slip_durability = minf(slip_durability, slip_max_durability)

static func slip_threshold(dexterity: int) -> float:
	return SLIP_BASE_THRESHOLD + SLIP_THRESHOLD_PER_DEX * maxi(0, dexterity)

func allows(method: Method, dexterity := 0) -> bool:
	if is_tape or kind == Kind.PLUG_CORE: return method == Method.STRUGGLE
	if is_chest_rope: return method in CHEST_ROPE_METHODS
	if kind == Kind.BEADS: return method in [Method.STRUGGLE, Method.UNTIE]
	if kind == Kind.WAND: return false
	if is_accessory: return method == Method.UNTIE
	if method in [Method.KEY, Method.PICK]:
		return has_lock
	if leaking: return method in [Method.STRUGGLE,Method.CUT]
	if kind in [Kind.LATEX_SUIT, Kind.LATEX_SUIT_II]: return false
	if method == Method.UNTIE:
		return has_hand_fastening and not has_lock
	if method in [Method.SLIP, Method.OIL] and not has_slip_track:
		return false
	if family == Family.COLLAR:
		return method == Method.CUT
	if family == Family.CUFF and method in [Method.CUT, Method.STRUGGLE]:
		return false
	if kind == Kind.HIGH_HEELS and method == Method.SLIP and has_lock:
		return false
	if kind in [Kind.BLINDFOLD, Kind.HIGH_HEELS, Kind.SHOULDER_STRAP] and method == Method.STRUGGLE:
		return false
	if gear and (gear.escape_methods & (1 << method)) == 0:
		return false
	if method in [Method.CUT, Method.OIL]:
		return true
	if method == Method.SLIP:
		if slip_floor_ratio() > 0.0 and slip_room() <= 0.000001:
			return false
		return minf(remaining_ratio(Method.STRUGGLE), state_ratio(Method.SLIP)) <= slip_threshold(action_dexterity(dexterity)) + 0.000000001
	return method == Method.STRUGGLE

func base_effort(attribute: int) -> float:
	return (4.0 + 2.0 * attribute) / (1.0 + 0.35 * (difficulty - 1))

func slip_stroke_effort(dexterity: int) -> float:
	return base_effort(action_dexterity(dexterity)) * (0.35 if state(Method.SLIP) == State.TIGHT else 0.65)
