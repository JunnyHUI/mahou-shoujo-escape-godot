extends RefCounted

const Terms := preload("res://factory/terms.gd")

signal changed
signal value_changed(amount: float)
signal climax(scale: float)
enum ExpressionStage { COOL, COMPOSED, SOFT, BREATHLESS, CLIMAX }
const MAXIMUM := 100.0
const DECAY_DELAY := 5.0
const BASE_DECAY_PER_SECOND := 2.0
const SLOWDOWN_PER_RESTRAINT := 0.20
var decay_paused := false
var _decay_wait := 0.0
var maximum := MAXIMUM
var value := 0.0:
	set(next):
		var difference := next - value
		value = next
		if difference > 0.0:
			_decay_wait = DECAY_DELAY
		if difference != 0.0:
			value_changed.emit(difference)
const MARK_SECONDS := 600.0
const MARK_MULTIPLIER := 1.5
const AFTERGLOW_GAIN := 0.5
var mark_left := 0.0
var permanent_mark: bool:
	get: return Terms.rank("permanent_mark") > 0
var marked: bool:
	get: return mark_left > 0.0 or permanent_mark
var gain_factor := 1.0
var lock_left := 0.0
var lock_duration := 0.0
var after_left := 0.0
var _next_after := 0.0
var rng := RandomNumberGenerator.new()

func expression_stage() -> ExpressionStage:
	if lock_left > 0.0: return ExpressionStage.CLIMAX
	if value >= 90.0: return ExpressionStage.BREATHLESS
	if value >= 70.0: return ExpressionStage.SOFT
	if value >= 40.0: return ExpressionStage.COMPOSED
	return ExpressionStage.COOL

func voice_tier() -> int:
	return mini(expression_stage(), ExpressionStage.BREATHLESS)

func penalty() -> int:
	var fraction := value / maximum
	return 1 + floori((fraction - 0.5) * 10.0 + 0.0000001) if fraction > 0.5 else 0

func qte_interrupt_cooldown() -> float:
	return lerpf(3.0, 1.0, clampf(2.0 * value / maximum - 1.0, 0.0, 1.0))

func release_chance(spent: float) -> float:
	var exposure := maxf(0.0, 2.0 * value / maximum - 1.0)
	return 1.0 - exp(-0.35 * exposure * spent)

const CALM_SECONDS := 10.0
var calm_left := 0.0
var calm_rate := 0.0

func calm() -> void:
	calm_left = CALM_SECONDS
	calm_rate = value * 0.8 / calm_left

func apply_mark(seconds := MARK_SECONDS) -> void:
	if permanent_mark: return
	mark_left = maxf(mark_left, seconds)
	changed.emit()

func gain(amount: float) -> void:
	# Several pieces can pulse on one payment. A reset ends that accumulation.
	if lock_left > 0.0 or calm_left > 0.0 or amount <= 0.0:
		return
	var multiplier := gain_factor * (MARK_MULTIPLIER if marked else 1.0)
	value += amount * (1.0+0.05*Terms.count("buildup")) * multiplier * (AFTERGLOW_GAIN if after_left > 0.0 else 1.0)
	if value >= maximum:
		var scale := value / maximum
		value = maximum*Terms.factor("retain")
		Terms.use("buildup")
		lock_duration = 5.0 * scale
		lock_left = lock_duration
		_next_after = 30.0 * scale
		climax.emit(scale)
	changed.emit()

func advance(delta: float, restraint_count := 0, decay_factor := 1.0) -> void:
	var was_marked := mark_left > 0.0
	mark_left = maxf(0.0,mark_left-delta)
	var before := value
	var calming := minf(calm_left, delta)
	calm_left -= calming
	value = maxf(0.0, value - calming * calm_rate)
	var decay_time := delta - calming
	if not decay_paused:
		var waiting := minf(_decay_wait, decay_time)
		_decay_wait -= waiting
		if value > 0.0 and decay_time > waiting:
			var rate := BASE_DECAY_PER_SECOND / (1.0 + SLOWDOWN_PER_RESTRAINT * restraint_count)
			value = maxf(0.0, value - rate * decay_factor * (decay_time - waiting))
	var was_locked := lock_left > 0.0
	var was_after := after_left > 0.0
	var locked_time := minf(delta, lock_left)
	lock_left = maxf(0.0, lock_left - locked_time)
	if was_locked and lock_left < 0.000001:
		lock_left = 0.0
		after_left = _next_after
	after_left = maxf(0.0, after_left - (delta - locked_time))
	if after_left < 0.000001:
		after_left = 0.0
	if value != before or was_locked or was_after != (after_left > 0.0) or (was_marked and mark_left == 0.0):
		changed.emit()
