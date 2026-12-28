extends RefCounted

# Picks one candidate by weight. The entries stay separate on purpose: they spend their random calls differently,
# and 0.04 saves without a scene seed replay their draws, so merging them would change the restored items.
# A null rng means the shared stream.

# Equal weights take the plain pick: pick_random() on the shared stream, randi_range() on a given one.
static func one(candidates: Array, weights: Array, rng: RandomNumberGenerator = null) -> Variant:
	if _uneven(weights): return proportional(candidates, weights, rng)
	if rng: return candidates[rng.randi_range(0, candidates.size() - 1)]
	return candidates.pick_random()

# One roll over the summed integer weights, even when they are all equal.
static func proportional(candidates: Array, weights: Array, rng: RandomNumberGenerator = null) -> Variant:
	var total := _total(weights)
	return _at(candidates, weights, rng.randi_range(0, total - 1) if rng else randi_range(0, total - 1))

# Picks with a number the caller already rolled, so it spends no random call. Equal weights count candidates,
# not summed weights: that is the plain remainder 0.04 took.
static func rolled(candidates: Array, weights: Array, number: int) -> Variant:
	if _uneven(weights): return _at(candidates, weights, number % _total(weights))
	return candidates[number % candidates.size()]

# Whether any weight differs from the first; equal ones take the caller's own plain pick.
static func _uneven(weights: Array) -> bool:
	return weights.any(func(weight): return weight != weights[0])

static func _total(weights: Array) -> int:
	var total := 0
	for weight: int in weights: total += weight
	return total

# The candidate covering this point of the summed weights.
static func _at(candidates: Array, weights: Array, point: int) -> Variant:
	for i in candidates.size():
		point -= weights[i]
		if point < 0: return candidates[i]
	return candidates.back()

# One float roll per candidate, the latest winner stays.
static func running(candidates: Array, weights: Array, rng: RandomNumberGenerator) -> Variant:
	var chosen: Variant = null
	var total := 0.0
	for i in candidates.size():
		total += weights[i]
		if rng.randf() * total < weights[i]: chosen = candidates[i]
	return chosen
