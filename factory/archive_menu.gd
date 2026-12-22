extends Control

signal closed
signal packed(keys: Array)

const Profile := preload("res://player/escape_progress.gd")
const Pool := Profile.Pool
const Skills := Profile.Skills
const Loot := preload("res://factory_loot.gd")
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const Stage := preload("res://factory/star_stage.gd")
const Device := preload("res://factory/input_device.gd")
const ProjectorArt := preload("res://factory/art/star_tools.svg")
const ToolFrames := {&"saw":Vector2(0,0), &"scissors":Vector2(1,0), &"wire":Vector2(0,1), &"oil_pack":Vector2(1,1)}
const Body := preload("res://factory/art/fonts/body.otf")
const Ink := Color("#12152b")
const Gold := Color("#ffe09e")
const Fog := Color("#bdc7e8")
const White := Color("#fff9ed")
const Line := Color("#595e89")
const Dark := Color("#151b38ed")
const Purple := Color("#c9a7ff")
const Tabs := ["仓库","星轨抽取","录像带兑换"]
enum View { DEPOT, BANNER, EXCHANGE, ODDS, HISTORY, REVEAL, RESULT, PACK }

var profile := Profile.new()
var view := View.DEPOT
var stage := Stage.new()
var page := Control.new()
var selection := []
var results := []
var group := 2
var voucher := true
var selected: StringName
var notice: Label
var sheet: Control
var sending := false

static func prepare(parent: Control, build, cancel: Callable, launch: Callable) -> bool:
	if build.points.z < 5 or build.progress.archive.stock.is_empty(): return false
	var menu := new()
	menu.view = View.PACK
	menu.closed.connect(cancel)
	menu.packed.connect(launch)
	parent.add_child(menu)
	return true

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Style.make_theme(Body,21)
	add_child(stage)
	stage.finished.connect(_open.bind(View.RESULT))
	add_child(page)
	page.size = Stage.Center*2
	resized.connect(_center)
	_center()
	_open(view)

func _center() -> void:
	page.position = ((size-page.size)*.5).round()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or sending: return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()

func _back() -> void:
	if view == View.REVEAL:
		stage.end()
	elif view in [View.RESULT,View.HISTORY,View.ODDS]:
		_open(View.BANNER)
	else:
		sending = true
		closed.emit()
		queue_free()

func _label(parent: Control, area: Rect2, words: String, points := 21, tone := White, title := false, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Style.label(words,points,tone,title)
	label.position = area.position
	label.size = area.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = align
	label.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _btn(parent: Control, area: Rect2, words: String, action: Callable, hot := false, points := 22) -> Button:
	var b := Button.new()
	b.text = words
	b.position = area.position
	b.size = area.size
	Night.action(b,hot,5)
	b.add_theme_font_size_override("font_size",points)
	Device.bind_menu_accept(b)
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func _panel(area: Rect2) -> Panel:
	var p := Panel.new()
	p.position = area.position
	p.size = area.size
	p.add_theme_stylebox_override("panel",Style.box(Color("#11172fe8"),Line,0,0,9))
	p.draw.connect(func():
		Night.wash(p,Rect2(2,6,p.size.x-4,minf(110,p.size.y-9)),Color("#766aef1a"),Color("#766aef00"),true)
		Night.line(p,Vector2(19,1),Vector2(p.size.x*.64,1),Night.Violet)
	)
	sheet.add_child(p)
	return p

func _grid(area: Rect2, columns: int) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.position = area.position
	scroll.size = area.size
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	sheet.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation",15)
	grid.add_theme_constant_override("v_separation",15)
	scroll.add_child(grid)
	return grid

func _open(next: int) -> void:
	if sending: return
	var scroll_y := 0
	if sheet and next==view and view==View.PACK:
		for node in sheet.get_children():
			if node is ScrollContainer: scroll_y = node.scroll_vertical
	view = next
	stage.banner = view == View.BANNER
	if sheet:
		page.remove_child(sheet)
		sheet.queue_free()
	sheet = Control.new()
	page.add_child(sheet)
	sheet.size = page.size
	if view == View.REVEAL:
		_btn(sheet,Rect2(1230,42,140,56),"跳过  ›",stage.end).grab_focus()
		return
	sheet.draw.connect(func():
		Night.line(sheet,Vector2(64,112),Vector2(1376,112),Night.Gold)
		Night.line(sheet,Vector2(1376,112),Vector2(64,112),Night.Violet)
	)
	if view == View.PACK:
		_label(sheet,Rect2(75,36,560,60),"出发准备",35,Gold,true)
	else:
		for i in Tabs.size():
			var active := (view==i or (view>View.EXCHANGE and i==View.BANNER))
			var tab := _btn(sheet,Rect2(65+i*200,37,184,56),Tabs[i],_open.bind(i),active)
			if active: tab.grab_focus()
		var wallet := _label(sheet,Rect2(875,34,322,62),"魔法币    %d" % profile.archive.coins,25,Gold,false,HORIZONTAL_ALIGNMENT_RIGHT)
		wallet.draw.connect(func():
			var x := wallet.size.x-Body.get_string_size(wallet.text,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x-30
			_coin(wallet,Vector2(x,31),15,Gold)
		)
	_btn(sheet,Rect2(1248,37,127,56),"返回",_back)
	notice = _label(sheet,Rect2(72,845,1296,43),"",20,Color("#ffb4a8"),false,HORIZONTAL_ALIGNMENT_CENTER)
	if not profile.readable: notice.text = "局外存档读取失败"
	match view:
		View.BANNER: _banner()
		View.RESULT: _result()
		View.ODDS: _odds()
		View.HISTORY: _history()
		View.EXCHANGE: _exchange()
		View.PACK, View.DEPOT: _depot(scroll_y)

func _coin(c: Control, at: Vector2, r: float, ink: Color) -> void:
	c.draw_circle(at,r,ink,false,2,true)
	c.draw_arc(at,r-4,.2,TAU-.2,36,ink,1,true)
	Style.spark(c,at,r*.62,ink)

func _banner() -> void:
	_label(sheet,Rect2(95,216,490,40),"录 像 带　／　钥 匙 卡",20,Gold)
	var nameplate := _label(sheet,Rect2(84,247,560,136),"星轨回响",98,White,true)
	nameplate.add_theme_color_override("font_shadow_color",Color("#9278e4a8"))
	nameplate.add_theme_constant_override("shadow_offset_y",5)
	sheet.draw.connect(func():
		for i in 5: _star(sheet,Vector2(114+i*42,413),16,Gold)
		sheet.draw_line(Vector2(322,413),Vector2(523,413),Gold,1.2,true)
		Style.spark(sheet,Vector2(524,413),7,Gold)
	)
	_label(sheet,Rect2(94,449,570,62),"稀有录像带自选",41,Gold,true)
	_label(sheet,Rect2(96,519,510,48),"每 10 抽至少获得 1 件四星或五星",23,Fog)
	_btn(sheet,Rect2(96,600,166,53),"概率详情",_open.bind(View.ODDS),false,20)
	_btn(sheet,Rect2(279,600,166,53),"抽取记录",_open.bind(View.HISTORY),false,20)
	_draw_controls()

func _draw_controls() -> void:
	var a := profile.archive
	_panel(Rect2(66,739,1308,101))
	_label(sheet,Rect2(101,747,520,44),"距五星至多   %d   抽" % (90-a.five),25,Gold)
	_label(sheet,Rect2(102,789,520,39),"下次五星必得自选" if a.choice_due or a.radiance==3 else "五星有机会获得自选录像带",19,Fog)
	for count in [1,10]:
		var b := _btn(sheet,Rect2(663 if count==1 else 1016,755,333,69),"",_pull.bind(count),count==10)
		b.accessibility_name = "单抽" if count==1 else "十连"
		var ink := Ink if count==10 else White
		_label(b,Rect2(41,0,118,69),b.accessibility_name,29,ink,true)
		_label(b,Rect2(228,0,85,69),"× %d" % count,24,ink)
		b.draw.connect(func():
			b.draw_line(Vector2(163,16),Vector2(163,53),Color(ink,.27))
			_coin(b,Vector2(199,35),15,ink)
		)

func _pull(count: int) -> void:
	if view not in [View.RESULT,View.BANNER]: return
	if profile.archive.coins < count:
		notice.text = "魔法币不足　·　撤离时每 10 点警戒可得 1 枚魔法币"
		return
	var prizes := profile.draw_prizes(count)
	if prizes.is_empty():
		notice.text = "抽取未保存，魔法币未扣除"
		return
	_reveal(prizes)

func _reveal(prizes: Array) -> void:
	results = prizes
	_open(View.REVEAL)
	stage.play(results.map(_award))

# Presentation copies never enter reward history or the saved profile.
func _award(prize: Dictionary) -> Dictionary:
	var icon: Texture2D
	var label: String
	var category := "稀 有 录 像 带"
	if prize.id in Pool.CHOICE_GROUPS:
		if prize.id == Pool.COMMON_CHOICE:
			icon = Loot.Tapes[0]
			category = "普 通 录 像 带"
		else:
			icon = Stage.Tape
		label = "自选券"
	elif Skills.NAMES.has(prize.id):
		icon = Loot.Tapes[Skills.group(prize.id)]
		label = Skills.NAMES[prize.id]
	else:
		var item := Loot.supply(prize.id)
		if ToolFrames.has(prize.id):
			var art := AtlasTexture.new()
			art.atlas = ProjectorArt
			art.filter_clip = true
			var cell := ProjectorArt.get_size()*.5
			art.region = Rect2(ToolFrames[prize.id]*cell,cell)
			icon = art
		else:
			icon = item.icon
		label = item.display_name
		if prize.id in Pool.CARDS: category = "房 间 钥 匙 卡"
	return {"stars":prize.stars, "icon":icon, "label":label, "category":category, "card":prize.id in Pool.CARDS}

func _star(c: Control, at: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at+Vector2.from_angle(-PI*.5+TAU*i/10)*r*(1 if i%2==0 else .48))
	c.draw_colored_polygon(pts,color)

func _name(prize: Dictionary) -> String:
	if prize.id in Pool.CHOICE_GROUPS: return Loot.Item.RARITY_NAMES[Pool.CHOICE_GROUPS[prize.id]+1]+"录像带自选"
	if Skills.NAMES.has(prize.id): return Skills.NAMES[prize.id]
	return Loot.supply(prize.id).display_name

func _icon(c: Control, tex: Texture2D, area: Rect2) -> void:
	var pic := TextureRect.new()
	pic.texture = tex
	pic.texture_filter = TEXTURE_FILTER_LINEAR
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	pic.position = area.position
	pic.size = area.size
	c.add_child(pic)

func _card(prize: Dictionary, index: int) -> void:
	var one := results.size()==1
	var w := 352 if one else 239
	var h := 423 if one else 234
	var x := 544 if one else 91+(index%5)*255
	var y := 234 if one else 195+floori(index/5.0)*250
	var p := _panel(Rect2(x,y,w,h))
	p.pivot_offset = p.size*.5
	var tone: Color = Stage.Tints[prize.stars-3]
	p.add_theme_stylebox_override("panel",Style.box(Ink.lerp(tone,.13),tone,0,0,8))
	p.draw.connect(func():
		p.draw_texture_rect(stage.halo,Rect2(0,0,w,h*.77),false,Color(tone,.44))
		var cx := w*.5
		for i in prize.stars:
			_star(p,Vector2(cx+(i-(prize.stars-1)*.5)*24,h*(.65 if one else .61)),10,tone)
		for side in [-1,1]:
			for i in 7:
				var corner := Vector2(cx+side*(cx-10)-2,h*(.10+i*.07))
				p.draw_rect(Rect2(corner,Vector2(4,7)),Color(tone,.36))
			p.draw_line(Vector2(cx+side*12,6),Vector2(cx+side*(cx-12),6),Color(tone,.42))
		Style.spark(p,Vector2(cx,7),8,tone)
		p.draw_line(Vector2(14,h-3),Vector2(w-14,h-3),tone,4)
	)
	var desc := "已存入仓库"
	if prize.id in Pool.CHOICE_GROUPS:
		desc = "自选券 ×1"
	elif Skills.NAMES.has(prize.id):
		var tier := Skills.group(prize.id)
		desc = Loot.Item.RARITY_NAMES[tier+1]+("映片 +1" if prize.converted else "录像带 +1")
	_icon(p,stage.awards[index].icon,Rect2(w*.14,h*.11,w*.72,h*.39))
	_label(p,Rect2(0,h*.686,w,h*.13),_name(prize),32 if one else 23,tone,true,HORIZONTAL_ALIGNMENT_CENTER)
	_label(p,Rect2(0,h*.826,w,h*.112),desc,22 if one else 17,Fog,false,HORIZONTAL_ALIGNMENT_CENTER)
	p.modulate.a = 0
	var tween := p.create_tween()
	tween.tween_interval(.048*index)
	tween.tween_property(p,"modulate:a",1,.19)
	tween.parallel().tween_property(p,"scale",Vector2.ONE,.33).from(Vector2(.07,1.07)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(p,"position:y",float(y),.27).from(y+31.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	if prize.stars>=4:
		var foil := Control.new()
		p.add_child(foil)
		foil.size = Vector2(w,h)
		foil.clip_contents = true
		foil.mouse_filter = MOUSE_FILTER_IGNORE
		var shine := Control.new()
		shine.mouse_filter = MOUSE_FILTER_IGNORE
		foil.add_child(shine)
		shine.draw.connect(func():
			for gap in [0,57]:
				var left := float(gap)
				var end := left+(38 if gap==0 else 8)
				shine.draw_colored_polygon(PackedVector2Array([Vector2(left,0),Vector2(end,0),Vector2(end-91,h),Vector2(left-91,h)]),Color(tone.lerp(Color.WHITE,.71),.20 if prize.stars==5 else .115))
			Style.spark(shine,Vector2(0,9),11,tone)
		)
		shine.position.x = -70
		var sweep := shine.create_tween().set_loops(0 if prize.stars==5 else 1)
		sweep.tween_interval(.54+index*.05)
		sweep.tween_property(shine,"position:x",w+105.,.86).from(-70.)
		sweep.tween_interval(2.0)

func _result() -> void:
	_label(sheet,Rect2(90,124,500,58),"抽取结果",32,White,true)
	for i in results.size(): _card(results[i],i)
	if profile.archive.common_vouchers:
		_btn(sheet,Rect2(817,126,255,53),"普通自选  × %d" % profile.archive.common_vouchers,_pick_group.bind(0,true),true)
	if profile.archive.vouchers:
		_btn(sheet,Rect2(1090,126,255,53),"稀有自选  × %d" % profile.archive.vouchers,_pick_group.bind(2,true),true)
	_draw_controls()

func _odds() -> void:
	_panel(Rect2(72,152,1296,669))
	_label(sheet,Rect2(118,181,248,62),"抽取规则",36,White,true)
	_label(sheet,Rect2(379,181,680,62),"第 74 抽起，五星概率依次为 6.6%、12.6%、18.6%…第 90 抽必出。",21,Gold)
	var rows := [
		[Gold,"五星　0.6%","稀有录像带自选基础概率 50%。未抽中自选，下次五星必得自选。","未中自选时，随机稀有录像带占 50%，档案室、监控室钥匙卡各占 25%。"],
		[Purple,"四星　5.1%","罕见消耗品 50%，罕见录像带和普通自选券各 25%。","抽到消耗品后，下次四星罕见录像带和普通自选券各半。第 9 抽升至 56.1%，第 10 抽保底。"],
		[Stage.Tints[0],"三星　94.3%","普通消耗品 ×1。","同类奖品等概率抽取。单抽和十连共用保底。五星优先，四星顺延。"]]
	for i in rows.size():
		var y := 266+i*116
		var r: Array = rows[i]
		_label(sheet,Rect2(121,y,252,52),r[1],26,r[0],true)
		_label(sheet,Rect2(379,y,948,50),r[2],21)
		_label(sheet,Rect2(379,y+42,948,45),r[3],20,Fog)
	_label(sheet,Rect2(122,634,1120,50),"星辉保护（仅五星）",24,Gold,true)
	_label(sheet,Rect2(122,680,1190,50),"初始 1 层。未中自选加 1 层，抽中自选减 1 层，最低 0 层。保底自选不改变层数。",21)
	_label(sheet,Rect2(122,729,1190,50),"未中自选时，2 层有 10% 概率改为自选，3 层必定改为自选。触发后回到 1 层。",21,Fog)
	_label(sheet,Rect2(1030,180,274,62),"星辉   %d 层" % profile.archive.radiance,22,Gold,false,HORIZONTAL_ALIGNMENT_RIGHT)

func _history() -> void:
	var a := profile.archive
	_label(sheet,Rect2(95,145,1240,58),"抽取记录　·　最近 %d 抽" % a.history.size(),31,Gold,true)
	var grid := _grid(Rect2(95,233,1280,578),1)
	for i in a.history.size():
		var prize: Dictionary = a.history[-1-i]
		var tone: Color = Stage.Tints[prize.stars-3]
		var row := Panel.new()
		row.add_theme_stylebox_override("panel",Style.box(Dark,Color(tone,.45),0,0))
		row.custom_minimum_size = Vector2(1237,62)
		grid.add_child(row)
		_label(row,Rect2(34,0,210,62),"第 %d 抽" % (a.draws-i),20,Fog)
		_label(row,Rect2(270,0,200,62),"%d 星" % prize.stars,22,tone)
		_label(row,Rect2(451,0,480,62),_name(prize)+("录像带" if Skills.NAMES.has(prize.id) else ""),22,tone)
		if prize.get("converted",false): _label(row,Rect2(989,0,235,62),"映片 +1",21,tone)

func _pick_group(tier: int, use_ticket := false) -> void:
	group = tier
	voucher = use_ticket
	selected = &""
	_open(View.EXCHANGE)

func _exchange() -> void:
	var a := profile.archive
	var grade: String = Loot.Item.RARITY_NAMES[group+1]
	var due: int = 1 if voucher else 2
	var balance: int = a[Pool.VOUCHER_KEYS[group]] if voucher else a.shards[group]
	_label(sheet,Rect2(86,149,610,68),"自选一盘%s录像带" % grade,36,Gold,true)
	_label(sheet,Rect2(690,152,658,64),"满级录像带折成 1 枚同品质映片",21,Fog,false,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 5:
		var ticket := i < 2
		var index: int = [2,0,2,1,0][i]
		var active := voucher == ticket and group == index
		var amount: int = a[Pool.VOUCHER_KEYS[index]] if ticket else a.shards[index]
		var caption := "%s%s  × %d" % [Loot.Item.RARITY_NAMES[index+1],"自选券" if ticket else "映片",amount]
		_btn(sheet,Rect2(82+i*258,245,244,63),caption,_pick_group.bind(index,ticket),active)
	var ids: Array = Skills.GROUPS[group]
	var grid := _grid(Rect2(84,353,1290,345),4)
	for id in ids:
		var rank := profile.skill_level(id)
		var count: int = profile.tapes.get(id,0)
		var b := _btn(grid,Rect2(),"",_select_tape.bind(id),id==selected)
		b.custom_minimum_size = Vector2(304,145)
		b.disabled = rank==3
		b.accessibility_name = Skills.NAMES[id]
		_icon(b,Loot.Tapes[group],Rect2(14,24,82,80))
		var tone := Ink if selected==id else (Fog if rank==3 else White)
		_label(b,Rect2(103,26,202,43),Skills.NAMES[id],23,tone,true)
		_label(b,Rect2(103,77,202,41),"%d 级　%s" % [rank,Skills.progress(count,id)],18,tone)
		if rank==3: b.modulate.a = .59
	_panel(Rect2(82,731,1276,102))
	var pay := grade + ("自选券 ×1" if voucher else "映片 ×2")
	var hint := "消耗  "+pay
	if selected: hint += "　　　获得  "+Skills.NAMES[selected]+"录像带 ×1"
	_label(sheet,Rect2(112,748,905,67),hint,23,Gold)
	var confirm := _btn(sheet,Rect2(1076,749,256,66),"确认兑换",_redeem,true)
	confirm.disabled = not selected or balance < due
	if balance < due: notice.text = "还差 %d %s" % [due-balance,"张"+grade+"自选券" if voucher else "枚"+grade+"映片"]

func _select_tape(id: StringName) -> void:
	selected = id
	_open(View.EXCHANGE)

func _redeem() -> void:
	var id := selected
	if not profile.choose(id,voucher):
		notice.text = "兑换未保存，请重试"
		return
	selected = &""
	_open(View.EXCHANGE)
	notice.add_theme_color_override("font_color",Style.Mint)
	notice.text = "%s录像带 +1" % Skills.NAMES[id]

func _depot(scroll_y: int) -> void:
	var packing := view==View.PACK
	var stock: Dictionary = profile.archive.stock
	var total := 0
	for n in stock.values(): total += n
	_label(sheet,Rect2(83,143,690,68),"库存　·　%d 件" % (total-selection.size()),34,Gold,true)
	_panel(Rect2(78,233,816,583))
	var grid := _grid(Rect2(100,258,787,535),3)
	for key in stock:
		var item := Loot.stocked(key)
		if not item: continue
		var n: int = stock[key]-selection.count(key)
		var card: Control
		if packing:
			var b := _btn(grid,Rect2(),"",_toggle_item.bind(key,-1))
			b.disabled = not _can_add(key)
			b.accessibility_name = item.display_name
			card = b
		else:
			card = Panel.new()
			card.add_theme_stylebox_override("panel",Style.box(Style.QualityBase[item.rarity],Style.QualityEdge[item.rarity],0,0,8))
			grid.add_child(card)
		card.custom_minimum_size = Vector2(244,155)
		var ink: Color = Style.QualityInk[item.rarity]
		_icon(card,item.icon,Rect2(16,16,110,78))
		_label(card,Rect2(121,11,104,44),"× %d" % n,23,ink,false,HORIZONTAL_ALIGNMENT_RIGHT)
		if item.maximum_uses>1:
			_label(card,Rect2(121,56,104,34),item.wear_label(),18,Fog,false,HORIZONTAL_ALIGNMENT_RIGHT)
		_label(card,Rect2(16,97,225,49),item.display_name,22,ink,true)
		if not n or (packing and key in selection and item.key_for in Pool.CARDS): card.modulate.a = .48
	if stock.is_empty():
		var depot := Control.new()
		depot.position = Vector2(486,420)
		depot.mouse_filter = MOUSE_FILTER_IGNORE
		sheet.add_child(depot)
		depot.draw.connect(func():
			Night.orbit(depot,Vector2.ZERO,69,Night.Violet)
			depot.draw_texture_rect(preload("res://factory/art/warehouse.svg"),Rect2(-45,-45,90,90),false)
		)
		_label(sheet,Rect2(102,525,766,54),"仓库为空",30,White,true,HORIZONTAL_ALIGNMENT_CENTER)
		_label(sheet,Rect2(102,585,766,45),"撤离时，随身消耗品会存入仓库",21,Fog,false,HORIZONTAL_ALIGNMENT_CENTER)
	if scroll_y: grid.get_parent().set_deferred("scroll_vertical",scroll_y)
	_panel(Rect2(922,233,443,583))
	if packing:
		_label(sheet,Rect2(964,266,375,64),"空间背包　%d / 2" % selection.size(),31,White,true)
		var has_card := selection.any(Pool.is_card_key)
		_label(sheet,Rect2(965,331,373,40),"出发时，每种已选的卡消耗 1 张" if has_card else "点选物品装入，再点背包格取下",20,Fog)
		for i in 2:
			var slot := _btn(sheet,Rect2(960,404+i*126,365,107),"",_toggle_item.bind("",i))
			if i>=selection.size():
				slot.disabled = true
				slot.accessibility_name = "空位"
				slot.draw.connect(func():
					var c := slot.size*.5
					for d in [Vector2.RIGHT,Vector2.DOWN]:
						slot.draw_line(c-d*11,c+d*11,Night.Violet,2.0)
				)
			else:
				var item := Loot.stocked(selection[i])
				_icon(slot,item.icon,Rect2(16,20,78,67))
				_label(slot,Rect2(110,9,243,52),item.display_name,22,White)
				var detail := "本局可反复刷卡" if item.key_for in Pool.CARDS else item.wear_label()
				_label(slot,Rect2(110,55,243,39),detail,20,Fog)
		_btn(sheet,Rect2(960,703,365,73),"空手出发" if selection.is_empty() else "确认出发",_send,true,26).grab_focus()
	else:
		_label(sheet,Rect2(959,258,388,70),"空间背包",32,Gold,true)
		_label(sheet,Rect2(959,331,369,80),"法力达到 5 点，开局可从仓库\n带入最多两件物品。",22,White)
		if stock.keys().any(Pool.is_card_key):
			_label(sheet,Rect2(959,414,388,43),"钥匙卡每种限带 1 张，本局可反复刷卡",19,Fog)
		_label(sheet,Rect2(959,466,380,55),"满级资料兑换",26,White,true)
		for i in 3:
			_icon(sheet,Loot.Papers[i],Rect2(960+i*126,544,75,61))
			_label(sheet,Rect2(960+i*126,607,105,41),"%d 币" % Pool.RATES[i],20,Style.QualityInk[i+1])
		_btn(sheet,Rect2(960,703,365,73),"星轨抽取",_open.bind(View.BANNER),true,26)

func _can_add(key: String) -> bool:
	return selection.size()<2 and selection.count(key)<Pool.pack_limit(profile.archive.stock,key)

func _toggle_item(key: String, slot: int) -> void:
	if slot >= 0: selection.remove_at(slot)
	elif _can_add(key): selection.append(key)
	_open(View.PACK)

func _send() -> void:
	if sending: return
	sending = true
	packed.emit(selection.duplicate())
	queue_free()
