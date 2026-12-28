class_name CombatantHud
extends Control

const GOLD := Color("#f3cc80")
const IVORY := Color("#fff1d5")
const MUTED := Color("#e7d9c5")
const TRACK := Color("#171421")
const METER_ORIGIN := Vector2(59, 30)
const METER_SIZE := Vector2(137, 15)
const ROW_HEIGHT: int = 19

var _combatant_name: String
var _health: Vector2i
var _stamina: Vector2i
var _atb: float

var _frame := _style(Color("#30243a"), Color("#ac754b"), 10, 2)
var _ready_frame := _style(Color("#30243a"), GOLD, 10, 2)
var _track := _style(TRACK, Color("#6a5265"), 4, 1)
var _health_fill := _style(Color("#bd3a50"), Color("#e97279"), 3, 1)
var _stamina_fill := _style(Color("#a96524"), Color("#eca64f"), 3, 1)
var _atb_fill := _style(Color("#237780"), Color("#58bcc2"), 3, 1)
var _atb_ready_fill := _style(Color("#377965"), Color("#a3e2a5"), 3, 1)


func set_combatant_name(display_name: String) -> void:
	_combatant_name = display_name
	queue_redraw()


func set_health(current: int, maximum: int) -> void:
	_health = Vector2i(current, maximum)
	queue_redraw()


func set_stamina(current: int, maximum: int) -> void:
	_stamina = Vector2i(current, maximum)
	queue_redraw()


func set_atb(progress: float) -> void:
	_atb = progress
	queue_redraw()


func _draw() -> void:
	var ready: bool = _atb == 1.0
	draw_style_box(_ready_frame if ready else _frame, Rect2(Vector2.ZERO, size))
	draw_line(Vector2(13, 24), Vector2(size.x - 13, 24), Color("#815b57"))
	_draw_diamond(Vector2(15, 13), 4.0, GOLD)
	_draw_diamond(Vector2(size.x - 15, 13), 4.0, GOLD)
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(22, 19), _combatant_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 44, 16, IVORY)
	_draw_meter(0, "PV", _stat_ratio(_health), "%d / %d" % [_health.x, _health.y], _health_fill)
	_draw_meter(1, "ÉNER.", _stat_ratio(_stamina), "%d / %d" % [_stamina.x, _stamina.y], _stamina_fill)
	_draw_meter(2, "ATB", _atb, "PRÊT" if ready else "", _atb_ready_fill if ready else _atb_fill)


func _draw_meter(row: int, caption: String, ratio: float, value: String, fill: StyleBoxFlat) -> void:
	var origin := METER_ORIGIN + Vector2(0, row * ROW_HEIGHT)
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(22, origin.y + 12), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
	_draw_diamond(Vector2(15, origin.y + 7.5), 3.0, fill.border_color)
	draw_style_box(_track, Rect2(origin, METER_SIZE))
	var width: float = (METER_SIZE.x - 4) * ratio
	if width >= 1.0:
		draw_style_box(fill, Rect2(origin + Vector2(2, 2), Vector2(width, METER_SIZE.y - 4)))
	if not value.is_empty():
		var baseline := origin + Vector2(0, 12)
		draw_string_outline(font, baseline, value, HORIZONTAL_ALIGNMENT_CENTER, METER_SIZE.x, 11, 3, TRACK)
		draw_string(font, baseline, value, HORIZONTAL_ALIGNMENT_CENTER, METER_SIZE.x, 11, IVORY)


func _draw_diamond(center: Vector2, radius: float, color: Color) -> void:
	var x := Vector2(radius, 0)
	var y := Vector2(0, radius)
	draw_colored_polygon(PackedVector2Array([center - y, center + x, center + y, center - x]), color)


static func _style(fill: Color, border: Color, radius: int, thickness: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_corner_radius_all(radius)
	style.set_border_width_all(thickness)
	return style


static func _stat_ratio(stat: Vector2i) -> float:
	return float(stat.x) / maxi(1, stat.y)
