extends SceneTree

const Progress := preload("res://player/escape_progress.gd")
const Bonus := Progress.Bonus
const Kind := Bonus.Binding.Kind
var errors := 0

func _initialize():
	run.call_deferred()

func check(ok:bool,label:String):
	if not ok:
		errors += 1
		push_error(label)

func shot(label:String):
	await process_frame
	await process_frame
	if OS.get_cmdline_user_args().is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(label+".png"))

func run():
	Progress.storage_path="user://bonus_test_%d.cfg" % OS.get_process_id()
	for pair in [[0,0],[9.99,9],[10,10],[12,11],[30,20],[42,23],[90,35]]:
		check(Bonus.payout(pair[0])==pair[1],"payout "+str(pair))
	for pair in [[19,1],[20,1.15],[40,1.3],[70,1.5],[90,1.75],[100,2]]:
		check(Bonus.factor(pair[0])==pair[1],"alert "+str(pair))
	var stage = load("res://pixel_top/factory_top.tscn").instantiate()
	root.add_child(stage)
	current_scene=stage
	await physics_frame
	var p=stage.player
	var body=p.body
	body.primary_family=Bonus.Binding.Family.LEATHER
	for slot in body._worn.keys(): body._remove_binding(slot)
	check(Bonus.new(p,100,true).coins==0,"unbound")
	body.equip_binding(&"mid_thigh",Kind.BELT)
	var item=body.binding_at(&"mid_thigh")
	check(p.escape.can_untie(&"mid_thigh") and Bonus.new(p,100,true).rows.is_empty(),"direct removal")
	item.has_lock=true
	check(Bonus.new(p,0,false).subtotal==1.875,"locked tight belt")
	item.slip_durability=item.slip_max_durability*0.2
	check(Bonus.new(p,0,false).subtotal==0.3125,"weaker track")
	item.set_fit(1)
	body.equip_binding(&"armbinder",Kind.REINFORCED_ARMBINDER,false,true)
	p.inventory.pockets[0]=stage.report.Loot.stocked("knife/4")
	check(Bonus.new(p,0,false).rows.size()==4,"sleeve, two bands and thigh")
	for site in [&"mid_calf",&"above_knee",&"below_knee",&"ankle"]:
		body.equip_binding(site,Kind.BELT,false,true,true)
	stage.hardcore=true
	stage.get_node("PatrolEncounter").alert.value=90
	var reward=Bonus.new(p,90,true)
	check(reward.gross==reward.subtotal*1.75*1.5,"hardcore before diminishing returns")
	var menu=stage.get_node("Overlay/Location/PauseMenu")
	menu.open_menu()
	check(menu.estimate.text.contains("+%d " % reward.coins),"estimate")
	await shot("pause")
	menu._resume()
	stage._finish_escape()
	var report=stage.report
	report._finish_gain()
	check(report.paid_bonus==reward.coins and report.saved,"same reward")
	check(Progress.new().archive.coins==reward.coins+9,"exact payment")
	var history := Progress.new().settlement(p.build.progress.run_id)
	check(history.get("hard")==true and history.get("alert")==90 and history.get("bound")==reward.coins and history.get("bonus",[]).size()==reward.rows.size()+2,"escape history bonus breakdown")
	await shot("report")
	report.bound_button.pressed.emit()
	check(report.expanded and report.showing_bonus,"open breakdown")
	await shot("details")
	check(report._limit()>0 and not report.following.disabled,"next page available")
	report.following.pressed.emit()
	await create_timer(0.5).timeout
	check(report.tape_scroll.scroll_vertical>0,"scroll reward list")
	report.detail.pressed.emit()
	check(not report.expanded and report.bound_button.visible,"close breakdown")
	report.detail.pressed.emit()
	await process_frame
	check(report.expanded and not report.showing_bonus and report.item_rows==1 and report.tapes.get_child(0).visible and not report.tapes.get_child(1).visible,"inventory separate")
	report.detail.pressed.emit()
	var profile=p.build.progress
	check(profile.coin_reward(report.cargo,90).total==0,"no repeat")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.storage_path))
	unload_current_scene()
	paused=false
	await create_timer(0.2).timeout
	print("BONUS ",errors," failures")
	quit(int(errors>0))
