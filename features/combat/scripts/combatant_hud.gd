class_name CombatantHud
extends Button

class StatusBadge extends Panel:
	var _tooltip_label: Label

	func show_details(details: String) -> void:
		if tooltip_text == details:
			return
		tooltip_text = details
		if is_instance_valid(_tooltip_label):
			_tooltip_label.text = details

	func _make_custom_tooltip(for_text: String) -> Object:
		_tooltip_label = Label.new()
		_tooltip_label.text = for_text
		return _tooltip_label


const GOLD := Color("#f3cc80")
const IVORY := Color("#fff1d5")
const MUTED := Color("#e7d9c5")
const TRACK := Color("#171421")
const METER_ORIGIN := Vector2(59, 30)
const METER_SIZE := Vector2(137, 15)
const ROW_HEIGHT: int = 19
const STATUS_COLUMNS: int = 5
const STATUS_SIZE := Vector2(32, 24)
const STATUS_STEP := Vector2(37, 27)
const BURN_ICON := preload("res://features/combat/assets/status_burn.svg")
const BLIND_ICON := preload("res://features/combat/assets/status_blind.svg")

var _combatant_name: String
var _health: Vector2i
var _stamina: Vector2i
var _atb: float
var _selected_target: bool = false
var _shows_etd: bool = false
var _etd_progress: float
var _etd_peak_progress: float
var _etd_threshold_progress: float
var _damage_multiplier: float
var _staggered: bool
var _status_icons: Dictionary[StringName, StatusBadge] = {}

var _frame := _style(Color("#30243a"), Color("#ac754b"), 10, 2)
var _ready_frame := _style(Color("#30243a"), GOLD, 10, 2)
var _target_frame := _style(Color("#30243a"), Color("#a3e2a5"), 10, 3)
var _track := _style(TRACK, Color("#6a5265"), 4, 1)
var _health_fill := _style(Color("#bd3a50"), Color("#e97279"), 3, 1)
var _stamina_fill := _style(Color("#a96524"), Color("#eca64f"), 3, 1)
var _atb_fill := _style(Color("#237780"), Color("#58bcc2"), 3, 1)
var _atb_ready_fill := _style(Color("#377965"), Color("#a3e2a5"), 3, 1)
var _etd_fill := _style(Color("#685098"), Color("#b998ec"), 3, 1)
var _etd_staggered_fill := _style(Color("#a34078"), Color("#ff97cf"), 3, 1)
var _etd_peak_fill := _style(Color("#3a304f"), Color("#8c76a7"), 3, 1)
var _status_frame := _style(TRACK, Color("#ac754b"), 5, 1)


func set_combatant_name(display_name: String) -> void:
	_combatant_name = display_name
	queue_redraw()


func set_health(current: int, maximum: int) -> void:
	_health = Vector2i(current, maximum)
	modulate.a = 1.0 if current > 0 else 0.5
	queue_redraw()


func set_stamina(current: int, maximum: int) -> void:
	_stamina = Vector2i(current, maximum)
	queue_redraw()


func set_atb(progress: float) -> void:
	_atb = progress
	queue_redraw()


func set_etd(progress: float, peak_progress: float, threshold_progress: float, damage_multiplier: float, staggered: bool) -> void:
	if not _shows_etd:
		_shows_etd = true
		size.y += ROW_HEIGHT
	_etd_progress = progress
	_etd_peak_progress = peak_progress
	_etd_threshold_progress = threshold_progress
	_damage_multiplier = damage_multiplier
	_staggered = staggered
	queue_redraw()


func set_targetable(enabled: bool) -> void:
	disabled = not enabled
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else (
		Control.MOUSE_FILTER_PASS if _shows_etd else Control.MOUSE_FILTER_IGNORE)
	focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if enabled else Control.CURSOR_ARROW
	tooltip_text = "Cibler %s" % _combatant_name if enabled else ""
	if _shows_etd:
		if enabled:
			tooltip_text += "\n"
		tooltip_text += "Vulnérabilité ETD : dégâts reçus au prochain impact réussi.\n" \
			+ "Clair : ETD restant · Sombre : pic du cycle · Trait doré : seuil d’étourdissement.\n" \
			+ "À zéro, le pic et son bonus disparaissent."


func set_selected_target(selected: bool) -> void:
	_selected_target = selected
	queue_redraw()


func has_statuses() -> bool:
	return not _status_icons.is_empty()


func set_statuses(statuses: Array[CombatStatusState.ActiveStatus]) -> void:
	var active: Array[StringName] = []
	var top: float = METER_ORIGIN.y + (4 if _shows_etd else 3) * ROW_HEIGHT + 2
	for status in statuses:
		var definition: CombatStatusData = status.definition
		var badge: StatusBadge = _status_icons.get(definition.id)
		if badge == null:
			badge = _add_status_icon(definition)
		@warning_ignore("integer_division")
		var row: int = active.size() / STATUS_COLUMNS
		badge.position = Vector2(13, top) + Vector2(active.size() % STATUS_COLUMNS, row) * STATUS_STEP
		var count: Label = badge.get_node("Count")
		count.text = str(status.stacks)
		badge.show_details("%s ×%d\n%s\n%.1f s restantes (horloge de combat)" % [
			definition.display_name, status.stacks, definition.describe(status.stacks), ceilf(status.remaining * 10.0) / 10.0])
		active.append(definition.id)
	for id in _status_icons.keys():
		if not active.has(id):
			var badge: Panel = _status_icons[id]
			remove_child(badge)
			badge.queue_free()
			_status_icons.erase(id)
	var height: float = top + ceili(float(active.size()) / STATUS_COLUMNS) * STATUS_STEP.y
	if size.y != height:
		size.y = height
		queue_redraw()


func _add_status_icon(definition: CombatStatusData) -> StatusBadge:
	var badge := StatusBadge.new()
	badge.size = STATUS_SIZE
	badge.mouse_filter = Control.MOUSE_FILTER_PASS
	badge.add_theme_stylebox_override("panel", _status_frame)
	var art := TextureRect.new()
	art.texture = definition.icon
	if art.texture == null:
		art.texture = BURN_ICON if definition.effect == CombatStatusData.Effect.PERIODIC_DAMAGE else BLIND_ICON
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.position = Vector2(1, 2)
	art.size = Vector2(20, 20)
	badge.add_child(art)
	var count := Label.new()
	count.name = "Count"
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count.position = Vector2(16, 3)
	count.size = Vector2(15, 18)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.add_theme_font_size_override("font_size", 11)
	count.add_theme_color_override("font_color", IVORY)
	count.add_theme_color_override("font_outline_color", TRACK)
	count.add_theme_constant_override("outline_size", 3)
	badge.add_child(count)
	add_child(badge)
	_status_icons[definition.id] = badge
	return badge


func _draw() -> void:
	var ready: bool = _atb == 1.0
	var frame: StyleBoxFlat = _ready_frame if ready else _frame
	draw_style_box(_target_frame if _selected_target else frame, Rect2(Vector2.ZERO, size))
	draw_line(Vector2(13, 24), Vector2(size.x - 13, 24), Color("#815b57"))
	_draw_diamond(Vector2(15, 13), 4.0, GOLD)
	_draw_diamond(Vector2(size.x - 15, 13), 4.0, GOLD)
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(22, 19), _combatant_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 44, 16, IVORY)
	_draw_meter(0, "PV", _stat_ratio(_health), "%d / %d" % [_health.x, _health.y], _health_fill)
	_draw_meter(1, "ÉNER.", _stat_ratio(_stamina), "%d / %d" % [_stamina.x, _stamina.y], _stamina_fill)
	_draw_meter(2, "ATB", _atb, "PRÊT" if ready else "", _atb_ready_fill if ready else _atb_fill)
	if _shows_etd:
		_draw_meter(3, "ETD", _etd_progress, "Prochain coup : %d %%" % roundi(_damage_multiplier * 100.0),
			_etd_staggered_fill if _staggered else _etd_fill, _etd_peak_progress, _etd_threshold_progress)


func _draw_meter(row: int, caption: String, ratio: float, value: String, fill: StyleBoxFlat,
		peak_ratio: float = 0.0, threshold_ratio: float = 0.0) -> void:
	var origin := METER_ORIGIN + Vector2(0, row * ROW_HEIGHT)
	var font: Font = get_theme_default_font()
	draw_string(font, Vector2(22, origin.y + 12), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
	_draw_diamond(Vector2(15, origin.y + 7.5), 3.0, fill.border_color)
	draw_style_box(_track, Rect2(origin, METER_SIZE))
	var width: float = (METER_SIZE.x - 4) * ratio
	var peak_width: float = (METER_SIZE.x - 4) * peak_ratio
	if peak_width > width and peak_width >= 1.0:
		draw_style_box(_etd_peak_fill, Rect2(origin + Vector2(2, 2), Vector2(peak_width, METER_SIZE.y - 4)))
	if width >= 1.0:
		draw_style_box(fill, Rect2(origin + Vector2(2, 2), Vector2(width, METER_SIZE.y - 4)))
	if threshold_ratio > 0.0:
		var marker := origin + Vector2(2.0 + (METER_SIZE.x - 4) * threshold_ratio, 1.0)
		draw_line(marker, marker + Vector2(0, METER_SIZE.y - 2), GOLD, 1.0)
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
