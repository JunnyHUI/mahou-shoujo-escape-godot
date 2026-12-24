extends SceneTree

const Terms := preload("res://factory/terms.gd")
const Loot := preload("res://factory_loot.gd")
var failures:=0

func check(ok:bool, why:String)->void:
	if not ok:
		push_error(why)
		failures+=1

const Alert := preload("res://factory/alert_rules.gd")

func check_opening() -> void:
	var rules:=Alert.new()
	var body:=Alert.Body.new()
	var order:={"sleeve":1,"repeat":1,"suit":1,"padlocks":3}
	rules.opening(body,order,12)
	check(body.binding_at(&"suit").suit_locks==3,"lock both zippers as one garment")
	body.binding_at(&"suit").set_locked_at(&"suit",false)
	rules.order=order
	var roll:=RandomNumberGenerator.new()
	roll.seed=122
	rules.finish_order(body,roll)
	check(body.binding_at(&"suit").suit_locks==3,"restore only missing zipper lock")
	rules.value=90
	rules.finish_order(body,roll)
	var sleeve:=body.binding_at(&"armbinder")
	check(sleeve.kind==Alert.Binding.Kind.REINFORCED_ARMBINDER and sleeve.has_lock,"recapture upgrades sleeve")
	body._remove_binding(&"armbinder_upper_band")
	rules.finish_order(body,roll)
	check(body.is_worn(&"armbinder_upper_band") and body.is_worn(&"suit"),"reissue missing band under suit")
	body.free()
	for step in range(0,101,10):
		rules.value=step
		var choice:={"mask":1,"finger":1,"harness":1,"heels":1,"sleeve":2,"extra":3,"suit":2,"shackles":1}
		rules.prune(choice)
		check(not choice.has("shackles") and choice.has("mask")== (step<70) and choice.has("harness")== (step<40) and choice.has("sleeve")== (step<90) and choice.get("suit")==2,"equipment pool gate")
		check(rules.unavailable("suit",1,choice).is_empty()==(step<100),"type I is redundant only at full alert")
		for run_seed in 12:
			body=Alert.Body.new()
			body.primary_family=Alert.Binding.Family.ROPE if run_seed&1 else Alert.Binding.Family.LEATHER
			rules.opening(body,choice,run_seed)
			check(body.sealed_suit,"explicit type II at every alert")
			for pair in [["mask",&"eyes"],["finger",&"fingers"],["sleeve",&"armbinder"],["heels",&"footwear"],["harness",&"mouth"],["suit",&"suit"]]:
				check(not choice.has(pair[0]) or body.is_worn(pair[1]),"issue "+pair[0])
			body.free()

func _initialize()->void:
	check_opening()
	var choice_mark:={"mark":2,"permanent_mark":1}
	Alert.new().prune(choice_mark)
	check(choice_mark=={"permanent_mark":1},"permanent mark replaces trap extension")
	Terms.install(choice_mark)
	var pleasure:=preload("res://player/pleasure.gd").new()
	check(pleasure.marked and Terms.danger==5,"permanent mark at start")
	pleasure.apply_mark(900.0)
	pleasure.gain(10.0)
	check(pleasure.value==15.0 and pleasure.mark_left==0.0,"permanent mark does not stack")
	pleasure.advance(3600.0)
	Terms.install(choice_mark.duplicate())
	pleasure.gain(10.0)
	check(pleasure.marked and pleasure.value==15.0,"permanent mark after elapsed time and terms restore")
	Terms.install()
	check(not pleasure.marked,"permanent mark cleared next run")
	pleasure.apply_mark()
	pleasure.advance(600.0)
	check(not pleasure.marked,"normal mark still expires")
	var selected:={}
	for key in Terms.RULES:
		var rule:Array=Terms.RULES[key]
		for i in rule[3].size():
			var choice:={}
			choice[key]=i+1
			Terms.install(choice)
			check(Terms.valid(choice) and Terms.danger==int(rule[3][i][1]),"points "+key)
			check(not Terms.description(key,i+1).contains("%s"),"copy "+key)
			if rule[3][i][0].ends_with("%"):
				check(is_equal_approx(Terms.factor(key),float(rule[3][i][0].trim_suffix("%"))*.01),"factor "+key)
		selected[key]=rule[3].size()
	check(Terms.valid(selected),"all clause levels structurally valid")
	check(not Terms.valid({"rest":6}) and not Terms.valid({"unknown":1}),"invalid terms")
	Terms.install(selected)
	check(Terms.danger==Terms.points(selected) and Terms.danger>20,"all danger counts")
	check(Terms.danger==190 and Terms.factor("search")==30,"maximum clauses")
	for pair in [[0,0],[4,0],[5,150],[19,450],[20,600],[25,800],[40,1400],[60,2400],[80,3600],[100,5000],[120,6600]]:
		check(Terms.bonus(pair[0])==Vector2i(floori(pair[0]/5.0)*300,pair[1]),"danger steps")
	check(Loot.rates(1,false,0,true,3)==Vector2i(3300,250),"double before rounding")
	check(Loot.rates(3,false,0,false,20)==Vector2i(6400,1600),"common floor")
	for tier in range(1,4):
		for d in [0,4,5,20,40,60,80,100,Terms.danger]:
			for hard in [false,true]:
				var counts:=[0,0,0]
				for i in 10000: counts[Loot.roll_rarity(tier,i/100.0,true,100,hard,d)-1]+=1
				var extra:=Terms.bonus(d*2 if hard else d)
				var r:=mini(5000,(Loot.ODDS[tier-1][2]+7)*100+extra.y)
				var u:=mini(8000-r,(Loot.ODDS[tier-1][1]+4)*100+extra.x)
				check(counts==[10000-r-u,u,r] and counts[0]>=2000 and counts[1]>=3000,"rates")
	Terms.install({"buildup":1})
	for i in 5: Terms.use("buildup")
	check(Terms.count("buildup")==3 and not Terms.use("alarm"),"limits")
	Terms.install()
	check(Terms.danger==0 and Terms.count("buildup")==0 and Terms.factor("rest")==0,"reset")
	print("TERMS failures ",failures)
	quit(int(failures>0))
