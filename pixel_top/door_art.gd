extends RefCounted

const AccessDoor:=preload("res://factory/access_door.gd")
const HingedDoor:=preload("res://factory/hinged_door.gd")

static func apply(doors:Node)->void:
	for door in doors.get_children():
		door.casts_floor_shadow=false
		door.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		if door is AccessDoor:
			door.visual_panel=preload("res://pixel_top/foundry/access-panel.png")
			for reader in [door.front,door.back]:
				reader.visual_art=preload("res://pixel_top/foundry/jamb-reader.png")
				reader.art_bounds=Rect2(-4.6,-3.25,9.2,5.5)
				reader.queue_redraw()
		elif door is HingedDoor:
			door.visual_panel=preload("res://pixel_top/foundry/hinged-panel.png")
			door.visual_handle=preload("res://pixel_top/foundry/knob.png")
		else:
			door.visual_panel=preload("res://pixel_top/foundry/sliding-panel.png")
			door.visual_handle=preload("res://pixel_top/foundry/pull.png")
		door.queue_redraw()
