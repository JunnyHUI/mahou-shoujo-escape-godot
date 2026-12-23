extends Resource

enum Method { NONE = 0, MOUTH = 1, HANDS = 2, BOTH = 3, FREE = 4 }
enum Effect { PERCEPTION, UNLOCK, BOLT, MUSCLE, DECOY, INVISIBLE, CALM, BURST, BLADE, TELEPORT, DAZZLE, BLINK }
enum Result { SUCCESS, FAILED, NO_METHOD, NO_MANA, INTERRUPTED, STARTED, NO_TARGET }

@export_flags("口部", "手部") var conditions := 0
@export var require_both := false
@export_range(0, 100) var mana_cost := 10
@export_range(0, 10) var slot_cost := 0
@export var effect := Effect.PERCEPTION
@export_range(0.0, 240.0, 0.1) var cooldown := 0.0
const CHANT_MOVE_FACTOR := 0.6

func required_parts_text() -> String:
	if require_both: return "口部和手部"
	return ["不限", "口部", "手部", "口部或手部"][conditions]

func part_chance(method: Method, body: Node) -> float:
	if conditions == 0 and not require_both:
		return 1.0 if method == Method.FREE else 0.0
	if method not in [Method.MOUTH, Method.HANDS] or (conditions & method) == 0:
		return 0.0
	if method == Method.HANDS and body.palm_finger_count != 0 and not body.can_cast_with_toes:
		return 0.0
	var gag = body.effective_gag()
	return gag.gag_cast_chance(method == Method.HANDS) if gag else 1.0

static func pleasure_penalty(pleasure_fraction: float) -> float:
	return 2.0 * maxf(0.0, pleasure_fraction - 0.5)

func success_chance(method: Method, body: Node, pleasure_fraction := 0.0) -> float:
	var base: float
	if require_both:
		if method != Method.BOTH: return 0.0
		# One roll for both parts, including any shared equipment penalty.
		base = minf(part_chance(Method.HANDS, body), part_chance(Method.MOUTH, body))
	else:
		base = part_chance(method, body)
	return maxf(0.0, base - pleasure_penalty(pleasure_fraction))

func best_method(body: Node) -> Method:
	if require_both:
		return Method.BOTH if success_chance(Method.BOTH, body) > 0.0 else Method.NONE
	if conditions == 0: return Method.FREE
	var hands := part_chance(Method.HANDS, body)
	var mouth := part_chance(Method.MOUTH, body)
	if hands > 0.0 and hands >= mouth:
		return Method.HANDS
	return Method.MOUTH if mouth > 0.0 else Method.NONE
