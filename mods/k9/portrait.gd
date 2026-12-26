extends Control

const Rules = preload("res://mods/k9/portrait_rules.gd")
const Style = preload("res://factory/interface_finish.gd")
const Night = preload("res://factory/night_ui.gd")

var actor
var panel
var ending
var directory := Rules.Root
var cache := {}
var last := {}
var selected := ""
var art := TextureRect.new()
var header := Label.new()
var status := Label.new()
var zoom := TextureRect.new()
var shade := ColorRect.new()
var magnifier := preload("res://mods/k9/portrait_zoom.gd").new()
var ticker := 0.0

func _ready() -> void:
	name = "K9Portrait"
	hide()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	theme = Style.make_theme(preload("res://factory/art/fonts/body.otf"),16)
	var matte := Panel.new()
	matte.add_theme_stylebox_override("panel",Style.box(Color("#101729"), Night.Rim,0,0,0))
	add_child(matte)
	matte.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for widget in [matte,header,art,status]:
		if widget != matte: add_child(widget)
		widget.mouse_filter = MOUSE_FILTER_IGNORE
	for title in [header,status]:
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.clip_text = true
	header.add_theme_color_override("font_color",Night.Gold)
	status.add_theme_color_override("font_color",Style.Paper)
	status.add_theme_constant_override("line_spacing",6)
	for image in [art,zoom]:
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.mouse_filter = MOUSE_FILTER_IGNORE
	shade.name = "K9Magnifier"
	shade.color = Color("#080e1aea")
	actor.get_parent().add_child(magnifier)
	magnifier.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.add_child(zoom)
	zoom.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,24)
	shade.gui_input.connect(_click)
	gui_input.connect(_click)
	visibility_changed.connect(_visibility)
	resized.connect(_layout)
	_layout()
	refresh()

func _layout() -> void:
	var footer := minf(size.y*0.32,144)
	header.size = Vector2(size.x,44)
	art.position = Vector2(6,44)
	art.size = Vector2(maxf(0,size.x-12),maxf(0,size.y-footer-44))
	status.position = Vector2(0,size.y-footer)
	status.size = Vector2(size.x,footer)
	queue_redraw()

func _draw() -> void:
	for y in [43.0,status.position.y]:
		draw_line(Vector2(14,y),Vector2(size.x-14,y),Night.Rim,1)

func _click(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		magnifier.visible = not magnifier.visible

func _visibility() -> void:
	if not is_visible_in_tree() and is_instance_valid(magnifier): magnifier.hide()

func _process(delta: float) -> void:
	ticker -= delta
	if ticker > 0: return
	ticker = 0.08
	refresh()

func _art_paths(state: Dictionary) -> Array:
	var paths: Array = state.paths.duplicate()
	var head := str(state.get("head", ""))
	if head != "" and not paths.is_empty(): paths.insert(paths.size() - 1, head)
	# Sit, crouch and prone keep their own filenames. Until those files exist, reuse the crawl picture.
	var pose := str(state.get("pose", ""))
	if pose != "kneel" and pose != "prone": return paths
	var extra: Array[String] = []
	for path in paths:
		var alias := _crawl_alias(str(path), pose)
		if alias != "" and not paths.has(alias) and not extra.has(alias): extra.append(alias)
	paths.append_array(extra)
	return paths

func _crawl_alias(path: String, pose: String) -> String:
	var prefix := pose + "_"
	if not path.begins_with(prefix): return ""
	return "crawl_" + path.substr(prefix.length())

func _wide(path: String) -> bool:
	return path.begins_with("crawl_") or path.begins_with("prone_")

func refresh() -> void:
	var state := Rules.resolve(actor,panel.portrait_facing == 2,ending.matches(actor.body))
	if last == state: return
	last = state
	selected = ""
	var texture: Texture2D
	if state:
		for path in _art_paths(state):
			if not cache.has(path):
				if cache.size() >= 8: cache.erase(cache.keys()[0])
				cache[path] = Rules.read_png(directory + path,_wide(path))
			texture = cache[path]
			if texture:
				selected = path
				break
	art.texture = texture
	zoom.texture = texture
	visible = texture != null
	if not visible: return
	header.text = "K9   /   %s   ·   %s" % [Rules.Poses[state.pose],"背面" if state.rear else "正面"]
	status.text = "前爪　%s\n后爪　%s\n尾部　%s\n口部　%s" % [state.fore,state.hind,state.tail,state.mouth]
	tooltip_text = "点击放大 · 再次点击或 Esc 收起"
	accessibility_name = header.text + " " + status.text

func _exit_tree() -> void:
	if is_instance_valid(magnifier) and not magnifier.is_queued_for_deletion(): magnifier.queue_free()
