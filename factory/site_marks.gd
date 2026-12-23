extends RefCounted

# In the field strip, repeated bands use a common silhouette and move the binding
# to the actual contact. Coordinates below are in a 32 x 32 icon frame.
const Gear := preload("res://factory/gear_marks.gd")
const Binding := Gear.Binding
const Arm := [4,5, 7,3, 13,3, 15,8, 15,17, 23,10, 26,9, 30,14, 28,18, 16,28, 10,28, 7,25]
const Hand := [10,28, 3,16, 4,13, 7,14, 10,18, 9,6, 12,5, 14,12, 14,3, 17,3, 18,12, 20,4, 23,5, 22,13, 25,8, 28,9, 26,21, 22,28]
const Leg := [4,3, 22,7, 26,10, 24,22, 29,26, 29,29, 17,29, 16,15, 5,13, 3,10]
const Foot := [7,3, 16,3, 16,10, 22,19, 30,23, 29,27, 19,28, 4,21, 4,17, 7,12]
const Torso := [11,3, 19,3, 21,7, 29,10, 28,17, 24,16, 23,25, 25,29, 7,29, 9,25, 8,16, 4,17, 3,10, 10,7]
const Bands := {
	&"nipples":[Torso,6,16,26,16], &"nipples_outer":[Torso,6,16,26,16],
	&"mid_upper_arm":[Arm,4,10,15,7], &"above_elbow":[Arm,6,19,16,17],
	&"below_elbow":[Arm,13,18,20,26], &"mid_forearm":[Arm,19,13,26,21],
	&"wrist":[Arm,23,9,30,17], &"palm":[Hand,8,21,26,19], &"fingers":[Hand,8,10,28,10],
	&"thigh_root":[Leg,9,3,6,14], &"mid_thigh":[Leg,16,4,13,15], &"above_knee":[Leg,22,6,19,16],
	&"below_knee":[Leg,15,15,26,15], &"mid_calf":[Leg,15,20,25,20],
	&"ankle":[Foot,5,11,18,11], &"sole":[Foot,12,26,20,16], &"toes":[Foot,22,28,25,20],
}
const Sides := {&"shoulder_left":-1, &"shoulder_right":1, &"tape_left":-1, &"tape_right":1}

static func draw(c: Control, slot: StringName, item: Binding, at: Vector2, edge: float, hue: Color, prayer: bool) -> void:
	var mark: Gear.Mark = Gear.ByKind[item.kind]
	c.draw_set_transform(at - Vector2.ONE*edge*.5, 0, Vector2.ONE * edge/32.0)
	var small_cuff := mark == Gear.Mark.CUFFS and slot in [&"fingers",&"toes"]
	if small_cuff or (Bands.has(slot) and mark in [Gear.Mark.BELT, Gear.Mark.STRAP, Gear.Mark.ROPE]):
		_draw_band(c,Bands[slot],mark,hue)
	else:
		c.draw_texture_rect(Gear.texture(mark),Rect2(0,0,32,32),false)
		if Sides.has(slot):
			var dir: int = Sides[slot]
			var x := 16 + 17 * dir
			c.draw_colored_polygon(PackedVector2Array([Vector2(x,19),Vector2(x+dir*5,24),Vector2(x,29)]),hue)
		elif slot in [Binding.SUIT_BACK,Binding.CHASTITY_BACK,&"anus",&"anus_inner"]:
			c.draw_texture_rect(Gear.texture(Gear.Mark.TURN),Rect2(-11,16,16,16),false,hue)
		elif slot in Binding.EGG_SLOTS:
			var count := Binding.EGG_SLOTS.find(slot) + 1
			for i in count:
				c.draw_circle(Vector2(-3,16+(2*i-count+1)*3.5),2,hue,true,-1,true)
		elif slot in [&"armbinder_upper_band",&"armbinder_wrist_band"]:
			var y := 5 if (slot == Binding.JACKET_UPPER) != prayer else 27
			c.draw_line(Vector2(8,y+1),Vector2(23,y-2),hue,3,true)
	c.draw_set_transform(Vector2.ZERO)

static func _draw_band(c: Control, site: Array, mark: Gear.Mark, hue: Color) -> void:
	var shape := PackedVector2Array()
	var coords: Array = site[0]
	for i in range(0,coords.size(),2):
		shape.append(Vector2(coords[i],coords[i+1]))
	c.draw_colored_polygon(shape,Color(hue,.22))
	shape.append(shape[0])
	c.draw_polyline(shape,Color(hue,.93),1.65,true)
	var a := Vector2(site[1],site[2])
	var b := Vector2(site[3],site[4])
	c.draw_line(a,b,Color("#10152d"),7,true)
	if mark == Gear.Mark.ROPE:
		var offset := a.direction_to(b).orthogonal()*1.6
		for d in [-offset,offset]:
			c.draw_line(a+d,b+d,Color("#f3c390"),2,true)
	elif mark == Gear.Mark.CUFFS:
		c.draw_line(a,b,Color("#d9e4ff"),5,true)
		for offset in [.25,.75]:
			c.draw_circle(a.lerp(b,offset),1.4,Color("#293653"),true,-1,true)
	else:
		c.draw_line(a,b,Color("#ffdf9f"),4 if mark == Gear.Mark.BELT else 2.5,true)
