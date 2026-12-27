extends RefCounted

# Picks one candidate by weight. The three entries stay separate on purpose: each spends a different number of
# random calls, and 0.04 saves without a scene seed replay their draws, so merging them would change the restored items.
# A null rng means the shared stream.

# Equal weights take the plain pick: pick_random() on the shared stream, randi_range() on a given one.
static func one(candidates: Array, weights: Array, rng: RandomNumberGenerator = null) -> Variant:
	if weights.any(func(weight): return weight != weights[0]):
		return proportional(candidates, weights, rng)
	if rng: return candidates[rng.randi_range(0, candidates.size() - 1)]
	return candidates.pick_random()

# One roll over the summed integer weights, even when they are all equal.
static func proportional(candidates: Array, weights: Array, rng: RandomNumberGenerator = null) -> Variant:
	var total := 0
	for weight: int in weights: total += weight
	var roll := rng.randi_range(0, total - 1) if rng else randi_range(0, total - 1)
	for i in candidates.size():
		roll -= weights[i]
		if roll < 0: return candidates[i]
	return candidates.back()

# One float roll per candidate, the latest winner stays.
static func running(candidates: Array, weights: Array, rng: RandomNumberGenerator) -> Variant:
	var chosen: Variant = null
	var total := 0.0
	for i in candidates.size():
		total += weights[i]
		if rng.randf() * total < weights[i]: chosen = candidates[i]
	return chosen
