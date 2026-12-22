extends Control

const Style := preload("res://factory/interface_finish.gd")
const Instrument := preload("res://factory/qte_instrument.gd")
const Night := Color("#101529")
const Lilac := Color("#ada3e4")
var _halo := GradientTexture2D.new()
var head := 0.0
var dial := Rect2()
var hero := Rect2()
var tray := Rect2()
var gauges := Rect2()

func _init() -> void:
	clip_contents = true
	_halo.width = 256
	_halo.height = 256
	_halo.fill = GradientTexture2D.FILL_RADIAL
	_halo.fill_from = Vector2(.5,.5)
	_halo.fill_to = Vector2(1,.5)
	_halo.gradient = Gradient.new()
	_halo.gradient.offsets = PackedFloat32Array([0,.32,.67,1])
	_halo.gradient.colors = PackedColorArray([Color.WHITE,Color(Color.WHITE,.72),Color(Color.WHITE,.2),Color(Color.WHITE,0)])

func _light(at: Vector2, radius: Vector2, ink: Color) -> void:
	draw_texture_rect(_halo,Rect2(at-radius,2*radius),false,ink)

func _draw() -> void:
	if not dial.has_area(): return
	draw_rect(Rect2(Vector2.ZERO,size),Night)
	var center := hero.get_center() - Vector2(0,hero.size.y * .06)
	var radius := hero.size.x * .48
	_light(center,hero.size * Vector2(1.39,.94),Color("#7164a497"))
	_light(Vector2(size.x,head),size * Vector2(.9,.7),Color("#31587569"))
	_orbit(center, radius)
	_console()
	_top()
	if gauges.has_area():
		var x := gauges.position.x - 15
		var y := gauges.get_center().y
		var half := gauges.size.y * .46
		draw_line(Vector2(x,y-half),Vector2(x,y+half),Color(Lilac,.32))
		for at in [y-half,y+half]: Style.spark(self,Vector2(x,at),5,Style.Gold)

func _orbit(center: Vector2, radius: float) -> void:
	# The outer arc continues behind the instrument and stays fixed as the pose changes.
	for k in [.79,.94,1.0,1.04]:
		draw_arc(center,radius*k,0,TAU,160,Color(Lilac,.28 if k != 1.0 else .56),1,true)
	for i in 96:
		var dir := Vector2.from_angle(i * TAU/96)
		var length := 14 if i % 12 == 0 else (8 if i % 4 == 0 else 3)
		draw_line(center+dir*(radius-length),center+dir*radius,Color(Lilac,.55),1,true)
	for i in 8:
		var start := (i + .12) * PI / 4
		draw_arc(center,radius*.9,start,start+.59,26,Color(Style.Gold,.35),1.4,true)
		var dir := Vector2.from_angle(i*PI/4)
		var at := center+dir*radius*.9
		_light(at,Vector2.ONE*15,Color(Style.Gold,.34))
		Style.spark(self,at,8,Color("#ffe2a3"))
	for i in 47:
		var p := center + Vector2.from_angle(2.4*i) * radius * (1.04+float(i*37%41)/62)
		if p.y < hero.position.y or p.x > dial.position.x-12: continue
		if i % 5 == 0:
			_light(p,Vector2.ONE*17,Color(Lilac,.38))
			Style.spark(self,p,5+i%4,Color("#e0dcff"))
		else:
			draw_circle(p,1.3,Color(Lilac,.65),true,-1,true)
	var base := Vector2(center.x,size.y-36)
	_light(base,Vector2(radius*1.25,74),Color("#8a82de5a"))
	for k in [.85,.96]:
		var arc := PackedVector2Array()
		for i in 97:
			arc.append(base+Vector2.from_angle(i*TAU/96)*Vector2(1,.14)*radius*k)
		draw_polyline(arc,Color(Lilac,.49),1.0,true)
	for sign_x in [-1,1]:
		Style.spark(self,base + Vector2(sign_x*radius*.9,0),6,Style.Gold)

func _top() -> void:
	draw_rect(Rect2(0,0,size.x,head),Color("#141b31"))
	_light(Vector2(94,head*.65),Vector2(290,105),Color("#7a65904a"))
	draw_line(Vector2(0,head),Vector2(size.x,head),Color("#57627d"))
	draw_line(Vector2(0,head),Vector2(95,head),Style.Gold,2)
	Style.spark(self,Vector2(101,head),6,Style.Gold)
	draw_line(Vector2(size.x-1,head),Vector2(size.x-1,size.y),Color("#495477"))

func _console() -> void:
	Instrument.plate(self,dial.grow(4),18,Color("#0c1022"),Color("#565981"))
	Instrument.plate(self,dial,15,Color("#19223b"),Color("#8085ad"))
	_light(dial.get_center(),dial.size * .6,Color("#263c58aa"))
	var mid := dial.get_center().x
	for y in [dial.position.y,dial.end.y]:
		for sign_x in [-1,1]:
			draw_line(Vector2(mid+sign_x*11,y),Vector2(mid+sign_x*60,y),Color(Style.Gold,.75),1.5)
			Style.spark(self,Vector2(mid+sign_x*17,y),3,Style.Gold)
		_light(Vector2(mid,y),Vector2.ONE*21,Color(Style.Gold,.24))
		Style.spark(self,Vector2(mid,y),9,Style.Gold)
	for corner in [dial.position,dial.end,Vector2(dial.end.x,dial.position.y),Vector2(dial.position.x,dial.end.y)]:
		var step: Vector2 = (dial.get_center() - corner).sign()
		draw_polyline(PackedVector2Array([corner+Vector2(0,32)*step,corner+Vector2(0,15)*step,corner+Vector2(15,0)*step,corner+Vector2(32,0)*step]),Style.Gold,2,true)
		draw_circle(corner+Vector2(14,14)*step,1.8,Style.Gold,true,-1,true)
	var top := tray.position - Vector2(0,1)
	draw_line(top,Vector2(tray.end.x,top.y),Color("#485172"))
	Style.spark(self,top,5,Style.Gold)
	Style.spark(self,Vector2(tray.end.x,top.y),5,Style.Gold)
