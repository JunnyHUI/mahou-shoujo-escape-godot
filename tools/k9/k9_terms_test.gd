extends "res://tools/k9/k9_suite.gd"
const Terms = preload("res://factory/terms.gd")
const Alert = preload("res://factory/alert_rules.gd")
const K9 = preload("res://mods/k9/k9_terms.gd")

func _init():
	var rules := Alert.new()
	var combinations := 0
	for alert in [0, 40, 50, 70, 90, 100]:
		rules.value = alert
		for level in [1, 2, 3]:
			var chosen := {K9.KEY: level, "weak": 1}
			assert(Terms.valid(chosen))
			assert(Terms.points(chosen) == Terms.points({"weak": 1}))
			assert(rules.unavailable(K9.KEY, level, chosen).is_empty())
			for key in K9.CONFLICTS:
				for rank in [1, 2]:
					var other := {key: rank}
					assert(not rules.unavailable(K9.KEY, level, other).is_empty())
					assert(not rules.unavailable(key, rank, chosen).is_empty())
					var mixed := chosen.duplicate()
					mixed[key] = rank
					assert(not Terms.valid(mixed))
					assert(Terms.valid(other))
					assert(K9.reason(key, {}).is_empty())
					assert(K9.reason(K9.KEY, {}).is_empty())
					combinations += 1
			rules.prune(chosen)
			assert(chosen.get(K9.KEY) == level)
			assert(chosen.has("weak"))
			Terms.install(chosen)
			assert(Terms.rank(K9.KEY) == level)
	Terms.install({})
	assert(Terms.rank(K9.KEY) == 0)
	assert(not Terms.valid({K9.KEY: 4}))
	assert(not Terms.valid({K9.KEY: 0}))
	assert(Terms.valid({"sleeve": 1, "suit": 1}))
	print("K9 TERMS PASS ", combinations)
	run_menu.call_deferred()

func run_menu():
	preload("res://factory/display_options.gd").k9_enabled = true
	var menu = preload("res://factory/terms_menu.gd").new()
	menu.build = preload("res://player/talent_build.gd").new()
	menu.presets = preload("res://factory/terms_presets.gd").new()
	root.add_child(menu)
	menu.page(7)
	await process_frame
	for key in K9.CONFLICTS:
		var other = menu.options[key]
		var mode = menu.options[K9.KEY]
		assert(not mode.more.disabled and not other.more.disabled)
		other.more.pressed.emit()
		assert(mode.more.disabled and mode.why.text.contains(K9.CONFLICTS[key]))
		menu.toggle(K9.KEY, 3)
		assert(not menu.selected.has(K9.KEY))
		other.less.pressed.emit()
		assert(not mode.more.disabled)
		for rank in [1, 2, 3]:
			mode.more.pressed.emit()
			assert(menu.selected[K9.KEY] == rank)
			assert(other.more.disabled and other.why.text.contains("K9"))
			menu.toggle(key, 1)
			assert(not menu.selected.has(key))
		for i in 3: mode.less.pressed.emit()
		assert(not other.more.disabled and menu.selected.is_empty())
	menu.queue_free()
	await process_frame
	print("K9 MENU PASS")
	await finish_suite()
