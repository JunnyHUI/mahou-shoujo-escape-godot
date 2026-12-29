extends RefCounted

signal added_changed(amount: float)
signal threshold_reached

const WINDOW := 3.5
const REST_DELAY := 5.0
const BASE_GAIN := 7.2
const LEG_GAIN_FACTORS := [1.0, 0.9, 0.9, 1.0]
const ARM_FACTORS := [0.8, 1.15, 1.45, 1.8]
const LOAD_KNEE := 2.1
const LOAD_HEADROOM := 1.2
const MIN_KEYS := 2
const KEYS := [KEY_W, KEY_A, KEY_S, KEY_D]
enum Result { PENDING, SAVED, FALLEN }

var added := 0.0:
	set(next):
		var difference := next - added
		added = next
		if difference != 0.0:
			added_changed.emit(difference)
var idle := 0.0
var extra_letters := 0
var sequence := PackedInt32Array()
var cursor := 0
var remaining := 0.0
var rng := RandomNumberGenerator.new()

func checking() -> bool:
	return not sequence.is_empty()

static func limit(pleasure_limit: float, dex: int, independent := false) -> float:
	if independent:
		return 200.0
	return pleasure_limit * 2.0 * (1.0 + 0.10 * (dex - 5))

static func raw_load(arm: int, leg: int, sources: int, forefoot: int, blindfold: float) -> float:
	return ARM_FACTORS[arm] * (1.0 + 0.16 * leg + 0.12 * sources) * (1.0 + 0.35 * forefoot) * blindfold

static func multiplier(load_factor: float, dex: int) -> float:
	# Keep the starting load intact. Only stacked equipment has diminishing returns.
	var excess := load_factor - LOAD_KNEE
	if excess > 0.0:
		load_factor = LOAD_KNEE + excess / (1.0 + excess / LOAD_HEADROOM)
	return load_factor * pow(0.87, dex - 5)

func accumulate(pleasure: float, maximum: float, raw: float, base_gain: float, leg := 0, dex := 5) -> bool:
	idle = 0.0
	# Apply the leg adjustment before saturation so adding a restraint never reduces the gain.
	added += base_gain * multiplier(raw * LEG_GAIN_FACTORS[leg], dex)
	# A second impact still adds load, but cannot replace an active input sequence.
	if checking() or pleasure + added < maximum:
		return false
	cursor = 0
	# The balance sequence still uses the unadjusted load.
	var base_keys := maxi(MIN_KEYS, ceili(1.7 * multiplier(raw, dex)))
	sequence.resize(base_keys + extra_letters)
	for i in sequence.size():
		sequence[i] = KEYS[rng.randi_range(0, KEYS.size() - 1)]
	remaining = 0.0
	threshold_reached.emit()
	return true

func start_input_window() -> void:
	remaining = WINDOW

func rest(delta: float, continuous: bool, maximum: float) -> void:
	if continuous:
		idle = 0.0
	elif added > 0.0:
		var decay_time := clampf(idle + delta - REST_DELAY, 0.0, delta)
		idle = minf(REST_DELAY, idle + delta)
		added = maxf(0.0, added - maximum * 0.5 * decay_time)

func clear_accumulation() -> void:
	added = 0.0
	idle = 0.0

func clear() -> void:
	clear_accumulation()
	extra_letters = 0
	sequence.clear()
	cursor = 0
	remaining = 0.0

func press(key: int) -> Result:
	if remaining <= 0.0 or key not in KEYS:
		return Result.PENDING
	if key != sequence[cursor]:
		return Result.FALLEN
	cursor += 1
	if cursor < sequence.size():
		return Result.PENDING
	var bonus := extra_letters + 1
	clear()
	extra_letters = bonus
	return Result.SAVED
