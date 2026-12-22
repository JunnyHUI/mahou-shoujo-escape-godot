extends HBoxContainer

const Keys := preload("res://factory/key_bindings.gd")

const Actor := preload("res://player/player.gd")
const Move := Actor.Techniques.Move
const CommandFace := preload("res://factory/command_face.gd")
@onready var actor: Actor = $"../../../Player"
@onready var device = $"../../../InputDevice"
var punch := Button.new()
var kick := Button.new()
var punch_pending: ReferenceRect
var kick_pending: ReferenceRect
var cooldown := ProgressBar.new()
var punch_cd: ProgressBar
var mode := Button.new()
var boost := Button.new()
var switches := VBoxContainer.new()
var _kick_down := false
var _pointer_punch := false
var _key_punch := false

func _ready() -> void:
	for button in [punch, kick]:
		button.focus_mode = Control.FOCUS_NONE
		button.gui_input.connect(_blocked_input.bind(Move.PUNCH if button == punch else Move.KICK))
		add_child(button)
		CommandFace.new().mount(button, &"punch" if button == punch else &"kick")
	punch_pending = CommandFace.pending_border(punch)
	kick_pending = CommandFace.pending_border(kick)
	punch.button_down.connect(_mouse_punch.bind(true))
	punch.button_up.connect(_mouse_punch.bind(false))
	kick.button_down.connect(func(): actor.techniques.kick_requested = true)
	CommandFace.mount_progress(kick, cooldown)
	punch_cd = ProgressBar.new()
	CommandFace.mount_progress(punch, punch_cd)
	if actor.techniques.wave_rank:
		switches.add_theme_constant_override("separation", 2)
		add_child(switches)
		move_child(switches,1)
		for button: Button in [mode,boost]:
			button.focus_mode = Control.FOCUS_NONE
			button.toggle_mode = true
			button.custom_minimum_size.x = 68
			button.size_flags_vertical = Control.SIZE_EXPAND_FILL
			button.add_theme_font_size_override("font_size", 19)
			CommandFace.skin(button)
			switches.add_child(button)
		mode.tooltip_text = "切换近战或远程。远程冷却 %s 秒。" % str(actor.skill_cooldown(Actor.Techniques.WAVE_COOLDOWN))
		boost.tooltip_text = "每拳消耗 %d 魔力，伤害 +50%%，击退更远。" % Actor.Techniques.WAVE_MANA
		boost.visible = actor.techniques.wave_rank >= 3
		mode.toggled.connect(func(on):
			actor.techniques.cancel_input()
			actor.techniques.ranged = on)
		boost.toggled.connect(func(on):
			actor.techniques.cancel_input()
			actor.techniques.empowered = on)
	else:
		mode.free()
		boost.free()
		switches.free()
	device.changed.connect(_labels)
	_labels()
	_refresh()

func _labels() -> void:
	var title := "波动拳" if actor.techniques.wave_rank else "近身打"
	punch.accessibility_name = title
	kick.accessibility_name = "飞踢"
	punch.text = title if device.using_touch else "%s  %s" % ["LT" if device.using_gamepad else Keys.label(&"punch"),title]
	kick.text = "飞踢" if device.using_touch else "%s  飞踢" % ("RT" if device.using_gamepad else Keys.label(&"kick"))
	punch.tooltip_text = "按住连打。近战自动瞄准，远程朝前发射。" if actor.techniques.wave_rank else "按住连打，自动瞄准最近的敌人。"
	kick.tooltip_text = "瞄准前方最近的敌人。没有目标时向前踢。"

func _blocked_input(event: InputEvent, move: Move) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_report_attempt(move)

func _report_attempt(move: Move) -> void:
	if actor.techniques.accepts_press(move): return
	var label := ("波动拳" if actor.techniques.wave_rank else "近身打") if move == Move.PUNCH else "飞踢"
	var reason := "当前动作尚未结束"
	if not actor.techniques.allowed(move):
		reason = "需要站立" if move == Move.PUNCH and actor.posture != Actor.Posture.STANDING else "行动受限"
		if actor.posture == Actor.Posture.SUPINE and move == Move.KICK: reason = "先坐起来"
	elif actor.inventory.handle_slot >= 0:
		reason = "先松开把手"
	elif move == Move.PUNCH and actor.techniques.strong_wave and actor.mana < Actor.Techniques.WAVE_MANA:
		reason = "魔力不足，关闭强化可继续出拳"
	elif move == Move.PUNCH and actor.techniques.ranged_wave and actor.techniques.wave_left > 0.0:
		reason = "还在冷却"
	elif move == Move.KICK and actor.techniques.kick_left > 0.0:
		reason = "还在冷却"
	elif actor.exhausted or actor.stamina_budget() < (Actor.Techniques.KICK_COST if move == Move.KICK else Actor.Techniques.PUNCH_DRAIN * actor.techniques.punch_interval()):
		reason = "体力不足"
	actor.report_action("%s · %s" % [label, reason], &"blocked", CommandFace.symbol_texture(&"punch" if move == Move.PUNCH else &"kick"), reason)

func _mouse_punch(down: bool) -> void:
	_pointer_punch = down
	actor.techniques.punch_held = down or _key_punch

func _input(event: InputEvent) -> void:
	if event.is_echo(): return
	if event.is_action("punch"):
		if not _key_punch and event.is_action_pressed("punch"): _report_attempt(Move.PUNCH)
		_key_punch = event.is_action_pressed("punch")
		actor.techniques.punch_held = _key_punch or _pointer_punch
		get_viewport().set_input_as_handled()
	elif event.is_action("kick"):
		var down := event.is_action_pressed("kick")
		if down and not _kick_down:
			_report_attempt(Move.KICK)
			actor.techniques.kick_requested = actor.techniques.accepts_press(Move.KICK)
		_kick_down = down
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_PAUSED, NOTIFICATION_DISABLED, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_key_punch = false
		_pointer_punch = false
		_kick_down = false
		if is_node_ready():
			actor.techniques.cancel_input()

func _process(_delta: float) -> void:
	_refresh()

func _refresh() -> void:
	var moves := actor.techniques
	if moves.wave_rank:
		mode.set_pressed_no_signal(moves.ranged)
		boost.set_pressed_no_signal(moves.empowered)
		mode.text = "远程" if moves.ranged else "近战"
		boost.text = "强化开" if moves.empowered else "强化关"
	punch.disabled = not moves.accepts_press(Move.PUNCH)
	kick.disabled = not moves.accepts_press(Move.KICK)
	var recovery := moves.punch_recovery()
	punch_pending.visible = not punch.disabled and moves.pending(Move.PUNCH) and recovery <= moves.PRESS_WINDOW
	kick_pending.visible = not kick.disabled and moves.pending(Move.KICK)
	punch_cd.visible = recovery > 0.000001
	if punch_cd.visible:
		var duration := moves.punch_interval()
		if moves.ranged_wave and moves.wave_left == recovery: duration = actor.skill_cooldown(moves.WAVE_COOLDOWN)
		elif moves.swing == Move.KICK and moves.swing_left == recovery: duration = moves.swing_seconds()
		punch_cd.value = 1.0 - recovery / duration
		punch_cd.self_modulate = Color.WHITE if recovery <= moves.PRESS_WINDOW else Color("#8793ac")
	cooldown.visible = moves.kick_left > 0.0
	if cooldown.visible:
		cooldown.value = 1.0 - moves.kick_left / moves.kick_duration
		cooldown.self_modulate = Color.WHITE if moves.kick_left <= moves.PRESS_WINDOW else Color("#8793ac")
