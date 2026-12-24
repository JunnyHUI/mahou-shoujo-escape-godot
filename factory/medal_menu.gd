extends ColorRect

const Progress := preload("res://player/escape_progress.gd")
const Art := preload("res://factory/medal_art.gd")
const Style := preload("res://factory/interface_finish.gd")
const Night := preload("res://factory/night_ui.gd")
const Device := preload("res://factory/input_device.gd")
const Body := preload("res://factory/art/fonts/body.otf")
signal closed(score: int)

var profile := Progress.new()
var best := profile.best_danger()
var worn := profile.worn_medal()
var selected := 0
var tiles: Array[Button] = []
var display := Control.new()
var equip := Button.new()
var back := Button.new()
var hint := Label.new()

static func _button(parent: Control, button: Button, rect: Rect2, text: String, callback: Callable, primary := false) -> void:
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	button.text = text
	Night.action(button,primary)
	Device.bind_menu_accept(button)
	button.pressed.connect(callback)

func _ready() -> void:
	name = "MedalMenu"
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	color = Color("#05071bdc")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Style.make_theme(Body,20)
	var panel := Panel.new()
	add_child(panel)
	panel.set_anchors_preset(PRESET_CENTER)
	panel.size = Vector2(1112,698)
	panel.position = (size-panel.size)*.5
	panel.add_theme_stylebox_override("panel",Style.box(Night.Ink,Night.Rim,0,0,12))
	panel.draw.connect(func():
		Night.wash(panel,Rect2(2,2,1108,380),Color("#65599940"),Color("#191b3800"),true)
		var dust := RandomNumberGenerator.new()
		dust.seed = 473
		for i in 180:
			var at := Vector2(dust.randf_range(20,1092),dust.randf_range(112,670))
			panel.draw_circle(at,dust.randf_range(.45,1.45),Color("#aca7ff50"))
		for x in [224,420]:
			for y in [295,481]:
				panel.draw_line(Vector2(x-54,y),Vector2(x+54,y),Color("#aca7ff3c"))
				Style.spark(panel,Vector2(x,y),5,Night.Violet)
		Night.line(panel,Vector2(30,1),Vector2(700,1))
		Night.line(panel,Vector2(1082,697),Vector2(392,697),Night.Violet)
		panel.draw_line(Vector2(36,92),Vector2(1076,92),Night.Rim)
		panel.draw_line(Vector2(632,116),Vector2(632,660),Color("#394059"))
		Style.spark(panel,Vector2(632,92),6,Night.Gold)
	)
	var title := Style.label("收押徽章",34,Night.Gold,true)
	title.position = Vector2(36,22)
	panel.add_child(title)
	var stats := Style.label(tr("已解锁  %d / 9　　最高撤离危险值  %d") % [Progress.MEDALS.filter(func(t): return t<=best).size(),best],19,Style.Quiet)
	stats.position = Vector2(228,35)
	panel.add_child(stats)
	_button(panel,back,Rect2(964,24,112,46),"返回",_close)
	for i in Progress.MEDALS.size():
		var tier: int = Progress.MEDALS[i]
		var tile := Button.new()
		tiles.append(tile)
		var rect := Rect2(36+196*(i%3),116+186*floori(i/3.0),182,172)
		_button(panel,tile,rect,"",_select.bind(tier))
		tile.name = "Tier%d"%tier
		tile.tooltip_text = tr("%s  ·  危险值 %d") % [tr(Art.Titles[i]),tier]
		tile.toggle_mode = true
		for state in ["normal","pressed","focus","hover","hover_pressed"]:
			tile.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		tile.draw.connect(_tile.bind(tile,tier))
	panel.add_child(display)
	display.position = Vector2(644,99)
	display.size = Vector2(456,405)
	display.mouse_filter = MOUSE_FILTER_IGNORE
	display.draw.connect(_preview)
	hint.position = Vector2(644,510)
	hint.size = Vector2(456,48)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(hint)
	_button(panel,equip,Rect2(736,585,272,61),"佩戴",_wear,true)
	_select(worn if worn else maxi(20,Progress.medal_tier(best)))
	tiles[Progress.MEDALS.find(selected)].grab_focus()
	Style.reveal(panel)

func _tile(tile: Button, tier: int) -> void:
	var locked := tier>best
	var at := tile.size*.5
	var focused := tile.is_hovered() or tile.has_focus()
	if selected==tier or focused:
		var color := Night.Gold if tier==selected else Night.Violet
		for i in 12:
			tile.draw_circle(at,36+i*4,Color(color,.014))
		for side: int in [-1,1]:
			var offset := Vector2(side*83,0)
			var angle := 0.0 if side==1 else PI
			tile.draw_arc(at,82,angle-.64,angle+.64,28,color,1.3,true)
			Style.spark(tile,at+offset,7,color)
	Art.paint(tile,at,170,profile.medal_number(tier))
	if locked:
		tile.draw_texture_rect(Style.LockIcon,Rect2(143,130,24,25),false,Style.Paper)
	elif tier==worn:
		tile.draw_circle(Vector2(159,149),14,Style.Mint)
		tile.draw_polyline([Vector2(152,149),Vector2(157,154),Vector2(166,144)],Night.Ink,3,true)

func _preview() -> void:
	var index := Progress.MEDALS.find(selected)
	var tint := Color(Art.Stones[index])
	var at := Vector2(228,164)
	for i in 18:
		display.draw_circle(at,62+7*i,Color(tint,.013))
	Night.orbit(display,at,139,Color(tint,.58))
	display.draw_set_transform(at,-.38,Vector2(1,.42))
	display.draw_arc(Vector2.ZERO,209,0,TAU,128,Color(tint,.25),1.6,true)
	display.draw_set_transform(Vector2.ZERO)
	for i in 16:
		var ray := Vector2.from_angle(.38*i+.12)
		Style.spark(display,at+ray*(146-i%3*17),3+i%4,Color(tint,.4+i%3*.14))
	Art.paint(display,at+Vector2(0,17),344,profile.medal_number(selected))
	display.draw_string(Style.Display,Vector2(0,398),tr(Art.Titles[index]),HORIZONTAL_ALIGNMENT_CENTER,456,34,Night.Gold)

func _select(tier: int) -> void:
	selected = tier
	for i in tiles.size():
		var active: bool = Progress.MEDALS[i]==tier
		tiles[i].set_pressed_no_signal(active)
		tiles[i].self_modulate = Color("#87859c") if Progress.MEDALS[i]>best and not active else Color.WHITE
	equip.disabled = best<tier or not profile.readable
	equip.text = "未解锁" if best<tier else ("摘下" if worn==tier else "佩戴")
	hint.add_theme_color_override("font_color",Style.Quiet)
	hint.text = tr("危险值 ≥ %d 时撤离") % tier
	if not profile.readable: hint.text = "无法读取档案"
	display.queue_redraw()
	Style.reveal(display)

func _wear() -> void:
	var target := 0 if selected==worn else selected
	if not profile.wear_medal(target):
		hint.text = "佩戴状态未保存，请重新打开徽章页"
		return
	worn = target
	for tile in tiles: tile.queue_redraw()
	_select(selected)

func _close() -> void:
	closed.emit(profile.medal_number(worn))
	queue_free()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT) or (event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_B):
		get_viewport().set_input_as_handled()
		_close()
