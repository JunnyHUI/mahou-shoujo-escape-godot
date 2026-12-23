extends Control

const Item := preload("res://items/item.gd")
const FlightTime := 0.38
const PulseTime := 0.32
const Style := preload("res://factory/interface_finish.gd")

class Pickup:
	var icon: Texture2D
	var tint: Color
	var start: Vector2
	var slot: Control
	var anchor: Control
	var age := 0.0

	func point(t: float, end: Vector2) -> Vector2:
		return start.lerp(end, smoothstep(0.0, 1.0, t)) + Vector2.UP * sin(PI*t) * 38.0

var pickups: Array[Pickup] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	set_process(false)

func picked(thing: Item, start: Vector2, slot: Control, anchor: Control) -> void:
	var cue := Pickup.new()
	var face := Style.stack_face(thing)
	cue.icon = face.icon
	cue.tint = Style.QualityEdge[face.rarity]
	cue.start = get_global_transform().affine_inverse() * start
	cue.slot = slot
	cue.anchor = anchor
	pickups.append(cue)
	show()
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	for i in range(pickups.size()-1,-1,-1):
		var cue := pickups[i]
		cue.age += delta
		if cue.age >= FlightTime + PulseTime or not is_instance_valid(cue.slot):
			pickups.remove_at(i)
	if pickups.is_empty():
		set_process(false)
		hide()
	queue_redraw()

func _draw() -> void:
	var local := get_global_transform().affine_inverse()
	for cue in pickups:
		if not is_instance_valid(cue.slot) or not cue.slot.is_visible_in_tree(): continue
		var box := local * cue.slot.get_global_rect()
		var end := box.get_center()
		var t := clampf(cue.age / FlightTime, 0, 1)
		if t < 1.0:
			end = local * cue.anchor.get_global_rect().get_center()
			var tail := cue.point(maxf(0,t-.21),end)
			for i in range(5,0,-1):
				var past := t - i * 0.035
				if past > 0:
					var head := cue.point(past,end)
					draw_line(tail,head,Color(cue.tint,.60-i*.10),6-i,true)
					tail = head
			var p := cue.point(t,end)
			draw_line(tail,p,Color(cue.tint,.65),6,true)
			var radius := lerpf(17,10,t)+4*sin(PI*t)
			draw_circle(p,radius+3,Color("#181d36e8"),true,-1,true)
			draw_circle(p,radius+3,Color(cue.tint,0.78),false,1.5,true)
			if cue.icon:
				draw_texture_rect(cue.icon,Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2),false)
		else:
			var fade := smoothstep(0.0,PulseTime,cue.age-FlightTime)
			draw_rect(box.grow(-2),Color(cue.tint,0.22*(1.0-fade)))
			for side in [-1,1]:
				var point := end + Vector2(side*(box.size.x*.5-7),-box.size.y*(.12+.3*fade))
				Style.spark(self,point,7*(1-fade),Color(cue.tint,1-fade))
			for axis in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
				var corner: Vector2 = end + axis * (box.size*0.5 + Vector2.ONE * (4.0-6.0*fade))
				draw_polyline(PackedVector2Array([corner-Vector2(9*axis.x,0),corner,corner-Vector2(0,9*axis.y)]),Color(cue.tint,1.0-fade),2.0,true)
