extends ColorRect

const Keys := preload("res://factory/key_bindings.gd")

const Progress := preload("res://player/escape_progress.gd")
const Style := preload("res://factory/interface_finish.gd")
const Device := preload("res://factory/input_device.gd")
const Body := preload("res://factory/art/fonts/body.otf")
const Papers := preload("res://factory_loot.gd").Papers
const Alert := preload("res://factory/alert_rules.gd")
const Tones := preload("res://factory/shift_strip.gd").Tones
signal map_requested
var page := Control.new()
var restart := Button.new()
var home := Button.new()
var retry := Button.new()
var map := Button.new()
var cargo: Progress.Cargo
var alert := 0
var searched := 0
var preview := false
var progress: Progress
var exit_line := ""
var tape_scroll := ScrollContainer.new()
var tapes := HFlowContainer.new()
var spare := [0,0,0]
var coins := 0
var alert_bonus := 0
var before := 0
var target := 0
var shown_xp := 0
var saved := false
var error := ""
var pending_exit := -1

func present(profile: Progress, carried: Progress.Cargo, alert_value: int, boxes: int, debug: bool) -> void:
	progress = profile
	cargo = carried
	alert = alert_value
	searched = boxes
	preview = debug
	before = progress.credit
	target = mini(Progress.LIMIT, before + progress.unclaimed(cargo.earned(alert)))
	for entry in tapes.get_children(): entry.free()
	var reward := progress.coin_reward(cargo,alert)
	spare = reward.spare
	alert_bonus = reward.alert
	coins = reward.total
	for key in cargo.supplies:
		var item := preload("res://factory_loot.gd").stocked(key)
		var suffix := " ×%d" % cargo.supplies[key] if preview or progress.new_cargo() else " 已结算"
		tapes.add_child(Style.label(item.display_name + suffix,16,Style.Mint))
	tape_scroll.visible = not cargo.recordings.is_empty() or not cargo.supplies.is_empty()
	tape_scroll.scroll_vertical = 0
	var added := progress.gains(cargo.recordings)
	for id in cargo.recordings:
		var count: int = added.get(id,0)
		var rank := Progress.Skills.level(count+progress.tapes.get(id,0),id)
		var label: String = Progress.Skills.NAMES[id]
		if preview: label += " ×%d" % cargo.recordings[id]
		elif not count: label += " 已结算"
		elif rank>progress.skill_level(id): label += " 升至%d级" % rank if rank>1 else " 已学会"
		elif progress.skill_level(id)==3: label += "　"
		else: label += " +%d" % count
		if not preview and count > 0:
			var surplus := maxi(0,progress.tapes.get(id,0)+count-Progress.Skills.thresholds(id).back())
			if surplus: label += " %s映片 +%d" % [Progress.Inventory.Item.RARITY_NAMES[Progress.Skills.group(id)+1],surplus]
		tapes.add_child(Style.label(label.strip_edges(),16,Style.Gold))
	shown_xp = before
	_save()
	show()
	if target > before:
		var gain := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		gain.tween_interval(.15)
		gain.tween_method(_show_xp, before, target, .85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	(retry if retry.visible else home).grab_focus()
	Style.reveal(page)

func _show_xp(value: int) -> void:
	shown_xp = value
	page.queue_redraw()

func _save() -> void:
	pending_exit = -1
	saved = not preview and progress.bank(target,cargo.recordings,cargo,alert)
	retry.visible = not preview and not saved
	error = "进度未保存，请重试后再离开。" if retry.visible else ""
	if is_visible_in_tree(): (retry if retry.visible else home).grab_focus()
	page.queue_redraw()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	color = Color("#080e1bf0")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Style.make_theme(Body, 19)
	add_child(page)
	page.set_anchors_preset(Control.PRESET_CENTER)
	page.size = Vector2(980,560)
	page.position = (size - page.size) * .5
	page.draw.connect(_draw_page)
	tape_scroll.position = Vector2(376,50)
	tape_scroll.size = Vector2(560,56)
	tape_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(tape_scroll)
	tapes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tapes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tapes.alignment = FlowContainer.ALIGNMENT_END
	tapes.add_theme_constant_override("h_separation",16)
	tapes.add_theme_constant_override("v_separation",2)
	tape_scroll.add_child(tapes)
	_action(map, "查看地图", 44, 136, func(): map_requested.emit())
	_action(retry, "重试保存", 196, 140, _save)
	_action(restart, "再来一局" if OS.has_feature("mobile") else "再来一局　" + Keys.label(&"restart"), 582, 166, _leave.bind(true))
	_action(home, "返回标题", 766, 170, _leave.bind(false))
	home.theme_type_variation = &"PrimaryAction"
	hide()

func _action(button: Button, title: String, x: float, width: float, callback: Callable) -> void:
	page.add_child(button)
	button.text = title
	button.position = Vector2(x,478)
	button.size = Vector2(width,48)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	Device.bind_menu_accept(button)

func _leave(again: bool) -> void:
	if retry.visible and pending_exit != int(again):
		pending_exit = int(again)
		error = "奖励未保存。再次选择「%s」将放弃奖励。" % ("再来一局" if again else "返回标题")
		retry.grab_focus()
		page.queue_redraw()
		return
	pending_exit = -1
	if again and not preview:
		var cancel := func(): page.show(); restart.grab_focus()
		if preload("res://factory/archive_menu.gd").prepare(self,preload("res://player/talent_build.gd").new(),cancel,_depart.bind(true)):
			page.hide()
			return
	_depart([],again)

func _depart(keys: Array, again: bool) -> void:
	var tree := get_tree()
	if keys: tree.set_meta(Progress.Pool.PENDING,keys)
	var status := tree.reload_current_scene() if again else tree.change_scene_to_file("res://factory/title_screen.tscn")
	if status == OK:
		tree.paused = false
	else:
		if keys: tree.remove_meta(Progress.Pool.PENDING)
		page.show()
		error = "场景加载失败，请重试。"
		page.queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not page.visible: return
	if event is InputEventKey and event.pressed and not event.echo and Keys.matches(event, &"restart"):
		get_viewport().set_input_as_handled()
		_leave(true)

func _text(x: float, y: float, words: String, points: int, ink: Color, width := -1.0, heading := false) -> void:
	var align := HORIZONTAL_ALIGNMENT_RIGHT if width > 0 else HORIZONTAL_ALIGNMENT_LEFT
	page.draw_string(Style.Display if heading else Body,Vector2(x,y),words,align,width,points,ink)

func _draw_page() -> void:
	page.draw_style_box(Style.box(Style.Inset, Style.Edge, 0,0,8), Rect2(Vector2.ZERO,page.size))
	page.draw_rect(Rect2(1,1,978,110),Style.Plate)
	page.draw_line(Vector2(0,111),Vector2(980,111),Style.Edge)
	var crest := Vector2(77,56)
	page.draw_circle(crest,33,Style.Gold,false,1.5,true)
	page.draw_arc(crest,39,.22,PI-.22,48,Style.Gold,1,true)
	page.draw_arc(crest,39,PI+.22,TAU-.22,48,Style.Gold,1,true)
	Style.draw_key(page,crest+Vector2(-10,8),10,-.65,Style.Gold)
	for side in [-1,1]: Style.spark(page,crest+Vector2(39*side,0),6,Style.Gold)
	_text(141,62 if exit_line else 71,"撤离成功",40,Style.Gold,-1,true)
	if exit_line: _text(143,92,exit_line,16,Style.Paper)
	_text(450,42 if tape_scroll.visible else 64,"基地大门　　·　　已搜空 %d 个容器" % searched if searched > 0 else "基地大门",19,Style.Quiet,486)
	if tape_scroll.visible: _text(313,84,"带回",16,Style.Gold)
	_text(44,166,"带回资料",26,Style.Paper,-1,true)
	_text(250,164,"%d 份" % cargo.count,22,Style.Mint,181)
	for i in 3:
		var y := 209 + i * 40
		var tone: Color = Style.QualityInk[i+1]
		page.draw_texture_rect(Papers[i], Rect2(44,y-22,26,26),false)
		_text(81,y,Progress.Inventory.Item.RARITY_NAMES[i+1]+"资料",19,tone)
		_text(202,y,"× %d" % cargo.tiers[i],19,Style.Quiet)
		var value := "%d 点经验" % (cargo.tiers[i]*(i+1))
		if target == Progress.LIMIT:
			value = "+%d 魔法币" % (spare[i]*Progress.Pool.RATES[i]) if spare[i] else "—"
		_text(280,y,value,19,Style.Gold if spare[i] else Style.Paper,151)
	page.draw_line(Vector2(44,309),Vector2(431,309),Style.Edge)
	_text(44,342,"撤离奖励",19,Style.Paper)
	_text(280,342,"已满级" if before == Progress.LIMIT else "%d 点经验" % Progress.ESCAPE_XP,19,Style.Paper,151)
	var rank := Alert.tier_for(alert)
	_text(44,379,"%s　%d" % [Alert.NAMES[rank],alert],19,Tones[rank])
	if alert_bonus: _text(189,379,"+%d 魔法币" % alert_bonus,19,Style.Gold)
	if before < Progress.LIMIT: _text(300,379,"经验 +%d%%" % alert,18,Tones[rank],131)
	var replay := not preview and target - before < cargo.earned(alert) and target < Progress.LIMIT
	_text(44,428,"补发经验" if replay else "本局经验",20,Style.Paper)
	_text(213,428,"+%s" % Progress.format_credit(target - before),32,Style.Gold,218)
	page.draw_line(Vector2(477,148),Vector2(477,429),Style.Edge)
	_draw_reward()
	if not error.is_empty(): _text(44,461,error,16,Color("#ffac94"))

func _draw_reward() -> void:
	var old := Progress.level_at(before)
	var level := Progress.level_at(shown_xp)
	var full := level == Progress.MAX_LEVEL
	_text(525,166,"角色等级",26,Style.Paper,-1,true)
	if preview: _text(693,164,"调试预览 · 不保存",17,Style.Quiet,243)
	elif level > old and saved: _text(734,164,"天赋点 +%d" % (level-old),22,Style.Mint,202)
	if level > old:
		_text(527,252,str(old),52,Style.Quiet)
		page.draw_line(Vector2(620,234),Vector2(689,234),Style.Edge,2)
		page.draw_polyline(PackedVector2Array([Vector2(676,225),Vector2(689,234),Vector2(676,243)]),Style.Highlight,2,true)
		_text(718,253,str(level),62,Style.Gold)
		Style.spark(page,Vector2(811,215),9,Style.Gold)
	else:
		_text(527,253,str(level),62,Style.Gold)
		_text(614,251,"级",24,Style.Quiet)
	_text(525,312,"经验",18,Style.Quiet)
	_text(676,312,Progress.xp_label(shown_xp),19,Style.Paper,260)
	var left := shown_xp % Progress.PER_LEVEL
	var fill := 1.0 if full else float(left) / Progress.PER_LEVEL
	page.draw_rect(Rect2(525,330,409,11),Style.Edge)
	page.draw_rect(Rect2(525,330,409*fill,11),Style.Gold if full else Style.Mint)
	for i in range(1,10): page.draw_rect(Rect2(525+roundi(i*40.9),330,2,11),Style.Inset)
	_text(525,386,"天赋点上限",19,Style.Paper)
	var points := str(Progress.capacity(shown_xp))
	if level > old: points = "%d  →  %s" % [Progress.capacity(before),points]
	_text(716,386,points,22,Style.Mint,220)
	if shown_xp != target or preview or not saved: return
	if full or coins:
		_text(525,426,"魔法币",19,Style.Paper)
		_text(715,426,"%d  ( +%d )" % [progress.archive.coins,coins],22,Style.Gold,221)
	elif level > old:
		_text(525,426,"前往「天赋配置」分配天赋点。",18,Style.Quiet)
	else:
		_text(525,426,"还差 %s 点经验升级" % Progress.format_credit(Progress.PER_LEVEL - left),18,Style.Quiet)
