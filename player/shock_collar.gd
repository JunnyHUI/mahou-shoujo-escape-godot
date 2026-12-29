extends RefCounted

# The collar shares the toys' starting settings, but has no vibration motor or output channel.
const Motor := preload("res://player/vibration/motor.gd")
const Mode := Motor.Mode
const PERIOD := Motor.PERIOD / 1000.0
const MIN_DELAY := 12.0
const MAX_DELAY := 20.0
const ACTION_PERIOD := 3.0
const CAPACITY_PER_LEVEL := 2.0 * Motor.CAPACITY_PER_LEVEL
const COST := 15.0
const STAMINA := 5.0
const FALL_RATIO := 0.1
const FLASH_TIME := 0.35
const SAVED := [&"mode", &"tier", &"elapsed", &"remaining", &"activity", &"charge", &"switched_off"]

var rng := RandomNumberGenerator.new()
var mode := Mode.LOW
var tier := 0
var strength: int:
	get: return tier + 1
var elapsed := 0.0
var remaining := 0.0
var activity := 0.0
var capacity := 0.0
var charge := 0.0
var switched_off := false
var flash := 0.0
var ready: bool:
	get: return not switched_off and charge >= COST * strength

func _init(level: int) -> void:
	set_level(level)
	remaining = rng.randf_range(MIN_DELAY, MAX_DELAY)

func set_level(level: int) -> void:
	if capacity == CAPACITY_PER_LEVEL * level: return
	var fraction := charge / capacity if capacity > 0.0 else 1.0
	capacity = CAPACITY_PER_LEVEL * level
	charge = capacity * fraction

func configure(alert: int) -> void:
	switch_mode(Motor.starting_mode(alert, rng))

func switch_mode(next: int) -> void:
	if switched_off or next < Mode.LOW or next > Mode.RANDOM: return
	mode = next as Motor.Mode
	tier = rng.randi_range(Mode.LOW, Mode.HIGH) if mode == Mode.RANDOM else mode
	elapsed = 0.0

func respond_to_remote(shutdown: bool) -> void:
	if charge <= 0.0: return
	if switched_off or shutdown:
		switched_off = shutdown
		return
	switch_mode(mini(Mode.HIGH, tier + 1))

func _discharge(hit: Callable) -> void:
	if not ready: return
	charge -= COST * strength
	flash = FLASH_TIME
	hit.call(strength)

# Random phases and discharges have separate clocks. A missed hit is never queued.
func advance(seconds: float, hit: Callable) -> void:
	flash = maxf(0.0, flash - seconds)
	while seconds > 0.0 and not switched_off and charge > 0.0:
		var step := minf(seconds, remaining)
		if mode == Mode.RANDOM:
			step = minf(step, PERIOD - elapsed)
			elapsed += step
			if elapsed >= PERIOD - 0.000001:
				elapsed = 0.0
				tier = rng.randi_range(Mode.LOW, Mode.HIGH)
		seconds -= step
		remaining -= step
		if remaining <= 0.000001:
			remaining = rng.randf_range(MIN_DELAY, MAX_DELAY)
			_discharge(hit)

func add_activity(seconds: float, hit: Callable) -> void:
	if seconds <= 0.0 or switched_off or charge <= 0.0: return
	activity += seconds
	while activity >= ACTION_PERIOD - 0.000001:
		activity = maxf(0.0, activity - ACTION_PERIOD)
		_discharge(hit)
		if charge <= 0.0:
			activity = 0.0
			break

func snapshot() -> Dictionary:
	var row := {"rng":rng.state}
	for key in SAVED: row[key] = get(key)
	return row

func restore(row: Dictionary) -> void:
	for key in SAVED: set(key,row[key])
	rng.state = row.rng
	flash = 0.0

static func valid(row: Variant, level: int) -> bool:
	if not row is Dictionary or not row.get("rng") is int or not row.get("switched_off") is bool: return false
	if not row.get("mode") is int or row.mode < Mode.LOW or row.mode > Mode.RANDOM: return false
	if not row.get("tier") is int or row.tier < Mode.LOW or row.tier > Mode.HIGH: return false
	for key in [&"elapsed", &"remaining", &"activity", &"charge"]:
		if not row.get(key) is float or not is_finite(row[key]): return false
	if row.mode != Mode.RANDOM and (row.tier != row.mode or row.elapsed != 0.0): return false
	return row.charge >= 0.0 and row.charge <= level * CAPACITY_PER_LEVEL \
		and row.elapsed >= 0.0 and row.elapsed < PERIOD and row.remaining > 0.0 and row.remaining <= MAX_DELAY \
		and row.activity >= 0.0 and row.activity < ACTION_PERIOD
