extends Control

# One camera, sampled before the HUD so both trials keep the world's visibility mask.
const INK := Color("#101624")
const EDGE := Color("#586686")
const MINT := Color("#8ff2dc")
var world_copy: BackBufferCopy
var screen := ColorRect.new()

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	screen.mouse_filter = MOUSE_FILTER_IGNORE
	screen.material = ShaderMaterial.new()
	screen.material.shader = preload("res://factory/hook_monitor.gdshader")
	add_child(screen)
	screen.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)

func watch(hud: Control) -> void:
	if world_copy: return
	world_copy = BackBufferCopy.new()
	world_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	hud.get_parent().add_child(world_copy)
	hud.get_parent().move_child(world_copy, 0)

func stop() -> void:
	if not is_instance_valid(world_copy): return
	world_copy.hide()
	world_copy.queue_free()
	world_copy = null

func fit(hud: Control, bounds: Vector2) -> void:
	var top: float = hud.console.map_header.size.y
	var dock: Control = hud.console.dock
	var area := Vector2(dock.size.x, dock.position.y - top)
	if area.x <= 0 or area.y <= 0: return
	var span := area / hud.size
	screen.material.set_shader_parameter(&"region",Vector4(0,top / hud.size.y,span.x,span.y))
	size = (area * minf(bounds.x / area.x, bounds.y / area.y)).round()

func _draw() -> void:
	var frame := Rect2(Vector2.ZERO,size)
	draw_rect(frame.grow(4), INK)
	draw_rect(frame.grow(2), EDGE, false, 1)
	for corner in [-Vector2(3,3), size+Vector2(3,3)]:
		var d := 1 if corner.x < 0 else -1
		draw_line(corner, corner+Vector2(14*d,0), MINT, 2)
		draw_line(corner, corner+Vector2(0,14*d), MINT, 2)

static func draw_bay(field: Control, area: Rect2, top: float, bottom: float) -> void:
	var left := area.position.x
	var width := area.size.x
	field.draw_rect(area, INK)
	var count := maxi(5, roundi(width / 212.0))
	var panel_w := width / count
	for i in count:
		var panel := Rect2(left + i * panel_w + 1, top, panel_w - 2, bottom - top)
		field.draw_rect(panel, Color("#24344b") if i % 2 == 0 else Color("#223147"))
		field.draw_rect(panel.grow(-6), Color("#354961"), false, 1)
		field.draw_rect(panel.grow(-8), Color("#1a293d"), false, 1)
		var cx := panel.get_center().x
		for j in 5:
			var y := bottom - 66 + 6*j
			field.draw_rect(Rect2(cx-29,y,58,3), INK)
			field.draw_rect(Rect2(cx-29,y+3,58,1), Color("#40516a"))
		# Baked into the stationary wall, behind the pin and the moving figure.
		if i % 2 == 0 and cx > left + 245 and cx < area.end.x - 245:
			for step in 28:
				var t := step / 28.0
				var w := 82 + 115*t
				field.draw_rect(Rect2(cx-w/2,top+26+step*7,w,7),Color(0.46,0.84,1.0,0.11*(1-t)*(1-t)))
			field.draw_rect(Rect2(cx-49,top+14,98,13),INK)
			field.draw_rect(Rect2(cx-41,top+18,82,5),Color("#68a5b5"))
			field.draw_rect(Rect2(cx-39,top+19,78,3),Color("#c3f5fc"))
		for y in [top+14,bottom - 14]:
			for edge in [panel.position.x+13, panel.end.x-13]:
				field.draw_circle(Vector2(edge,y), 3, INK)
				field.draw_line(Vector2(edge-2,y), Vector2(edge+2,y), EDGE)
	var rail := bottom - 105
	field.draw_rect(Rect2(left,rail-6,width,34),Color("#172438"))
	field.draw_rect(Rect2(left,rail,width,16),Color("#315763"))
	field.draw_rect(Rect2(left,rail,width,2),Color("#52828c"))
	field.draw_rect(Rect2(left,rail+20,width,2),Color("#376371"))
	for i in count:
		var seam := left + panel_w * i
		field.draw_rect(Rect2(seam,rail,3,16),INK)
		for j in 3:
			var at := Vector2(seam+16+j*11,rail+13)
			field.draw_line(at,at+Vector2(6,-10),Color("#8ba8a5"),4,true)
	field.draw_rect(Rect2(left,bottom-12,width,12), Color("#121e2f"))
	for i in ceili(width / 40.0):
		var tick := 14 if i % 5 == 0 else 6
		var at := Vector2(left+i*40, top)
		field.draw_line(at, at+Vector2.DOWN*tick, EDGE, 2)

static func draw_rails(field: Control, area: Rect2, top: float, bottom: float) -> void:
	var left := area.position.x
	var width := area.size.x
	field.draw_rect(Rect2(area.position,Vector2(width,top-area.position.y)), Color("#182538"))
	field.draw_line(Vector2(left,top),Vector2(area.end.x,top),EDGE)
	field.draw_rect(Rect2(left,bottom,width,area.end.y-bottom),Color("#141e2f"))
	field.draw_line(Vector2(left,bottom),Vector2(area.end.x,bottom), EDGE)
