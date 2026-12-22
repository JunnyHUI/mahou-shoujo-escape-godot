extends Control

const Round := preload("res://player/balance_struggle.gd")
const Slip := preload("res://player/slip_practice.gd")
const Actor := preload("res://player/player.gd")
const Style := preload("res://factory/interface_finish.gd")
const Vital := preload("res://factory/vital_meter.gd")
const Command := preload("res://factory/command_face.gd")

var balance: Round
var slip: Slip
var player: Actor
var practice_fraction := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	accessibility_name = "动作状态"

func _draw() -> void:
	if not balance and not slip:
		return
	var stamina := player.stamina / player.stamina_limit if player else practice_fraction
	var energy := "%d%%" % ceili(stamina * 100.0)
	var description := tr("体力") + " " + energy
	_column(0, energy, stamina, Color("#70e2c1") if stamina > 0.25 else Color("#fa9279"))
	if player:
		var pleasure := player.pleasure.value / player.pleasure.maximum
		var percent := "%d%%" % floori(pleasure * 100.0)
		_column(1, percent, pleasure, Color("#f8a5bb"))
		var attribute := balance.strength if balance else slip.dexterity
		var limit := 10.0 + Actor.CORNER_STRENGTH + Actor.SCREW_STRENGTH if balance else 10.0
		_column(2, str(attribute), attribute / limit, Style.Highlight)
		description += "　%s %s　%s %d" % [tr("快感"), percent, tr("力量") if balance else tr("灵巧"), attribute]
	accessibility_description = description
	tooltip_text = description

func _column(index: int, number: String, ratio: float, tint: Color) -> void:
	var width := size.x
	var y := roundf((size.y / 3.0) * (index + .5) - 18.0) if player else 0.0
	if index == 2:
		var icon := Command.symbol_texture(&"muscle" if balance else &"hands")
		draw_texture_rect(icon,Rect2(0,y,26,26),false,Color.WHITE if balance else tint)
	else:
		Vital.symbol(self,0 if index == 0 else 2,Vector2(11,y+13),22,tint)
	draw_string(get_theme_default_font(),Vector2(0,y+20),number,HORIZONTAL_ALIGNMENT_RIGHT,width,20,tint)
	var bar := Rect2(0,y+29,width,6)
	draw_rect(bar,Style.Edge)
	bar.size.x *= clampf(ratio,0,1)
	draw_rect(bar,tint)
	for i in range(1,4):
		var at := roundf(width * i / 4)
		draw_line(Vector2(at+1, bar.position.y), Vector2(at-1, bar.end.y), Style.Midnight, 1.5, true)
