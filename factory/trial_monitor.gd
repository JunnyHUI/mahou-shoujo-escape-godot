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
		field.draw_rect(panel, Color("#25334a") if i % 2 == 0 else Color("#223046"))
		field.draw_rect(panel.grow(-6), Color("#34445c"), false, 1)
		for y in [top+14,bottom - 14]:
			for edge in [panel.position.x+13, panel.end.x-13]:
				field.draw_circle(Vector2(edge,y), 3, INK)
				field.draw_line(Vector2(edge-2,y), Vector2(edge+2,y), EDGE)
	field.draw_rect(Rect2(left, bottom - 126, width, 16), Color("#38606b"))
	field.draw_rect(Rect2(left, bottom - 106, width, 2), Color("#38606b"))
	for i in ceili(width / 40.0):
		var tick := 14 if i % 5 == 0 else 6
		var at := Vector2(left+i*40, top)
		field.draw_line(at, at+Vector2.DOWN*tick, EDGE, 2)
	field.draw_rect(Rect2(area.position,Vector2(width,top-area.position.y)), Color("#182538"))
	field.draw_rect(Rect2(left,bottom,width,area.end.y-bottom),Color("#141e2f"))
	field.draw_line(Vector2(left,bottom),Vector2(area.end.x,bottom), EDGE)
