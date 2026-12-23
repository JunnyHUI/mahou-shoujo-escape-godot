extends Control

const Options := preload("res://factory/display_options.gd")
const Binding := preload("res://player/restraint.gd")
const Plain := preload("res://factory/art/beads.png")
const White := preload("res://factory/art/beads_white.png")
var toggle := Button.new()
var zoom := Button.new()
var picture := TextureRect.new()
var backing := ShaderMaterial.new()
const Motion := preload("res://factory/portrait_motion.gd")
var free_back: Motion
var hook_start := 0.0

func _is_hook() -> bool:
	return gear != null and gear.kind == Binding.Kind.ANAL_HOOK

func _show_free_back() -> void:
	if not free_back:
		free_back = Motion.new()
		picture.add_child(free_back)
	# Hold frame zero of the standard back portrait, clipped to the detail window.
	free_back.set_clip(preload("res://factory/art/qte/unbound_idle.res"),Options.fabric("res://factory/art/qte/unbound_atlas.png"))
	free_back.show()
	picture.texture = null
	_fit_strand()

var readout := Label.new()
var strand := preload("res://factory/bead_strand.gd").new()
var pulling := false
var closing := false
var linger := 0.0
var opened := true
var enlarged := false
var gear: Binding
var host: Control

func _ready() -> void:
	hide()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in [picture,readout,toggle,zoom]:
		add_child(child)
		child.mouse_filter = Control.MOUSE_FILTER_STOP
	backing.shader = preload("res://factory/bead_backing.gdshader")
	backing.set_shader_parameter("plate",preload("res://factory/art/bead_backing.png"))
	picture.material = backing
	picture.add_child(strand)
	picture.gui_input.connect(_grab)
	picture.resized.connect(_fit_strand)
	set_process(false)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	readout.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	readout.add_theme_font_size_override("font_size",15)
	toggle.pressed.connect(func(): opened = not opened; arrange())
	zoom.pressed.connect(func(): enlarged = not enlarged; arrange())
	for b in [zoom,toggle]:
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size",16)
	zoom.tooltip_text = "缩放特写"

func sync(body, portrait: Control) -> void:
	host = portrait
	var next: Binding = body.binding_at(Binding.BEADS)
	if not next and gear and gear.durability <= 0 and opened and visible:
		if not closing:
			closing = true
			linger = 1.0 if _is_hook() else .42
			if _is_hook(): _show_free_back()
			else: strand.target = 10
			readout.text = "耐久 0%"
			set_process(true)
			queue_redraw()
		return
	closing = false
	if free_back: free_back.hide()
	if next != gear:
		opened = true
		enlarged = false
		if next and next.kind == Binding.Kind.BEADS:
			strand.set_grade(next.level)
			strand.step_time = .18
			strand.reset(10 - next.bead_count())
	gear = next
	visible = gear != null and portrait.get_parent() == get_parent()
	if not visible:
		set_process(false)
		return
	strand.visible = not _is_hook()
	picture.clip_contents = _is_hook()
	picture.material = null if _is_hook() else backing
	if _is_hook():
		set_process(false)
		picture.texture = Options.fabric("res://factory/art/anal_hook.png")
		readout.text = "肛钩 · %d%%" % ceili(gear.durability)
		arrange()
		return
	strand.target = 10 - gear.bead_count()
	set_process(strand.progress != strand.target)
	picture.texture = White if Options.pearl else Plain
	(picture.material as ShaderMaterial).set_shader_parameter("pearl",Options.pearl)
	strand.pearl = Options.pearl
	strand.art = picture.texture
	readout.text = "%s · %d%%" % [gear.display_name,ceili(gear.durability)]
	arrange()

var pointer := -2
var cursor := Vector2.ZERO
var old_size := false
var old_open := true

func _grab(event: InputEvent) -> void:
	if not pulling or closing or not strand.guiding: return
	var touch := event is InputEventScreenTouch or event is InputEventScreenDrag
	var id: int = event.index if touch else -1
	if pointer!=-2 and pointer!=id: return
	if event is InputEventMouseButton and event.button_index!=MOUSE_BUTTON_LEFT: return
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if not event.pressed:
			pointer = -2
		elif _is_hook():
			pointer = id
			hook_start = event.position.y
		elif strand.handle(strand.target).distance_to((event.position-strand.position)/strand.scale)<maxf(64.,20./strand.scale.x):
			pointer = id
	elif not (event is InputEventMouseMotion or event is InputEventScreenDrag): return
	cursor = event.position if _is_hook() else (event.position-strand.position)/strand.scale
	picture.accept_event()

func show_pull(action) -> void:
	var active: bool = action.bead_steps>0 and gear!=null and action.target==gear and visible
	if active!=pulling:
		pulling = active
		pointer = -2
		strand.guiding = active
		strand.strain = 0.
		strand.queue_redraw()
		if active:
			old_size = enlarged
			old_open = opened
			opened = true
			enlarged = true
		elif not closing:
			enlarged = old_size
			opened = old_open
		toggle.disabled = active
		zoom.disabled = active
		arrange()
	if active and _is_hook() and not get_tree().paused:
		var tension := clampf((cursor.y-hook_start)/maxf(1.,picture.size.y*.2),0.,1.) if pointer!=-2 else -1.
		action.drag_bead(get_process_delta_time(),tension)
		strand.strain = action.bead_effort
	elif active and action.bead_chain>0:
		pointer = -2
		strand.guiding = false
		strand.step_time = action.bead_interval()
		strand.strain = action.progress
	elif active and not get_tree().paused and strand.target<10:
		var origin := strand.handle(strand.target)
		var dir := strand.handle(strand.target+1)-origin
		var tension := -1.
		if pointer!=-2:
			tension = ((cursor-origin).dot(dir.normalized())-10.)/minf(55.,dir.length()*.68)
		action.drag_bead(get_process_delta_time(),tension)
		strand.strain = action.bead_effort
		strand.queue_redraw()
	if gear and not closing:
		if not active:
			readout.text = "%s · %d%%" % [gear.display_name,ceili(gear.durability)]
			strand.step_time = .18
		elif action.bead_chain>0:
			readout.text = "失控中…"
		elif action.bead_margin()<0:
			readout.text = "还差 %d 点力量" % -action.bead_margin()
		elif _is_hook():
			readout.text = "按住图片向下拉"
		elif action.bead_risk():
			readout.text = "再拉一颗就会失控"
		else:
			readout.text = "按住拉环，沿箭头拖动" if pointer==-2 else "剩余 %d 颗" % gear.bead_count()
	queue_redraw()

func _fit_strand() -> void:
	if free_back and free_back.visible:
		# Mirror around the crop center without changing the shared portrait.
		var zoom_scale := minf(picture.size.x/1071.,picture.size.y/1262.)
		var basis := Transform2D(Vector2(-zoom_scale,0),Vector2(0,zoom_scale),Vector2.ZERO)
		basis.origin = picture.size*.5 - basis * Vector2(804,1350)
		free_back.transform = basis
	var factor := minf(picture.size.x/799.,picture.size.y/740.)
	strand.scale = Vector2.ONE * maxf(.001,factor)
	strand.position = (picture.size - Vector2(799,740)*factor)*.5

func _process(delta: float) -> void:
	if get_tree().paused: return
	var moving := false if _is_hook() else strand.advance(delta)
	if moving and (not closing or strand.progress < 10): return
	if closing:
		linger -= delta
		if linger > 0 and opened: return
		closing = false
		gear = null
		hide()
	set_process(false)

func arrange() -> void:
	if not visible or not host: return
	var w := maxf(128.0,host.size.x)
	if enlarged and opened: w = minf(w*1.7,host.size.y*.8)
	var h := w*.92 if opened else 0.0
	size = Vector2(w,h+76 if opened else 38)
	position = host.position + host.size - size - Vector2(0,4)
	toggle.text = "收起" if opened else ("肛钩特写" if _is_hook() else "拉珠特写")
	zoom.text = "−" if enlarged else "+"
	zoom.visible = opened
	readout.visible = opened
	picture.visible = opened
	toggle.position = Vector2(4,3)
	toggle.size = Vector2(w-52 if opened else w-8,32)
	zoom.position = Vector2(w-44,3)
	zoom.size = Vector2(40,32)
	picture.position = Vector2(4,37)
	picture.size = Vector2(w-8,h)
	_fit_strand()
	readout.position = Vector2(0,h+47)
	readout.size = Vector2(w,25)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#18192dfc"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("#a793c9"),false,1.0)
	if not gear or not opened: return
	if _is_hook() or (pulling and not closing):
		var rail := Rect2(8,size.y-34,size.x-16,6)
		draw_rect(rail,Color("#47405c"))
		rail.size.x *= strand.strain if pulling and not closing else gear.durability / 100.0
		draw_rect(rail,Color("#ffda9c"))
		return
	var step := (size.x-14)/10.0
	for i in 10:
		var rect := Rect2(8+i*step,size.y-34,step-2,6)
		draw_rect(rect,Color("#47405c"))
		rect.size.x *= clampf(gear.durability/10.0-i,0,1)
		draw_rect(rect,Color("#f9b4d4"))

