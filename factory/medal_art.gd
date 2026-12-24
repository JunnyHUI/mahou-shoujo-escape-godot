extends RefCounted
const Style := preload("res://factory/interface_finish.gd")
const Progress := preload("res://player/escape_progress.gd")
const Titles := ["铜星","银辉","翠桂","霜羽","幻蝶","绯焰","日冕","夜之冠","星月之翼"]
const Stones := ["#ffc17c","#a2d2f5","#5be4bc","#67ceff","#eaa2f6","#ff8c82","#ffe37a","#d79cff","#a8f6ff"]
const Plates: Array[Texture2D] = [
	preload("res://factory/art/medals/20.png"),
	preload("res://factory/art/medals/30.png"),
	preload("res://factory/art/medals/40.png"),
	preload("res://factory/art/medals/50.png"),
	preload("res://factory/art/medals/60.png"),
	preload("res://factory/art/medals/70.png"),
	preload("res://factory/art/medals/80.png"),
	preload("res://factory/art/medals/90.png"),
	preload("res://factory/art/medals/100.png"),
]

# Vertical centres of the painted nameplates in source pixels, relative to each sprite centre.
const PlateOffsets: Array[int] = [78,80,95,88,99,107,99,103,91]

# Keep the blank part of the plaque tall enough for a legible score on small badges.
static func _draw_plate(c: CanvasItem, center: Vector2, diameter: float, tier: int) -> Vector2:
	var texture := Plates[tier]
	var size := texture.get_size()
	var y := size.y*.5+PlateOffsets[tier]
	var width := diameter*(1.06 if tier>=6 else 1.0)
	var top := center-Vector2(width,diameter)*.5
	var scale_factor := diameter/size.y
	if scale_factor>=.49:
		c.draw_texture_rect(texture,Rect2(top,Vector2(width,diameter)),false)
		return center+Vector2.DOWN*PlateOffsets[tier]*scale_factor
	var band := 12.0
	var scale_outer := (diameter-band)/(size.y-24)
	var start := (y-12)*scale_outer
	c.draw_texture_rect_region(texture,Rect2(top,Vector2(width,start)),Rect2(0,0,size.x,y-12))
	c.draw_texture_rect_region(texture,Rect2(top.x,top.y+start,width,band),Rect2(0,y-12,size.x,24))
	c.draw_texture_rect_region(texture,Rect2(top.x,top.y+start+band,width,diameter-start-band),Rect2(0,y+12,size.x,size.y-y-12))
	return Vector2(center.x,top.y+start+band*.5)

static func paint(c: CanvasItem, center: Vector2, diameter: float, score: int) -> void:
	var tier := Progress.MEDALS.find(Progress.medal_tier(score))
	if tier<0:
		c.draw_circle(center,diameter*.28,Color("#1a2141"))
		c.draw_arc(center,diameter*.28,0,TAU,64,Style.Highlight,1.5,true)
		Style.spark(c,center,diameter*.16,Style.Gold)
		return
	var base := _draw_plate(c,center,diameter,tier)
	var scale_factor := diameter/Plates[tier].get_height()
	var points := maxi(17,roundi(39*scale_factor))
	var label := str(score)
	var font := Style.Display
	var width := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	var space := 138.0*scale_factor
	if width>space:
		points = floori(points*space/width)
		width = font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	var origin := (base+Vector2(-width*.5,points*.36)).round()
	c.draw_string_outline(font,origin,label,HORIZONTAL_ALIGNMENT_LEFT,-1,points,2,Color("#14112c"))
	c.draw_string(font,origin,label,HORIZONTAL_ALIGNMENT_LEFT,-1,points,Color("#fff0d0"))
