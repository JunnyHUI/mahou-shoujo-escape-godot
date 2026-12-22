extends Control

const Night := preload("res://factory/night_ui.gd")
const BuildMode := preload("res://factory/build_mode.gd")

const Archive := preload("res://factory/archive_menu.gd")
const Build := preload("res://player/talent_build.gd")
const GuidePath := "res://factory/field_guide.gd"
const DebugScene := "res://pixel_top/debug_factory.tscn"
const Portrait := preload("res://factory/art/title_character.png")
const Matte := preload("res://factory/title_character.gdshader")
var character := Sprite2D.new()
var hardcore := CheckButton.new()
const AudioMenu := preload("res://factory/audio_menu.gd")
const DisplayOptions := preload("res://factory/display_options.gd")
const Device := preload("res://factory/input_device.gd")
const Finish := preload("res://factory/interface_finish.gd")
const NightSky := preload("res://factory/art/title_sky.svg")
const Dial := preload("res://factory/art/alert_dial.svg")
const Strip := preload("res://factory/shift_strip.gd")
const CoverSize := Vector2(1440, 900)

@onready var start_button: Button = $Menu/Actions/Start
@onready var debug_button: Button = $Menu/Actions/Debug
@onready var abilities: Button = $Menu/Actions/Abilities
@onready var exit_button: Button = $Menu/Exit

const Loot := preload("res://factory_loot.gd")
const Alert := preload("res://factory/alert_rules.gd")

func _ready() -> void:
	AudioMenu.Mix.route(&"Master")
	get_window().title = "魔法少女又白给了 · " + $Menu/Location.text
	character.texture = Portrait
	character.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	character.flip_h = true
	character.material = ShaderMaterial.new()
	character.material.shader = Matte
	add_child(character)
	move_child(character, 0)
	resized.connect(_layout_cover)
	_layout_cover()
	$Menu.draw.connect(_draw_menu)
	_add_comet()
	var resolution := DisplayOptions.new()
	resolution.position = Vector2(76, 790)
	resolution.size = Vector2(240, 50)
	resolution.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
	resolution.add_theme_color_override("font_color",Finish.Quiet)
	resolution.add_theme_stylebox_override("normal",Finish.box(Color("#161d34"),Color("#444966"),12,4,5))
	resolution.add_theme_stylebox_override("hover",Finish.box(Finish.Plate,Finish.Highlight,12,4,5))
	$Menu.add_child(resolution)
	if OS.has_feature("android"):
		_add_compat_switch()
	var switch := preload("res://factory/marker_switch.gd").new()
	switch.position = Vector2(326,790)
	switch.size = Vector2(146,50)
	switch.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
	$Menu.add_child(switch)
	_add_fabric_switch()
	_add_scene_switch()
	var load_button := Button.new()
	load_button.name = "Load"
	load_button.text = "读档"
	load_button.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
	load_button.pressed.connect(_open_saves)
	$Menu.add_child(load_button)
	var row := HBoxContainer.new()
	row.position = Vector2(92,409)
	row.size.x = 596
	row.add_theme_constant_override("separation",16)
	$Menu.add_child(row)
	var caption := Label.new()
	caption.text = "初始警戒"
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(180,40)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.accessibility_name = caption.text
	for state in ["grabber","grabber_highlight"]:
		slider.add_theme_icon_override(state,Dial)
	slider.add_theme_stylebox_override("slider",Finish.box(Color("#434b73"),Color.TRANSPARENT,0,3,3))
	var track := Finish.box(Finish.Highlight,Color.TRANSPARENT,0,3,3)
	slider.add_theme_stylebox_override("grabber_area",track)
	slider.add_theme_stylebox_override("grabber_area_highlight",track)
	slider.draw.connect(func():
		for threshold in [20,40,70]:
			var x := roundf(12+(slider.size.x-24)*threshold/100.0)
			slider.draw_line(Vector2(x,slider.size.y/2+9),Vector2(x,slider.size.y/2+14),Finish.Quiet,1)
	)
	slider.step = 1
	slider.max_value = 100
	var number := SpinBox.new()
	number.custom_minimum_size.x = 86
	var field := number.get_line_edit()
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_stylebox_override("normal",Finish.box(Color("#12172e"),Color("#5b617f"),4,4,5))
	field.add_theme_font_size_override("font_size",19)
	field.add_theme_color_override("font_color",Finish.Paper)
	number.max_value = 100
	var level := Label.new()
	for control in [caption,slider,number,level]:
		control.add_theme_font_size_override("font_size",20)
		control.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
		row.add_child(control)
	var bonus := Label.new()
	bonus.name = "MediaBonus"
	bonus.position = Vector2(92,454)
	bonus.add_theme_font_size_override("font_size",16)
	bonus.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
	$Menu.add_child(bonus)
	Alert.hardcore_requested = false
	hardcore.name = "Hardcore"
	hardcore.text = "硬核模式"
	hardcore.position = Vector2(86,492)
	hardcore.size = Vector2(154,40)
	hardcore.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
	hardcore.add_theme_font_size_override("font_size",19)
	hardcore.add_theme_color_override("font_color",Finish.Print)
	hardcore.add_theme_color_override("font_pressed_color",Finish.Gold)
	hardcore.add_theme_color_override("font_disabled_color",Finish.Quiet)
	hardcore.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	Device.bind_menu_accept(hardcore)
	$Menu.add_child(hardcore)
	var rule := Finish.label("",16,Finish.Quiet)
	rule.position = Vector2(maxf(263, hardcore.position.x + hardcore.size.x + 14),492)
	hardcore.resized.connect(func(): rule.position.x = maxf(263, hardcore.position.x + hardcore.size.x + 14))
	rule.size = Vector2(435,40)
	rule.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rule.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
	$Menu.add_child(rule)
	hardcore.toggled.connect(func(enabled: bool):
		rule.add_theme_color_override("font_color",Finish.Gold if enabled else Finish.Quiet)
	)
	number.share(slider)
	slider.value_changed.connect(func(amount:float):
		Alert.initial = int(amount)
		var tier := Alert.tier_for(Alert.initial)
		hardcore.disabled = tier < 2
		if hardcore.disabled: hardcore.button_pressed = false
		rule.text = "初始警戒达到 40 可开启" if hardcore.disabled else "无法存档　·　罕见、稀有掉率 ×2"
		hardcore.accessibility_description = rule.text
		_refresh_bonus()
		bonus.add_theme_color_override("font_color",Finish.Gold if amount > 0 else Finish.Quiet)
		level.text = Alert.NAMES[tier]
		level.add_theme_color_override("font_color",Strip.Tones[tier])
		track.bg_color = Strip.Tones[tier]
	)
	slider.value_changed.emit(0.0)

	start_button.get_node("Arrow").add_theme_color_override("font_color",Finish.Ink)
	_style_button(start_button, true)
	var gap := abilities.position.x - debug_button.get_rect().end.x
	load_button.size = Vector2(134,72)
	if BuildMode.allows_tools():
		_style_button(debug_button, false)
		debug_button.add_theme_color_override("font_color", Finish.Quiet)
		debug_button.pressed.connect(_launch.bind(DebugScene))
	else:
		start_button.size.x = debug_button.get_rect().end.x - load_button.size.x - gap
		debug_button.free()
		debug_button = null
	exit_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	load_button.position = $Menu/Actions.position + Vector2(start_button.size.x + gap,0)
	load_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_button(load_button, false)
	load_button.draw.connect(func(): preload("res://factory/save_menu.gd").draw_tray(load_button,Vector2(31,36),false))
	_style_button(abilities, false)
	exit_button.position = Vector2(650,790)
	exit_button.tooltip_text = exit_button.text
	exit_button.accessibility_name = exit_button.text
	exit_button.text = ""
	exit_button.size = Vector2(54,50)
	_style_button(exit_button,false)
	exit_button.draw.connect(func():
		var c := exit_button.size*.5
		var ink := Color("#ffb7c7") if exit_button.is_hovered() else Finish.Quiet
		exit_button.draw_arc(c,11,-1,PI+1,36,ink,2,true)
		exit_button.draw_line(c+Vector2(0,-14),c,ink,2,true)
	)
	var audio := Button.new()
	audio.name = "Audio"
	audio.tooltip_text = "音量与按键设置"
	audio.accessibility_name = audio.tooltip_text
	audio.position = Vector2(586,672)
	audio.size = Vector2(118,56)
	audio.text = "设置"
	audio.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	audio.add_theme_font_override("font", $Menu/Location.get_theme_font("font"))
	audio.add_theme_font_size_override("font_size", 22)
	_style_button(audio, false)
	$Menu.add_child(audio)
	audio.draw.connect(func(): AudioMenu.settings_icon(audio, Vector2(27,28), Finish.Highlight))
	audio.pressed.connect(_open_audio.bind(audio))
	_guide_link("图鉴", 342, false)
	_guide_link("帮助", 464, true)
	for i in 2:
		var link := Button.new()
		link.name = "Warehouse" if i==0 else "StarPool"
		link.position = Vector2(76+i*120,672)
		link.size = Vector2(136 if i else 110,56)
		link.text = "仓库" if i==0 else "星轨抽取"
		link.icon = preload("res://factory/art/warehouse.svg") if i==0 else Archive.Stage.Tape
		link.expand_icon = true
		link.add_theme_constant_override("icon_max_width",31)
		link.add_theme_constant_override("h_separation",7)
		link.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
		link.add_theme_font_size_override("font_size",20)
		_style_button(link,false)
		if i: link.add_theme_color_override("font_color",Finish.Gold)
		link.pressed.connect(_archive.bind(i,link))
		$Menu.add_child(link)
	var language := preload("res://factory/game_language.gd").picker()
	language.position = Vector2(482,790)
	language.size = Vector2(158,50)
	language.add_theme_font_size_override("font_size",18)
	language.add_theme_font_override("font", $Menu/Location.get_theme_font("font"))
	_style_button(language,false)
	$Menu.add_child(language)
	abilities.pressed.connect(_open_abilities)
	start_button.pressed.connect(_launch.bind(ProjectSettings.get_setting_with_override("application/run/play_scene")))
	exit_button.pressed.connect(func(): get_tree().quit())
	_fit_captions()
	start_button.grab_focus()
	Finish.reveal($Menu)
	if get_tree().has_meta(&"load_error"):
		_open_saves()

func _refresh_bonus() -> void:
	var rates := Loot.media_bonus(Alert.initial)
	$Menu/MediaBonus.text = tr("资料与录像带　罕见 +%s%%　稀有 +%s%%") % [String.num(rates.x / 100.0,2),String.num(rates.y / 100.0,2)]

func _fit_captions() -> void:
	# The drawn symbols reserve space even when a translated label is longer.
	for button: Button in [start_button,$Menu/Load,$Menu/Audio,$Menu/Help,$Menu/Catalog]:
		var points := 28 if button == start_button else 22
		var span := button.size.x - 58
		if button == start_button:
			span = button.get_node("Arrow").position.x - button.get_theme_stylebox("normal").content_margin_left - 5
		var font := button.get_theme_font("font")
		var caption := tr(button.text)
		while points > 16 and font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > span:
			points -= 1
		button.add_theme_font_size_override("font_size",points)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_bonus()
		_fit_captions()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if $Menu.visible:
			get_tree().quit()
		else:
			Device.navigate_back(get_viewport())

func _appearance_button(id: String, width: float, inset: float) -> Button:
	var button := Button.new()
	button.name = id
	button.size = Vector2(width, 50)
	button.add_theme_font_override("font", $Menu/Location.get_theme_font("font"))
	button.add_theme_font_size_override("font_size", 21)
	_style_button(button, false)
	$Menu.add_child(button)
	var place := func(): button.position = Vector2(size.x-inset-width, 30) - $Menu.position
	resized.connect(place)
	place.call()
	return button

func _add_scene_switch() -> void:
	var button := _appearance_button("SceneStyle", 216, 190)
	var refresh := func():
		button.text = "优化场景测试版  ⇄" if DisplayOptions.foundry else "原版场景  ⇄"
		button.tooltip_text = "切换到原版场景" if DisplayOptions.foundry else "切换到优化场景测试版"
	button.pressed.connect(func():
		var saved := DisplayOptions.store_option("map", "foundry", not DisplayOptions.foundry)
		refresh.call()
		if not saved: button.tooltip_text = "场景选择尚未保存"
	)
	refresh.call()

func _add_fabric_switch() -> void:
	var button := _appearance_button("Outfit", 148, 30)
	var refresh := func():
		button.text = "白色衣装  ⇄" if DisplayOptions.pearl else "黑色衣装  ⇄"
		button.tooltip_text = "换成黑色" if DisplayOptions.pearl else "换成白色"
		character.material.set_shader_parameter("pearl", DisplayOptions.pearl)
		character.material.set_shader_parameter("outfit", DisplayOptions.fabric(Portrait.resource_path))
		$Menu/MapMarker.queue_redraw()
	button.pressed.connect(func():
		DisplayOptions.pearl = not DisplayOptions.pearl
		refresh.call()
		if not DisplayOptions.store_option("portrait","pearl",DisplayOptions.pearl):
			button.tooltip_text = "衣装选择尚未保存"
	)
	refresh.call()

func _add_compat_switch() -> void:
	var button := CheckButton.new()
	button.name = "PortraitCompat"
	button.position = Vector2(76,790)
	button.size = Vector2(240,50)
	button.text = "立绘兼容模式"
	button.add_theme_font_override("font",$Menu/Location.get_theme_font("font"))
	button.add_theme_font_size_override("font_size",19)
	button.add_theme_stylebox_override("normal",Finish.box(Color("#161d34"),Color("#444966"),12,4,5))
	button.button_pressed = DisplayOptions.portrait_compat
	button.toggled.connect(func(enabled: bool):
		DisplayOptions.portrait_compat = enabled
		if not DisplayOptions.store_option("portrait","compatibility",enabled):
			push_warning("Could not save portrait compatibility mode.")
	)
	$Menu.add_child(button)

func _open_audio(origin: Button) -> void:
	$Menu.hide()
	var menu := AudioMenu.new()
	menu.closed.connect(func(): $Menu.show(); origin.queue_redraw(); origin.grab_focus())
	add_child(menu)

func _open_saves() -> void:
	$Menu.hide()
	var menu := preload("res://factory/save_menu.gd").new()
	menu.closed.connect(func(): $Menu.show(); $Menu/Load.grab_focus())
	add_child(menu)
	if get_tree().has_meta(&"load_error"):
		menu.message.text = get_tree().get_meta(&"load_error")
		get_tree().remove_meta(&"load_error")

func _archive(tab: int, origin: Button) -> void:
	$Menu.hide()
	var menu := Archive.new()
	menu.view = tab
	menu.closed.connect(func(): $Menu.show(); origin.grab_focus())
	add_child(menu)

func _launch(scene: String) -> void:
	if scene == DebugScene and not BuildMode.allows_tools(): return
	if scene != DebugScene or Build.new().sensitivity_remaining() != 0:
		_open_abilities(scene)
	else:
		get_tree().change_scene_to_file(scene)

func _open_abilities(scene := "") -> void:
	$Menu.hide()
	var window := preload("res://factory/talent_menu.gd").new()
	window.launch_after_save = not scene.is_empty()
	var origin := abilities if scene.is_empty() else (debug_button if scene == DebugScene else start_button)
	var restore := func():
		$Menu.show()
		origin.grab_focus()
	window.closed.connect(restore)
	if not scene.is_empty():
		window.saved.connect(func():
			Alert.hardcore_requested = scene != DebugScene and hardcore.button_pressed
			window.closed.disconnect(restore)
			if scene != DebugScene and Archive.prepare(self,window.build,restore,_enter.bind(scene)): return
			_enter([],scene)
		)
	add_child(window)

func _enter(keys: Array, scene: String) -> void:
	# Defer the scene switch until the talent menu has finished closing.
	_start.call_deferred(keys,scene)

func _start(keys: Array, scene: String) -> void:
	var tree := get_tree()
	if keys: tree.set_meta(Archive.Pool.PENDING,keys)
	if tree.change_scene_to_file(scene) != OK:
		if keys: tree.remove_meta(Archive.Pool.PENDING)
		$Menu.show()
		start_button.grab_focus()

func _guide_link(caption: String, x: int, help: bool) -> void:
	var button := Button.new()
	button.name = "Help" if help else "Catalog"
	button.text = caption
	button.position = Vector2(x,672)
	button.size = Vector2(112,56)
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_font_override("font", $Menu/Location.get_theme_font("font"))
	button.add_theme_font_size_override("font_size", 22)
	_style_button(button, false)
	$Menu.add_child(button)
	button.draw.connect(func():
		var tint := Finish.Highlight
		if help:
			button.draw_arc(Vector2(25,28),11,0,TAU,40,tint,1.8,true)
			button.draw_string(button.get_theme_font("font"), Vector2(20,35), "?", HORIZONTAL_ALIGNMENT_CENTER,10,18,tint)
		else:
			for side in [-1,1]:
				var path := PackedVector2Array()
				for point in [Vector2(0,18),Vector2(5,16),Vector2(12,16),Vector2(12,33),Vector2(5,33),Vector2(0,35),Vector2(0,18)]:
					path.append(Vector2(25 + point.x * side,point.y+3))
				button.draw_polyline(path,tint,1.7,true)
	)
	button.pressed.connect(_open_guide.bind(button,help))

func _open_guide(origin: Button, help: bool) -> void:
	if not $Menu.visible: return
	var guide_script := load(GuidePath) as GDScript
	if not guide_script or not guide_script.can_instantiate():
		origin.grab_focus()
		return
	var guide = guide_script.new()
	guide.start_in_help = help
	$Menu.hide()
	guide.closed.connect(func(): $Menu.show(); origin.grab_focus())
	add_child(guide)

func _style_button(button: Button, primary: bool) -> void:
	Device.bind_menu_accept(button)
	var pad := 21 if primary or button.name == &"Load" else (15 if button.alignment == HORIZONTAL_ALIGNMENT_RIGHT else 7)
	Night.action(button, primary, pad)
	if button.name == &"Language":
		for state in ["normal","hover","pressed"]:
			button.get_theme_stylebox(state).content_margin_left = 30

func _layout_cover() -> void:
	# Keep the controls and their drawn details in the same coordinate space.
	var extra := size - CoverSize
	$Menu.position = (extra * Vector2(.30, .50)).round()
	var art_scale := minf(size.y / CoverSize.y, size.x / 1200.0) * .52
	character.scale = Vector2.ONE * art_scale
	var art_height := character.texture.get_height() * art_scale
	character.position = Vector2(size.x * .78, maxf(art_height * .5 + 7.0, size.y - art_height * .5))
	queue_redraw()

func _draw() -> void:
	# Crop only the sky. The dial ticks follow the circles in the sky texture.
	var cover := maxf(size.x / CoverSize.x, size.y / CoverSize.y)
	draw_set_transform((size - CoverSize * cover) * .5, 0, Vector2.ONE * cover)
	draw_texture(NightSky,Vector2.ZERO)
	var dust := RandomNumberGenerator.new()
	dust.seed = 23958
	for i in 245:
		var at := Vector2(dust.randf_range(0,1440),dust.randf_range(0,900))
		var opacity := dust.randf_range(.15,.8)
		if at.x < 670 and at.y > 219: opacity *= .24
		draw_circle(at,dust.randf_range(.45,1.45),Color("#eff1ff",opacity),true,-1,true)
	var origin := Vector2(1120,354)
	for i in 120:
		var d := Vector2.from_angle(i*TAU/120)
		draw_line(origin+d*369,origin+d*(389 if i%5==0 else 376),Color("#ebe5ff80"),1.4 if i%5==0 else 1.0,true)
	for i in 12:
		var d := Vector2.from_angle(i*TAU/12)
		Finish.spark(self,origin+d*416,12,Color("#fff2d9"))
	for at in [Vector2(687,168),Vector2(127,186),Vector2(768,585),Vector2(1355,683),Vector2(1321,57)]:
		Finish.spark(self,at,7,Color("#fff6db"))

func _draw_menu() -> void:
	var menu := $Menu as Control
	Finish.draw_key(menu, Vector2(89,55), 12, -.51, Night.Gold)
	Night.line(menu, Vector2(304,55), Vector2(664,55),Color("#c9bafb"))
	menu.draw_set_transform(Vector2(364,233), -.29, Vector2(1,.36))
	menu.draw_arc(Vector2.ZERO,325,0,TAU,150,Color("#ddd6ff40"),1.4,true)
	menu.draw_arc(Vector2.ZERO,338,3.4,5.7,90,Color("#ffe6af61"),2,true)
	menu.draw_set_transform(Vector2.ZERO)
	Finish.spark(menu,Vector2(589,131),24,Night.Gold)
	Finish.spark(menu,Vector2(616,106),9,Finish.Paper)
	Finish.spark(menu,Vector2(565,161),6,Finish.Paper)
	Night.wash(menu,Rect2(68,395,644,149),Color("#232845ee"),Color("#201e46ab"))
	Night.line(menu,Vector2(76,395),Vector2(712,395))
	Night.line(menu,Vector2(704,544),Vector2(68,544),Night.Violet)
	menu.draw_line(Vector2(92,486),Vector2(688,486),Color("#c9d4ff26"))
	for side in [-1,1]:
		Night.line(menu, Vector2(390+side*19,760),Vector2(390+side*318,760), Color("#aca7d792"))
	Finish.spark(menu, Vector2(390,760),9,Night.Gold)

func _add_comet() -> void:
	var comet := Node2D.new()
	$Menu.add_child(comet)
	comet.draw.connect(func():
		Finish.spark(comet, Vector2.ZERO, 8, Night.Gold)
		comet.draw_circle(Vector2.ZERO, 11, Color("#ffdea01c"), true,-1,true)
	)
	var move := func(t:float):
		if not comet.is_visible_in_tree(): return
		comet.position = Vector2(364,233) + (Vector2.from_angle(t)*Vector2(325,117)).rotated(-.29)
		comet.modulate.a = .32+.68*absf(cos(t*3))
	move.call(0.0)
	comet.create_tween().set_loops().tween_method(move,0.0,TAU,17.0)
