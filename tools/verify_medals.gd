extends "res://tools/touch_input.gd"

const Progress := preload("res://player/escape_progress.gd")
const Terms := Progress.Terms
const Report := preload("res://factory/escape_report.gd")
var failures := 0
var checks := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error("Medals: "+message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Progress.storage_path = "user://medal_test_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	for i in Progress.MEDALS.size():
		var tier: int = Progress.MEDALS[i]
		check(Progress.medal_tier(tier-1)==(0 if i==0 else tier-10),"below tier %d"%tier)
		check(Progress.medal_tier(tier)==tier,"unlock tier %d"%tier)
	check(Progress.medal_tier(374)==100,"last plate reused")
	var cfg := ConfigFile.new()
	cfg.set_value("escape","credit",0)
	cfg.set_value("escape","awards",{"old":0,"missing":0})
	cfg.set_value("escape","settlements",{"old":{"terms":{"weak":2},"alert_danger":17,"hard":false},"missing":{},"unpaid":{"danger":300}})
	cfg.save(Progress.storage_path)
	var profile := Progress.new()
	check(profile.best_danger()==19 and not profile.wear_medal(20),"old near miss, missing fields and unbanked score")
	var rows: Dictionary = cfg.get_value("escape","settlements")
	rows.old.terms.weak = 3
	cfg.set_value("escape","settlements",rows)
	cfg.save(Progress.storage_path)
	profile = Progress.new()
	check(profile.best_danger()==20 and profile.worn_medal()==0,"legacy award")
	check(profile.wear_medal(20) and not profile.wear_medal(21),"valid badge only")
	var report := Report.new()
	root.add_child(report)
	var cargo := Progress.Cargo.new(Progress.Inventory.new(),&"exit")
	profile.run_id = "preview"
	report.present(profile,cargo,100,0,true,0,100,true)
	check(not report.saved and report.new_medal==0 and profile.best_danger()==20,"debug preview excluded")
	var stale := Progress.new()
	profile.run_id = "ordinary"
	Terms.install({"weak":3})
	report.present(profile,cargo,100,0,false,0,40,false)
	check(report.saved and report.new_medal==30 and profile.best_danger()==30,"opening alert plus selected clauses")
	check(profile.settlement("ordinary").danger==30,"snapshot danger")
	check(profile.worn_medal()==20 and not profile.wear_medal(40),"manual choice retained")
	check(not stale.wear_medal(0) and stale.worn_medal()==20,"stale profile cannot overwrite")
	stale.run_id = "failed"
	report.present(stale,cargo,100,0,false,0,100,true)
	check(not report.saved and report.new_medal==0 and stale.best_danger()==20,"failed bank grants nothing")
	change_scene_to_file("res://factory/title_screen.tscn")
	await scene_changed
	await process_frame
	var entry := current_scene.get_node("Menu/Medal") as Button
	tap(entry)
	await process_frame
	var menu = current_scene.get_node("MedalMenu")
	tap(menu.tiles[8])
	check(menu.equip.disabled and menu.selected==100,"locked preview")
	tap(menu.equip)
	check(Progress.new().worn_medal()==20,"locked tap")
	tap(menu.tiles[1])
	tap(menu.equip)
	tap(menu.back)
	await process_frame
	check(current_scene.medal_score==30 and Progress.new().worn_medal()==30,"title refresh and reload")
	check(Progress.new(true).best_danger()==0 and Progress.new(true).worn_medal()==0,"preset isolation")
	unload_current_scene()
	await process_frame
	profile = Progress.new()
	profile.run_id = "hard"
	report.present(profile,cargo,70,0,false,0,70,true)
	check(report.new_medal==118 and profile.worn_medal()==30,"hard mode skips tiers without replacing choice")
	for tier in Progress.MEDALS:
		check(profile.wear_medal(tier),"skipped tier %d available"%tier)
	report.present(profile,cargo,100,0,false,0,100,true)
	check(report.new_medal==0 and profile.best_danger()==118,"replay cannot raise record")
	profile.run_id = "record"
	Terms.install({"weak":1})
	report.present(profile,cargo,70,0,false,0,70,true)
	check(report.new_medal==120 and profile.medal_number(profile.worn_medal())==120,"top plate updates")
	profile.run_id = "lower"
	Terms.install()
	report.present(profile,cargo,100,0,false,0,0,false)
	var copy := Progress.new()
	check(report.new_medal==0 and copy.medal_number(copy.worn_medal())==120,"high score survives easier run")
	check(copy.wear_medal(0) and Progress.new().worn_medal()==0,"remove")
	report.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.storage_path))
	await process_frame
	print("MEDALS ",checks," checks ",failures," failures")
	quit(int(failures>0))
