extends SceneTree

const Body := preload("res://player/body_parts.gd")
const Binding := Body.Binding
const State := preload("res://factory/run_state.gd")
const Slots := State.Slots
const SLIP := Binding.Method.SLIP
var failures := 0
var changes := 0

func check(value: bool, label: String) -> void:
	if value: return
	failures += 1
	push_error("Wet rope: " + label)

func _initialize() -> void:
	var body := Body.new()
	body.primary_family = Binding.Family.ROPE
	body.equip_binding(&"wrist")
	body.equip_binding(&"ankle")
	body.equip_binding(&"toes")
	body.equip_binding(&"vagina_outer")
	var ankle := body.binding_at(&"ankle")
	var wrist := body.binding_at(&"wrist")
	var toes := body.binding_at(&"toes")
	var shared := body.binding_at(&"anus")
	var all := func(_site): return true
	var low := func(site): return site == &"ankle"
	ankle.set_fit(0.60)
	ankle.slip_durability *= 0.95
	var wear := [ankle.durability,ankle.slip_durability]
	check(ankle.allows(SLIP,3) and ankle.untie_time_factor() == 1.0, "dry starting point")
	body.durability_changed.connect(func(): changes += 1)
	body.update_wet_ropes(1.0,low)
	check(ankle.wet_left == 60.0 and toes.wet_left == 0.0 and wrist.wet_left == 0.0, "only contacted rope")
	check(not ankle.allows(SLIP,3) and ankle.allows(SLIP,5), "penalty and dexterity compensation")
	check(ankle.untie_time_factor() == 1.25, "manual untie time")
	body.update_wet_ropes(12.5,Callable())
	check(ankle.wet_left == 47.5, "away from water")
	var row := State._binding_state(ankle,{})
	check(Slots._valid_bindings({},{&"ankle":row}), "valid timer")
	var loaded := State._binding(row)
	check(loaded.wet_left == 47.5 and not loaded.allows(SLIP,3), "timer survives save")
	for bad in [NAN,-0.1,60.1,"60",0]:
		row.wet_left = bad
		check(not Slots._valid_bindings({},{&"ankle":row}), "reject invalid timer %s" % bad)
	row.wet_left = 30.0
	row.kind = Binding.Kind.BELT
	check(not Slots._valid_bindings({},{&"ankle":row}), "reject wet leather")
	row.kind = Binding.Kind.ROPE
	row.erase("wet_left")
	check(State._binding(row).wet_left == 0.0, "legacy save")
	body.update_wet_ropes(1.0,low)
	check(ankle.wet_left == 60.0 and changes == 1, "refresh without stacking")
	for tick in 3600:
		body.update_wet_ropes(1.0/60.0,Callable())
	check(ankle.wet_left == 0.0 and ankle.allows(SLIP,3) and changes == 2, "dry at sixty seconds")
	check(wear == [ankle.durability,ankle.slip_durability], "wear is unchanged")
	body.equip_binding(&"armbinder",Binding.Kind.ARMBINDER)
	check(body.covered_for_tools(&"wrist"), "sleeve covers wrist")
	body.update_wet_ropes(1.0,all)
	check(wrist.wet_left == 0.0 and toes.wet_left == 60.0, "covered wrist and exposed fine rope")
	check(body.binding_at(&"armbinder").wet_left == 0.0, "non-rope material")
	body.update_wet_ropes(2.0,Callable())
	check(shared.wet_left == 58.0, "shared piece ticks once")
	ankle.set_fit(0.54)
	check(ankle.allows(SLIP,3), "inclusive threshold")
	ankle.set_fit(0.541)
	check(not ankle.allows(SLIP,3), "just over threshold")
	body.take_off(&"ankle")
	body.equip_binding(&"ankle")
	check(body.binding_at(&"ankle").wet_left == 0.0, "replacement starts dry")
	body.free()
	print("Wet rope failures: ",failures)
	quit(int(failures > 0))
