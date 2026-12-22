extends Control

const Keys := preload("res://factory/key_bindings.gd")

const ActorMarker := preload("res://player/marker.gd")
const MapFloor := preload("res://search_floor.gd")
const Memory := preload("res://factory/explored_map.gd")
const Fog := preload("res://factory/map_visibility.gdshader")
const FontFace := preload("res://factory/art/fonts/body.otf")
const Gold := Color("#ffca77")
const Mint := Color("#70e2cf")
const Ink := Color("#121826")
const Paper := Color("#e2ecf6")
const MiniSize := Vector2(216, 148)
const Landmarks := preload("res://factory/map_landmarks.gd")
var landmarks: Landmarks
const Security := preload("res://factory/security.gd")
var security: Security
var _tracking_units := false
var _spots: Dictionary[Node2D, Vector2] = {}
const Night := preload("res://factory/night_ui.gd")
const Style := preload("res://factory/interface_finish.gd")
const MaxZoom := 3
const ZoomStep := 1.5
const LabelSize := 19
const BarHeight := 68.0

signal dismissed
signal expand_requested
var layout: Dictionary
var memory: Memory
var reveal_all := false
var compact := false
var player_point := Vector2.INF
var heading := 0.0
var posture := 0
var _body: ActorMarker.Actor.Body
var _extent := Rect2()
var _floors: Array[Rect2] = []
var _occupied: Array[Rect2] = []
var _geometry := Node2D.new()
var _marks := Node2D.new()
var _pressed := false
var _dragging := false
var _origin := Vector2.ZERO
var _pan_start := Vector2.ZERO
var _pan := Vector2.ZERO
var _zoom := 0
var _zoom_buttons: Array[Button] = []
var _locate: Button
var _target: Button
var _clear: Button
var _target_text := ""
var _travel := Vector2.ZERO
var _centered := Vector2.ZERO
const Device := preload("res://factory/input_device.gd")
var device: Device

func configure(plan: Dictionary, explored: Memory, debug: bool, mini: bool, input_device: Device, places: Landmarks) -> void:
	landmarks = places
	landmarks.changed.connect(_refresh_tracking)
	device = input_device
	device.changed.connect(_marks.queue_redraw)
	layout = plan
	memory = explored
	reveal_all = debug
	compact = mini
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "放大地图" if compact else "探索地图"
	if compact:
		size = MiniSize
		mouse_entered.connect(_marks.queue_redraw)
		mouse_exited.connect(_marks.queue_redraw)
	for f in layout.floors:
		var area := Rect2(f[0], f[1], f[2], f[3])
		_floors.append(area)
		_extent = _extent.merge(area) if _extent.has_area() else area
	if not debug:
		var mask := ShaderMaterial.new()
		mask.shader = Fog
		var bounds := _to_plan(memory.bounds)
		mask.set_shader_parameter("plan_bounds", Vector4(bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y))
		mask.set_shader_parameter("explored", memory.texture)
		_geometry.material = mask
	add_child(_geometry)
	_geometry.draw.connect(_paint_plan)
	add_child(_marks)
	_marks.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_marks.draw.connect(_paint_marks)
	resized.connect(_frame)
	if not compact:
		_make_zoom_controls()
		_locate = _map_button(self, "定位角色")
		_locate.pressed.connect(func(): _focus_point(player_point))
		_locate.draw.connect(_draw_locate)
		_target = _map_button(self, "定位标记")
		_target.pressed.connect(func(): _focus_point(landmarks.sites[landmarks.tracked]))
		_target.draw.connect(_draw_target)
		_clear = _map_button(self, "取消标记")
		_clear.text = "×"
		_clear.pressed.connect(func(): landmarks.toggle_tracking(landmarks.tracked))
		_refresh_tracking()

func _map_button(parent: Control, label: String) -> Button:
	var button := Button.new()
	parent.add_child(button)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", FontFace)
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_stylebox_override("normal", Style.box(Style.Ocean, Style.Edge, 4, 2))
	button.add_theme_stylebox_override("disabled", Style.box(Ink, Style.Rim, 4, 2))
	button.add_theme_stylebox_override("hover", Style.box(Style.Plate, Mint, 4, 2))
	button.add_theme_stylebox_override("pressed", Style.box(Style.Rim, Mint, 4, 2))
	button.accessibility_name = label
	return button

func _make_zoom_controls() -> void:
	var row := HBoxContainer.new()
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	row.offset_left = -224
	row.offset_right = -28
	row.offset_top = -58
	row.offset_bottom = -10
	row.add_theme_constant_override("separation", 8)
	for step in [-1,0,1]:
		var button := _map_button(row, ["缩小地图", "复位地图", "放大地图"][step+1])
		button.text = ["−","复位","+"][step+1]
		button.custom_minimum_size.x = 76 if step == 0 else 52
		if step == 0: button.add_theme_font_size_override("font_size", 19)
		button.pressed.connect(_zoom_button.bind(step))
		_zoom_buttons.append(button)

func _refresh_tracking() -> void:
	_marks.queue_redraw()
	if compact: return
	var site := landmarks.tracked
	_target.visible = site != null
	_clear.visible = _target.visible
	if site:
		_target_text = Landmarks.description(site)
		_target.accessibility_name = "定位" + _target_text
		_target.queue_redraw()

func _draw_locate() -> void:
	var center := Vector2(24, 24)
	_locate.draw_arc(center, 10, 0, TAU, 32, Gold, 2, true)
	_locate.draw_circle(center, 3.5, Gold)
	for axis in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		_locate.draw_line(center + axis * 8, center + axis * 14, Gold, 2, true)
	_locate.draw_string(FontFace, Vector2(44,31), "定位角色", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Paper)

func _draw_target() -> void:
	if not landmarks.tracked: return
	Landmarks.symbol(_target, Vector2(24,24), Landmarks.kind(landmarks.tracked), 1.35)
	_target.draw_string(FontFace, Vector2(46,31), _target_text, HORIZONTAL_ALIGNMENT_LEFT, _target.size.x - 60, 18, Mint)
	var at := Vector2(_target.size.x - 16, 24)
	_target.draw_polyline(PackedVector2Array([at+Vector2(-4,-6), at+Vector2(2,0), at+Vector2(-4,6)]), Mint, 2, true)

func _focus_point(point: Vector2) -> void:
	if _zoom == 0: _zoom_at(1, size * 0.5)
	_move_plan(size * 0.5 - _centered - point * _geometry.scale)

func _zoom_button(step: int) -> void:
	var anchor := _geometry.transform * player_point
	if not Rect2(Vector2.ZERO,size).grow(-BarHeight).has_point(anchor):
		anchor = size * 0.5
	_zoom_at(_zoom + step if step else 0, anchor)

func _zoom_at(level: int, anchor: Vector2) -> void:
	level = clampi(level, 0, MaxZoom)
	if level == _zoom: return
	# Keep the plan point under the cursor fixed until an edge reaches the viewport.
	var offset := anchor - size * 0.5
	_pan = offset - (offset - _pan) * pow(ZoomStep, level - _zoom)
	_zoom = level
	_frame()

func _to_plan(world: Rect2) -> Rect2:
	return Rect2((world.position - MapFloor.OFFSET) / MapFloor.PLAN_SCALE, world.size / MapFloor.PLAN_SCALE)

func follow(world: Vector2, angle: float, pose := 0, body: ActorMarker.Actor.Body = null) -> void:
	_body = body
	posture = pose
	var show_units := security != null and security.active(Security.Command.TRACKING)
	if show_units or _tracking_units: _marks.queue_redraw()
	_tracking_units = show_units
	var point := (world - MapFloor.OFFSET) / MapFloor.PLAN_SCALE
	if compact and player_point == point:
		if heading != angle:
			heading = angle
			_marks.queue_redraw()
		return
	player_point = point
	heading = angle
	if not compact:
		_pressed = false
		_spots.clear()
		_zoom = 0
		_pan = Vector2.ZERO
		if landmarks.tracked: _refresh_tracking()
	_frame()

func _frame() -> void:
	if player_point == Vector2.INF: return
	var scale_factor := 0.62
	var center := player_point
	if not compact:
		var area := _extent if reveal_all or _tracking_units else _to_plan(memory.explored_bounds).intersection(_extent)
		if not area.has_area(): area = Rect2(player_point, Vector2.ONE)
		area = area.expand(player_point).grow(16)
		center = area.get_center()
		var available := size - Vector2(196, 2 * BarHeight + 56)
		scale_factor = minf(4.5, minf(available.x / area.size.x, available.y / area.size.y)) * pow(ZoomStep, _zoom)
		_travel = ((area.size * scale_factor - available) * 0.5).max(Vector2.ZERO)
		_zoom_buttons[0].disabled = _zoom == 0
		_zoom_buttons[1].disabled = _zoom == 0
		_zoom_buttons[2].disabled = _zoom == MaxZoom
		var y := size.y - BarHeight + 10
		_locate.position = Vector2(20, y)
		_locate.size = Vector2(132, 48)
		_target.size = Vector2(clampf(size.x - 740, 200, 286), 48)
		_target.position = Vector2(roundf((size.x - _target.size.x - 54) * 0.5), y)
		_clear.position = _target.position + Vector2(_target.size.x + 6, 0)
		_clear.size = Vector2(48, 48)
	if not compact and not is_equal_approx(_geometry.scale.x, scale_factor):
		_geometry.queue_redraw()
	_geometry.scale = Vector2.ONE * scale_factor
	_centered = size * 0.5 - center * scale_factor
	_move_plan(_pan)

func _move_plan(offset: Vector2) -> void:
	_pan = offset.clamp(-_travel, _travel)
	_geometry.position = _centered + _pan
	_marks.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _pressed and not compact:
		var delta: Vector2 = event.position - _origin
		if _dragging or delta.length_squared() > 64:
			_dragging = true
			_move_plan(_pan_start + delta)
		accept_event()
		return
	if not event is InputEventMouseButton: return
	if not compact and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed and not _pressed:
			_zoom_at(_zoom + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1), event.position)
		accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT: return
	accept_event()
	if event.pressed:
		_pressed = true
		_dragging = false
		_origin = event.position
		_pan_start = _pan
		return
	var clicked: bool = _pressed and not _dragging and not event.canceled and Rect2(Vector2.ZERO, size).has_point(event.position)
	_pressed = false
	if not clicked: return
	if compact:
		expand_requested.emit()
		return
	var site := _site_at(event.position, 21.0 if device.using_touch else 13.0)
	if site:
		landmarks.toggle_tracking(site)
	else:
		dismissed.emit()

func _input(event: InputEvent) -> void:
	if compact or not visible: return
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and not event.echo and Keys.matches(event, &"map")):
		get_viewport().set_input_as_handled()
		dismissed.emit()

func _draw() -> void:
	Night.wash(self, Rect2(Vector2.ZERO, size),Color("#1c2040f1") if compact else Color("#191e3d"),Ink,true)
	var step := 18 if compact else 40
	for x in range(0, int(size.x), step):
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color("#829bc311"))
	for y in range(0, int(size.y), step):
		draw_line(Vector2(0, y), Vector2(size.x, y), Color("#829bc311"))

func _draw_legend() -> void:
	var title := "工厂平面图" if reveal_all else "探索地图"
	var y := size.y - BarHeight
	for edge in [0.0, y]:
		Night.wash(_marks,Rect2(0,edge,size.x,BarHeight),Color("#242847"),Night.Ink)
	for at in [BarHeight, y]:
		_marks.draw_line(Vector2(0,at),Vector2(size.x,at),Style.Rim)
	Night.orbit(_marks,Vector2(36,34),21,Night.Violet)
	Style.spark(_marks, Vector2(36,34), 13, Night.Gold)
	_marks.draw_string(FontFace, Vector2(73,44), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Paper)
	var width := 0.0
	for label in Landmarks.Titles:
		width += 30 + label.length() * 18
	var gap := minf(32, (size.x - 448 - width) / (Landmarks.Titles.size() - 1))
	var x := (size.x - width - gap * (Landmarks.Titles.size() - 1)) * .5 + 12
	for i in Landmarks.Titles.size():
		Landmarks.symbol(_marks, Vector2(x,34), i, 1.35)
		_marks.draw_string(FontFace,Vector2(x+17,41),Landmarks.Titles[i],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Style.Print)
		x += 30 + Landmarks.Titles[i].length() * 18 + gap
	var close := "点空白处收起" if device.using_touch else "收起　%s / Esc" % Keys.label(&"map")
	_marks.draw_string(FontFace, Vector2(size.x - 270, 42), close, HORIZONTAL_ALIGNMENT_RIGHT, 240, 19, Style.Print)
	_marks.draw_colored_polygon(PackedVector2Array([Vector2(182,y+22),Vector2(193,y+42),Vector2(182,y+38),Vector2(171,y+42)]),Gold)
	_marks.draw_string(FontFace, Vector2(203,y+41), "朝向", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Style.Print)
	_marks.draw_rect(Rect2(258,y+31,24,6),Gold)
	_marks.draw_string(FontFace, Vector2(293,y+41), "门", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Style.Print)
	if not landmarks.tracked and not _spots.is_empty():
		_marks.draw_string(FontFace, Vector2(0,y+41), "点图标标记地点", HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, Style.Quiet)
	var hint := "拖动查看" if _zoom else ("" if device.using_touch else "滚轮缩放")
	if landmarks.tracked and size.x < 1140: return
	_marks.draw_string(FontFace, Vector2(size.x-410,y+41), hint, HORIZONTAL_ALIGNMENT_RIGHT, 166, 18, Style.Quiet)

# Zoom changes stroke widths. Panning only moves the cached plan.
func _paint_plan() -> void:
	var scale_factor := _geometry.scale.x
	var wall_width := 3.0 if compact else clampf(1.9 * scale_factor, 1.6, 4.0) / scale_factor
	var door_width := 5.0 if compact else clampf(4.0 * scale_factor, 4.0, 8.0) / scale_factor
	for f in layout.floors:
		var fill := Color("#354655") if f[4] == "环廊" else Color("#435b67")
		_geometry.draw_rect(Rect2(f[0], f[1], f[2], f[3]), fill)
	for wall in layout.walls:
		_geometry.draw_line(Vector2(wall[0], wall[1]), Vector2(wall[2], wall[3]), Color("#a2b9c5"), wall_width)
	for door in layout.doors:
		var p := Vector2(door[0], door[1])
		var axis := Vector2.DOWN if door[2] else Vector2.RIGHT
		_geometry.draw_line(p - axis * 10, p + axis * 10, Gold, door_width)

func _known(point: Vector2) -> bool:
	return reveal_all or memory.knows(MapFloor.world(point.x, point.y))

func _room_label(label: String, point: Vector2, room_size: Vector2, player: Vector2) -> void:
	var center := _geometry.transform * point
	var at := center
	var points := clampi(floori((room_size.x - 6) / label.length()), 16, LabelSize)
	var translated := tr(label)
	var width := FontFace.get_string_size(translated, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
	var half := Vector2(width * .5 + 5, 14)
	# Small edge rooms need an outside label to keep the door and walls legible.
	if room_size.x < half.x * 2 or room_size.y < half.y * 2:
		var relative := (point - _extent.get_center()) / _extent.size
		if layout.get("branches",{}).has(label):
			var path: Array = layout.branches[label]
			var outward := signf(point.y-path.back().y)
			var first: Vector2 = path[1]-path[0]
			if first.y*outward>0:
				at.x -= signf(path[2].x-path[1].x)*(room_size.x*.5+half.x+6)
			else:
				at.y += outward*(room_size.y*.5+half.y+6)
		elif layout.has("exit_direction") and label=="基地大门":
			at += layout.exit_direction*(room_size*.5+half+Vector2.ONE*6)
		elif absf(relative.y) > .35:
			at.y += signf(relative.y) * (room_size.y * .5 + half.y + 6)
		elif absf(relative.x) > .42:
			at.x += signf(relative.x) * (room_size.x * .5 + half.x + 6)
	if absf(at.x-player.x) < half.x + 40 and absf(at.y-player.y) < half.y + 40:
		at.x = center.x
		var direction := 1 if at.y > player.y else -1
		if player.y < BarHeight + 74: direction = 1
		elif player.y > size.y - BarHeight - 74: direction = -1
		at.y = player.y + direction * (half.y + 40)
	if at.x < half.x or at.x > size.x - half.x or at.y < BarHeight+half.y or at.y > size.y-BarHeight-half.y:
		return
	_occupied.append(Rect2(at - half, half * 2))
	var baseline := (at + Vector2(-width * .5, points * .36)).round()
	_marks.draw_string_outline(FontFace, baseline, translated, HORIZONTAL_ALIGNMENT_LEFT, -1, points, 5, Ink)
	_marks.draw_string(FontFace, baseline, translated, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Paper)

func _site_at(at: Vector2, radius: float) -> Node2D:
	if not compact and (at.y < BarHeight or at.y >= size.y - BarHeight): return null
	var best: Node2D
	var distance := radius * radius
	for site in _spots:
		var d := _spots[site].distance_squared_to(at)
		if d <= distance and is_instance_valid(site):
			distance = d
			best = site
	return best

func _get_tooltip(at: Vector2) -> String:
	var site := _site_at(at, 10)
	return Landmarks.description(site) if site else ""

func _available(at: Vector2, radius: float) -> bool:
	var box := Rect2(at, Vector2.ZERO).grow(radius)
	for other in _occupied:
		if box.intersects(other): return false
	return true

func _place_symbol(origin: Vector2, bounds: Rect2, radius: float) -> Vector2:
	var point := origin.clamp(bounds.position, bounds.end)
	if _available(point, radius): return point
	# Prefer a nearby floor tile to moving the icon into the void across a wall.
	var fallback := Vector2.INF
	for step in [radius, radius * 2, radius * 3, radius * 4]:
		for direction in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT,
				Vector2(-1,-1), Vector2(1,-1), Vector2(-1,1), Vector2(1,1)]:
			var candidate: Vector2 = point + direction * step
			if not bounds.has_point(candidate) or not _available(candidate, radius): continue
			if fallback == Vector2.INF: fallback = candidate
			var local := _geometry.to_local(_marks.to_global(candidate))
			for floor_rect in _floors:
				if floor_rect.has_point(local): return candidate
		if fallback != Vector2.INF and step >= radius * 3: break
	return fallback

# Intersect the bearing with the inset map edge. The small expand control owns its corner.
func _bearing_point(area: Rect2, direction: Vector2) -> Vector2:
	var inset := 18.0 if compact else 26.0
	var half := area.size * 0.5 - Vector2.ONE * inset
	var ray := direction / half
	var offset := direction / maxf(absf(ray.x), absf(ray.y))
	if compact and offset.x > half.x - 26 and offset.y > half.y - 24:
		offset *= maxf((half.x - 26) / offset.x, (half.y - 24) / offset.y)
	return area.get_center() + offset

func _draw_tracking(at: Vector2, bearing: Vector2) -> void:
	var radius := 9.0 if compact else 11.0
	_marks.draw_arc(at, radius, 0, TAU, 40, Ink, 4, true)
	_marks.draw_arc(at, radius, 0, TAU, 40, Mint, 2, true)
	if bearing.is_zero_approx(): return
	var center := at + bearing * (radius + 2)
	var side := bearing.orthogonal() * (5 if compact else 7)
	var chevron := PackedVector2Array([center + side, center + bearing * (4 if compact else 6), center - side])
	_marks.draw_polyline(chevron, Ink, 5, true)
	_marks.draw_polyline(chevron, Mint, 2.5, true)

func _paint_landmarks(t: Transform2D, player: Vector2) -> void:
	_spots.clear()
	var area := Rect2(Vector2.ZERO, size)
	if compact:
		_occupied.append(Rect2(size - Vector2(28,26), Vector2(28,26)))
	else:
		area = area.grow_individual(0,-BarHeight,0,-BarHeight)
	var radius := 8.0 if compact else 10.0
	var bounds := area.grow(-radius - 2)
	_occupied.append(Rect2(player, Vector2.ZERO).grow(11 if compact else 26))
	if not compact:
		_occupied.append(Rect2(player + Vector2.UP.rotated(heading)*29, Vector2.ZERO).grow(10))
	var length := 10 * _geometry.scale.x
	for door in layout.doors:
		var at := t * Vector2(door[0],door[1])
		if not area.has_point(at): continue
		var half := Vector2(3,length) if door[2] else Vector2(length,3)
		_occupied.append(Rect2(at-half,half*2))
	# In view, keep the same placement order so selecting a crowded icon never moves it.
	var tracked := landmarks.tracked
	var bearing := Vector2.ZERO
	if tracked:
		var origin := t * landmarks.sites[tracked]
		if not area.has_point(origin):
			bearing = area.get_center().direction_to(origin)
			var edge := _bearing_point(area, bearing)
			_spots[tracked] = edge
			_occupied.append(Rect2(edge, Vector2.ZERO).grow(radius + 5))
	for site in landmarks.sites:
		var origin := t * landmarks.sites[site]
		if not area.has_point(origin) or Landmarks.kind(site) == Landmarks.Kind.NONE: continue
		var at := _place_symbol(origin, bounds, radius)
		if at == Vector2.INF:
			if site != tracked: continue
			at = origin.clamp(bounds.position, bounds.end)
		_spots[site] = at
		_occupied.append(Rect2(at, Vector2.ZERO).grow(radius))
		if at.distance_to(origin) > radius + 3:
			_marks.draw_line(origin,at,Style.Quiet,1.2,true)
			_marks.draw_circle(origin,1.7,Paper)
	for site in _spots:
		Landmarks.symbol(_marks, _spots[site], Landmarks.kind(site), .88 if compact else 1.1)
	if tracked and _spots.has(tracked):
		_draw_tracking(_spots[tracked], bearing)

func _paint_units(t: Transform2D) -> void:
	var radius := 3.5 if compact else 6.0
	for unit in security.encounter.enemies:
		if unit.health <= 0 or unit.is_queued_for_deletion(): continue
		var at: Vector2 = t * ((unit.global_position - MapFloor.OFFSET) / MapFloor.PLAN_SCALE)
		if not Rect2(Vector2.ZERO,size).grow(-radius).has_point(at): continue
		if not compact and (at.y < BarHeight or at.y > size.y - BarHeight): continue
		_marks.draw_circle(at,radius+2,Ink)
		if unit.kind == Security.Patrol.Kind.DRONE:
			_marks.draw_circle(at,radius,Color("#ff887c"))
		elif unit.kind == Security.Patrol.Kind.TURRET:
			_marks.draw_colored_polygon(PackedVector2Array([at+Vector2.UP*radius,at+Vector2.ONE*radius,at+Vector2(-radius,radius)]),Color("#ffc65a"))
		else:
			_marks.draw_rect(Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),Color("#df9eff"))
	if compact:
		_marks.draw_rect(Rect2(4,4,52,20),Ink)
		_marks.draw_string(FontFace,Vector2(9,20),tr("%d 秒") % ceili(security.remaining),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Mint)
	else:
		_marks.draw_rect(Rect2(12,BarHeight+6,380,34),Ink)
		_marks.draw_circle(Vector2(30,BarHeight+23),5,Color("#ff887c"))
		_marks.draw_rect(Rect2(119,BarHeight+18,10,10),Color("#df9eff"))
		_marks.draw_string(FontFace,Vector2(43,BarHeight+29),"无人机",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Paper)
		_marks.draw_string(FontFace,Vector2(137,BarHeight+29),"拘束盒",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Paper)
		var top := Vector2(221,BarHeight+17)
		_marks.draw_colored_polygon(PackedVector2Array([top,top+Vector2(6,11),top+Vector2(-6,11)]),Color("#ffc65a"))
		_marks.draw_string(FontFace,Vector2(235,BarHeight+29),"炮台",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Paper)
		_marks.draw_string(FontFace,Vector2(306,BarHeight+29),tr("%d 秒") % ceili(security.remaining),HORIZONTAL_ALIGNMENT_LEFT,-1,17,Mint)

func _paint_marks() -> void:
	if player_point == Vector2.INF: return
	var t := _geometry.transform
	var p := t * player_point
	_occupied.clear()
	if not compact:
		var labeled := {}
		for f in layout.floors:
			var room: String = f[4]
			if room == "环廊" or labeled.has(room): continue
			var center := Vector2(f[0] + f[2] * 0.5, f[1] + f[3] * 0.5)
			if not _known(center): continue
			labeled[room] = true
			var label: String = {"东侧出口":"东侧大门","出口":"基地大门"}.get(room,room)
			_room_label(label, center, Vector2(f[2],f[3]) * _geometry.scale, p)
	else:
		var hover := get_viewport().gui_get_hovered_control() == self
		_marks.draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Mint if hover else Color("#687893"), false, 2)
		for corner in [Vector2(1,1), Vector2(-1,1), Vector2(1,-1), Vector2(-1,-1)]:
			var origin: Vector2 = size * 0.5 - (size * 0.5 - Vector2.ONE) * corner
			_marks.draw_polyline(PackedVector2Array([origin + Vector2(10 * corner.x,0), origin, origin + Vector2(0,10 * corner.y)]), Mint, 2)
		_marks.draw_rect(Rect2(size.x - 26, size.y - 24, 21, 19), Ink)
		_marks.draw_string(FontFace, size - Vector2(63, 9), "＋" if device.using_touch else Keys.label(&"map"), HORIZONTAL_ALIGNMENT_RIGHT, 54, 16, Paper)
	_paint_landmarks(t,p)
	if _tracking_units: _paint_units(t)
	var arrow := PackedVector2Array([Vector2(0,-9), Vector2(6,6), Vector2(0,3), Vector2(-6,6)])
	if compact:
		_marks.draw_circle(p, 10, Color("#121826de"))
		_marks.draw_colored_polygon(Transform2D(heading, p) * arrow, Gold)
		return
	_marks.draw_circle(p, 24, Ink, true, -1, true)
	_marks.draw_arc(p, 23, 0, TAU, 64, Gold, 2, true)
	var tip := p + Vector2.UP.rotated(heading) * 29
	_marks.draw_colored_polygon(Transform2D(heading, tip).scaled_local(Vector2.ONE * 1.35) * arrow, Ink)
	_marks.draw_colored_polygon(Transform2D(heading, tip) * arrow, Gold)
	ActorMarker.draw_actor(_marks, posture, heading, p.round(), 1.0, 0, _body)
	_marks.draw_set_transform_matrix(Transform2D.IDENTITY)
	_draw_legend()
