extends RefCounted

# haimian667, PR #4 (065593e7). Only the pose compositor is shared with multiplayer.
const Actor := preload("res://player/player.gd")
const Original := preload("res://pixel_top/field_original.png")
const Standing := preload("res://pixel_top/field_standing.png")
const Poses := preload("res://pixel_top/field_poses.png")

const SantaHat := preload("res://pixel_top/santa_hat.png")

# Offsets from the standing crown in the same 40 x 52 frame. The original
# lying pose rotates as one sprite, while PR4 has three separate head poses.
static func hat_offset(pose: int, view: int, pr4: bool, row: int) -> Vector2:
	match pose:
		Actor.Posture.CROUCHING:
			return Vector2(0, 2 if pr4 else 4)
		Actor.Posture.SITTING:
			if pr4 and (view != 2 or row & 1): return Vector2(-2 if view == 1 else 0, 0)
			return Vector2(-3 if view == 1 else 0, 4)
		Actor.Posture.SUPINE:
			if not pr4: return Vector2(0, -6)
			return [Vector2(0, 11), Vector2(8, 5), Vector2(-1, 0)][view]
	return Vector2.ZERO

static func draw_hat(canvas: CanvasItem, pose: int, view: int, stride: int, pr4: bool, row: int) -> void:
	var tile := 0 if pose == Actor.Posture.SUPINE and not pr4 else view
	if pose == Actor.Posture.STANDING and not row: tile += stride
	var origin := Vector2(-20,-26) + hat_offset(pose,view,pr4,row)
	canvas.draw_texture_rect_region(SantaHat, Rect2(origin,Vector2(40,18)), Rect2(40*tile,0,40,18))

static func _part(canvas: CanvasItem, tile: int, y: int = 0, end: int = 52, x: int = 0, right: int = 40) -> void:
	var size := Vector2(right - x, end - y)
	@warning_ignore("integer_division")
	var corner := Vector2((tile % 6) * 40 + x, (tile / 6) * 52 + y)
	canvas.draw_texture_rect_region(Poses, Rect2(x - 20, y - 26, size.x, size.y), Rect2(corner, size))


static func _native(canvas: CanvasItem, tile: int, y: int, end: int, dx: int = 0, dy: int = 0, x: int = 0, right: int = 40) -> void:
	canvas.draw_texture_rect_region(
		Original, Rect2(x - 20 + dx, y - 26 + dy, right - x, end - y), Rect2(40 * tile + x, y, right - x, end - y)
	)


# The face, fringe, star clip, and walking feet come straight from the
# character sheet. The posture sheet only needs to supply the missing limbs.
static func draw(canvas: CanvasItem, pose: int, view: int, stride: int, restraints: int) -> void:
	var arms := (restraints & 1) != 0
	var legs := (restraints & 2) != 0
	match pose:
		Actor.Posture.STANDING:
			var torso: int = [1, 9, 11][view]
			if not arms:
				_native(canvas, view, 0, 36)
				_part(canvas, torso, 36)
			else:
				_native(canvas, view, 0, 28)
				_part(canvas, torso, 28, 35)
				if legs:
					_part(canvas, torso, 35)
				elif stride or view == 2:
					# Exclude stray hair tips at both edges of the original walk cycle.
					_native(canvas, stride + view, 35, 52, 0, 0, 13, 29)
				else:
					_part(canvas, 2 if not view else 10, 35)
		Actor.Posture.CROUCHING:
			_native(canvas, view, 0, 27, 0, 2)
			if arms:
				_part(canvas, [4, 12, 13][view] if legs else 18 + view, 29)
			else:
				if view == 2:
					_native(canvas, 2, 27, 33, 0, 2)
				else:
					_part(canvas, 3 if not view else 14, 29, 35)
				_part(canvas, [4, 12, 13][view] if legs else 18 + view, 35)
		Actor.Posture.SITTING:
			if view == 2 and not arms:
				_native(canvas, 11, 0, 52)
				if legs:
					_part(canvas, 16, 36, 37, 16, 24)
			else:
				_native(canvas, view, 0, 27, -2 if view == 1 else 0)
				if arms:
					var chair: int = [15, 6, 16][view] if legs else 21 + view
					if view == 0:
						_part(canvas, 1, 27, 33)
						_part(canvas, chair, 33, 52, 14, 27)
					else:
						_part(canvas, chair, 27)
				else:
					_part(canvas, 17 if not view else 5, 27)
					if legs:
						if view == 0:
							_part(canvas, 15, 37, 38)
						else:
							_part(canvas, 6, 36, 40, 25, 30)
		Actor.Posture.SUPINE:
			if view == 0:
				_part(canvas, 25 if legs else 24, 0, 16)
				_part(canvas, 25 if arms else 24, 16)
				return
			if view == 2:
				_part(canvas, 27 if arms else 26, 0, 38)
				_part(canvas, 27 if legs else 26, 38)
				return
			_part(canvas, 8 if arms else 7)
			if legs:
				# The gold boot trim is present even without a restraint. Place the
				# same two-loop ankle wrap used for the seated side view over it.
				canvas.draw_texture_rect_region(Poses, Rect2(-12, 8, 4, 4), Rect2(25, 52 + 36, 4, 4))

# Align the standing fringe with the supine face. The back view supplies the
# long strands behind the original outstretched arms, without the flared tips.
static func draw_supine(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect_region(Standing, Rect2(-20, -24, 40, 19), Rect2(0, 8, 40, 19))
	canvas.draw_texture_rect_region(Standing, Rect2(-20, -5, 40, 16), Rect2(80, 25, 40, 16))
	_native(canvas, 12, 21, 26, 0, 0, 12, 29)
	_native(canvas, 12, 26, 27, 0, 0, 11, 30)
	_native(canvas, 12, 27, 28, 0, 0, 10, 31)
	_native(canvas, 12, 28, 52)

# Keep the standing head and torso at native pixel scale, with tucked knees and grounded boots.
static func draw_crouch(canvas: CanvasItem, view: int) -> void:
	var crop := Vector2(40, 35)
	canvas.draw_texture_rect_region(Original, Rect2(-20,-22,crop.x,crop.y), Rect2(Vector2.RIGHT * view * 40, crop))
	var ink := Color("#18142c")
	var boot := Color("#433952")
	var edge := Color("#867490")
	for side in [-1, 1]:
		var x: int = (3 if side < 0 else 7) if view == 1 else side * 6
		var foot: int = x - 5 if view == 1 else side * 5
		canvas.draw_rect(Rect2(x-3,8,7,6),ink)
		canvas.draw_rect(Rect2(x-2,9,5,4),boot)
		canvas.draw_rect(Rect2(x-1,9,3,1),edge)
		canvas.draw_rect(Rect2(mini(x,foot)-2,12,absi(foot-x)+5,4),ink)
		canvas.draw_rect(Rect2(mini(x,foot)-1,12,absi(foot-x)+3,2),boot)
		canvas.draw_rect(Rect2(foot-2,15,6,2),ink)
		canvas.draw_rect(Rect2(foot,15,3,1),edge)
