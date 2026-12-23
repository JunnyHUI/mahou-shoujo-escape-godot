@tool
extends "res://factory/door.gd"

signal card_accepted

const Reader := preload("res://factory/card_reader.gd")
enum Phase { SECURED, OPENING, WAITING, CLOSING }
@export var access_code: StringName = &"exit_access"
@export_range(0.1, 10.0, 0.1, "suffix:s") var scan_seconds := 1.5
const PANEL_SPEED := 44.0
@onready var front: Reader = $HallReader
@onready var back: Reader = $LandingReader
var phase := Phase.SECURED
var _presented: Actor.Item
var _scanning: Reader
var _slot := -1
var _progress := 0.0
var _entry_side := 0
var _needs_new_contact: Reader
var _threshold := RectangleShape2D.new()
var enemy_access := false
var free_passage := false
# Zero keeps the base exit card-only on both sides.
var room_side := 0

func _ready() -> void:
	super()
	_threshold.size = Vector2(2.0 * HALF + 2.0, THICKNESS + 2.0)

func reader_state(actor: Actor) -> Dictionary:
	var data := {"phase":phase, "_entry_side":_entry_side, "enemy_access":enemy_access}
	if _needs_new_contact:
		data.wait_front = _needs_new_contact == front
	if _progress > 0.0 and actor.inventory.item_at(_slot) == _presented:
		data.scan_front = _scanning == front
		data.slot = _slot
		data.progress = _progress
	return data

func restore_reader(data: Dictionary, actor: Actor) -> void:
	phase = data.phase
	_entry_side = data._entry_side
	enemy_access = data.enemy_access
	if data.has("wait_front"):
		_needs_new_contact = front if data.wait_front else back
	if data.has("scan_front"):
		_scanning = front if data.scan_front else back
		_slot = data.slot
		_presented = actor.inventory.item_at(_slot)
		_progress = data.progress
		_scanning.display(_progress, false)
	elif phase != Phase.SECURED and not enemy_access:
		front.display(1.0, true)
		back.display(1.0, true)

func _automatic_side(side: int) -> bool:
	return free_passage or (room_side != 0 and side == room_side)

func _in_sensor(offset: Vector2) -> bool:
	return absf(offset.x) <= HALF + HAND_REACH and absf(offset.y) <= HAND_REACH + THICKNESS

func automatic_at(point: Vector2) -> bool:
	var offset := to_local(point)
	return free_passage or (_automatic_side(int(signf(offset.y))) and _in_sensor(offset))

func break_panel() -> void:
	_clear_scan()
	enemy_access = true
	super()

func advance(delta: float, actor: Actor) -> void:
	if enemy_access:
		return
	var offset := to_local(actor.global_position)
	var side := int(signf(offset.y))
	var automatic := _automatic_side(side)
	var nearby := automatic and _in_sensor(offset)
	if automatic and _scanning:
		_clear_scan()
	if nearby:
		if phase in [Phase.SECURED, Phase.CLOSING]:
			_begin_opening(side)
		else:
			# Once inside, hold the door until the player leaves the sensor.
			_entry_side = side
	match phase:
		Phase.SECURED:
			if not automatic:
				_read_card(delta, actor, front if side > 0 else back, side)
		Phase.OPENING:
			_slide_by(delta * PANEL_SPEED, actor)
			if is_equal_approx(slide, TRAVEL):
				phase = Phase.WAITING
		Phase.WAITING:
			var leaving := not nearby if _automatic_side(_entry_side) else side == -_entry_side
			if leaving and not _in_doorway(actor):
				phase = Phase.CLOSING
		Phase.CLOSING:
			if _in_doorway(actor):
				_slide_by(delta * PANEL_SPEED, actor)
			else:
				_slide_by(-delta * PANEL_SPEED, actor)
			if is_zero_approx(slide):
				phase = Phase.SECURED
				var reader := front if side > 0 else back
				_needs_new_contact = reader if reader.card_slot(actor, access_code) >= 0 else null
				front.display(0.0, false)
				back.display(0.0, false)

func open_for_enemy(actor: Actor, escorting := false) -> bool:
	if not enemy_access:
		enemy_access = true
		_clear_scan()
		front.display(0.0, false)
		back.display(0.0, false)
	return super(actor, escorting)

func close_for_enemy(actor: Actor) -> bool:
	if _in_doorway(actor) or not super(actor):
		return false
	enemy_access = false
	front.display(0.0, false)
	back.display(0.0, false)
	phase = Phase.SECURED
	var reader := front if to_local(actor.global_position).y > 0.0 else back
	_needs_new_contact = reader if reader.card_slot(actor, access_code) >= 0 else null
	return true

func _read_card(delta: float, actor: Actor, reader: Reader, side: int) -> void:
	var slot := reader.card_slot(actor, access_code)
	if reader == _needs_new_contact and slot >= 0:
		return
	_needs_new_contact = null
	if actor.locked or actor.posture_target >= 0 or actor.escape.target or actor.bed.transferring:
		slot = -1
	var card := actor.inventory.item_at(slot) if slot >= 0 else null
	if reader != _scanning or card != _presented or slot != _slot:
		if _scanning:
			_scanning.display(0.0, false)
		_scanning = reader
		_presented = card
		_slot = slot
		_progress = 0.0
	if not card:
		return
	_progress = minf(1.0, _progress + delta / (scan_seconds * actor.action_time_factor()))
	reader.display(_progress, false)
	if not is_equal_approx(_progress, 1.0):
		return
	_clear_scan()
	_begin_opening(side)
	reader.confirm_scan()
	card_accepted.emit()
	actor.action_resolved.emit(true)
	card = card.matching_key(access_code)
	actor.report_action(card.display_name + " · 读卡通过，门正在开启", &"card", card, "读卡通过")

func _clear_scan() -> void:
	if _scanning:
		_scanning.display(0.0, false)
	_scanning = null
	_presented = null
	_slot = -1
	_progress = 0.0

func _begin_opening(side: int) -> void:
	_entry_side = side
	phase = Phase.OPENING
	front.display(1.0, true)
	back.display(1.0, true)

func _in_doorway(actor: Actor) -> bool:
	return _threshold.collide(global_transform, actor.marker.shape, actor.marker.global_transform)
