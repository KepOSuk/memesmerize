class_name EquipmentGrid
extends Control

signal item_pressed(item: CombatEquipment)
signal attack_selected(item: CombatEquipment, attack: AttackData)
signal item_move_requested(item: CombatEquipment, origin: Vector2i)

const CELL_SIZE: int = 36
const SLOT := preload("res://features/combat/assets/equipment/slot.png")

class Drag extends RefCounted:
	var item: CombatEquipment
	var turns: int
	var source: EquipmentLayout
	var placement: EquipmentPlacement
	var continuation: bool = false
	var resolved: bool = false


class DropHighlight extends Control:
	var cells: Rect2i
	var tint: Color

	func _draw() -> void:
		for y in range(cells.position.y, cells.end.y):
			for x in range(cells.position.x, cells.end.x):
				var rect := Rect2(Vector2(x, y) * CELL_SIZE + Vector2.ONE,
					Vector2.ONE * (CELL_SIZE - 2))
				draw_rect(rect, Color(tint, 0.30))
				draw_rect(rect, tint, false, 2.0)


class DragPreview extends Control:
	var drag: Drag
	var art := TextureRect.new()
	var _highlighted: EquipmentGrid

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.texture = drag.item.icon
		art.modulate.a = 0.8
		add_child(art)
		_refresh()

	func _input(event: InputEvent) -> void:
		var key := event as InputEventKey
		if key == null or not key.pressed or key.echo:
			return
		if key.physical_keycode == KEY_R:
			drag.turns = (drag.turns + 1) % 4
			_refresh()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			get_viewport().gui_cancel_drag()

	func _process(_delta: float) -> void:
		var hovered: Control = get_viewport().gui_get_hovered_control()
		var grid := hovered as EquipmentGrid
		if grid == null and hovered != null:
			grid = hovered.get_parent() as EquipmentGrid
		if is_instance_valid(_highlighted) and _highlighted != grid:
			_highlighted._clear_drop_highlight()
		_highlighted = grid
		if grid != null:
			grid._highlight_drop(grid.get_local_mouse_position(), drag)

	func _exit_tree() -> void:
		if is_instance_valid(_highlighted):
			_highlighted._clear_drop_highlight()
		if drag.continuation and not drag.resolved:
			drag.placement.cancel.call_deferred()

	func _refresh() -> void:
		size = Vector2(EquipmentLayout.rotated_size(drag.item, drag.turns) * CELL_SIZE)
		EquipmentGrid._position_icon(art, size, drag.turns)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#ffb748"), false, 2.0)


var _buttons: Dictionary[CombatEquipment, Button] = {}
var _attack_menus: Dictionary[CombatEquipment, PopupMenu] = {}
var _layout: EquipmentLayout
var _moving: CombatEquipment
var _hovered: CombatEquipment
var _rearrangement_enabled: bool = false
var _preparation: bool = false
var _placement: EquipmentPlacement
var _drag_filter: Callable
var _drop_highlight: DropHighlight
var _aura_overlay := Control.new()


func _ready() -> void:
	_aura_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aura_overlay.z_index = 1
	_aura_overlay.draw.connect(_draw_aura)
	add_child(_aura_overlay, false, Node.INTERNAL_MODE_BACK)


func configure_drag(placement: EquipmentPlacement, drag_filter: Callable = Callable()) -> void:
	_placement = placement
	_drag_filter = drag_filter


static func _make_drag(item: CombatEquipment, turns: int, session: EquipmentPlacement, source: EquipmentLayout) -> Drag:
	var drag := Drag.new()
	drag.item = item
	drag.turns = turns
	drag.placement = session
	drag.source = source
	return drag


static func _make_preview(drag: Drag) -> DragPreview:
	var preview := DragPreview.new()
	preview.drag = drag
	return preview


static func start_drag(control: Control, item: CombatEquipment, turns: int, session: EquipmentPlacement,
		source: EquipmentLayout = null) -> Drag:
	var drag: Drag = _make_drag(item, turns, session, source)
	control.set_drag_preview(_make_preview(drag))
	return drag


static func _position_icon(art: TextureRect, bounds: Vector2, turns: int, margin_right: float = 5.0) -> void:
	var area := Vector2(maxf(bounds.x - margin_right - 5.0, 1.0), maxf(bounds.y - 8.0, 1.0))
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.size = area if turns % 2 == 0 else Vector2(area.y, area.x)
	art.pivot_offset = art.size * 0.5
	art.position = Vector2(5.0, 4.0) + area * 0.5 - art.pivot_offset
	art.rotation = turns * PI / 2.0


func setup(items: Array[CombatEquipment], layout: EquipmentLayout, preparation: bool = false) -> void:
	for button in _buttons.values():
		remove_child(button)
		button.queue_free()
	_buttons.clear()
	_attack_menus.clear()
	_moving = null
	_hovered = null
	_layout = layout
	_preparation = preparation
	custom_minimum_size = Vector2(_layout.dimensions * CELL_SIZE)
	for item in items:
		_add_item(item)
	queue_redraw()


func set_rearrangement_enabled(enabled: bool) -> void:
	_rearrangement_enabled = enabled
	mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	if not enabled:
		_moving = null
		for menu in _attack_menus.values():
			menu.hide()
	queue_redraw()


func finish_move() -> void:
	_moving = null
	queue_redraw()


func update_item(item: CombatEquipment, enabled: bool, uses_left: int, attacker: Combatant = null) -> void:
	var button: Button = _buttons[item]
	button.visible = visible_layout().has_item(item) and (not item.consumed_when_empty or uses_left > 0)
	button.disabled = not enabled
	if item.max_uses > 1:
		button.text = str(uses_left)
	button.tooltip_text = "%s\n%s" % [item.display_name, item.description if _preparation else item.describe()]
	if not _preparation and (item.action == CombatEquipment.Action.ATTACK or item.action == CombatEquipment.Action.RECOVER):
		if item.attack != null and item.alternative_attacks.is_empty() and attacker != null:
			button.tooltip_text += "\n%s" % _attack_details(item, item.attack, attacker)
		elif item.action == CombatEquipment.Action.RECOVER:
			button.tooltip_text += "\nCoût : %d PA · %d énergie" % [item.action_point_cost, item.energy_cost]
	if item.max_uses > 0:
		button.tooltip_text += "\n%d/%d utilisations restantes" % [uses_left, item.max_uses]
	if button.visible:
		_position_button(button, item)
		if not visible_layout().pattern_cells(item).is_empty():
			button.tooltip_text += "\nAura : cases dorées"
		button.tooltip_text += visible_layout().summary(item)
		if _allows_drag(item):
			button.tooltip_text += "\nGlisser pour déplacer · R pour pivoter"
	else:
		if _hovered == item:
			_hovered = null
	var art: TextureRect = button.get_node("Icon")
	art.self_modulate.a = 0.42 if item.max_uses > 0 and uses_left == 0 else 1.0
	queue_redraw()


func update_attack_menu(item: CombatEquipment, available: Array[AttackData], mastery: EquipmentMasteryTracker,
		attacker: Combatant) -> void:
	if not _attack_menus.has(item):
		return
	var menu: PopupMenu = _attack_menus[item]
	for index in menu.item_count:
		var attack: AttackData = item.attack if index == 0 else item.alternative_attacks[index - 1]
		var unlocked: bool = mastery.is_attack_unlocked(item, attack)
		var title: String = "%s  ·  %s" % [_attack_title(item, attack), attacker.describe_attack_accuracy(attack)]
		if not unlocked:
			title += "  ·  Maîtrise %d/%d" % [mastery.get_use_count(item.id), attack.mastery_uses]
		menu.set_item_disabled(index, not available.has(attack))
		menu.set_item_text(index, title)
		menu.set_item_tooltip(index, _attack_details(item, attack, attacker))


func _gui_input(event: InputEvent) -> void:
	_handle_right_click(event, null, Vector2.ZERO)


func _allows_drag(item: CombatEquipment) -> bool:
	return _placement != null and _placement.held_item == null and (_preparation or _rearrangement_enabled) \
		and (not _drag_filter.is_valid() or _drag_filter.call(item))


func _drag_item(item: CombatEquipment, button: Button) -> Variant:
	if not _allows_drag(item) or not _layout.has_item(item):
		return null
	finish_move()
	return start_drag(button, item, _layout.rotation(item), _placement, _layout)


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	var drag := data as Drag
	return drag != null and _placement != null and drag.placement == _placement \
		and (_preparation or _rearrangement_enabled) \
		and _layout.bounds().has_point(_cell_at(at_position))


func _drop_data(at_position: Vector2, data: Variant) -> void:
	var drag := data as Drag
	drag.resolved = true
	_placement.place(drag.item, drag.turns, drag.source, _layout, _cell_at(at_position))
	if _placement.held_item != null:
		_continue_drag.call_deferred()


func _continue_drag() -> void:
	if not is_inside_tree() or _placement.held_item == null:
		return
	var drag: Drag = _make_drag(_placement.held_item, _placement.held_turns, _placement, null)
	drag.continuation = true
	force_drag(drag, _make_preview(drag))


func visible_layout() -> EquipmentLayout:
	return _placement.view_of(_layout) if _placement != null else _layout


func _highlight_drop(at_position: Vector2, drag: Drag) -> void:
	if not _can_drop_data(at_position, drag):
		_clear_drop_highlight()
		return
	var rect := Rect2i(_cell_at(at_position), EquipmentLayout.rotated_size(drag.item, drag.turns))
	var result: EquipmentPlacement.Result = _placement.inspect(drag.item, _layout, rect,
		drag.source == null and not drag.continuation)
	if _drop_highlight == null:
		_drop_highlight = DropHighlight.new()
		_drop_highlight.z_index = 2
		_drop_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_drop_highlight, false, Node.INTERNAL_MODE_BACK)
	_drop_highlight.cells = rect.intersection(_layout.bounds())
	match result:
		EquipmentPlacement.Result.FREE:
			_drop_highlight.tint = Color("#58edac")
		EquipmentPlacement.Result.SWAP:
			_drop_highlight.tint = Color("#ffd079")
		_:
			_drop_highlight.tint = Color("#ff7178")
	_drop_highlight.show()
	_drop_highlight.queue_redraw()


func _clear_drop_highlight() -> void:
	if _drop_highlight != null:
		_drop_highlight.hide()


func _cell_at(at_position: Vector2) -> Vector2i:
	return Vector2i((at_position / CELL_SIZE).floor())


func _handle_right_click(event: InputEvent, item: CombatEquipment, offset: Vector2) -> void:
	var click := event as InputEventMouseButton
	if not _rearrangement_enabled or (_placement != null and _placement.held_item != null) \
			or click == null or click.button_index != MOUSE_BUTTON_RIGHT or not click.pressed:
		return
	if _moving == null:
		_moving = item
		queue_redraw()
	else:
		var origin := Vector2i(((offset + click.position) / CELL_SIZE).floor())
		item_move_requested.emit(_moving, origin)
	get_viewport().set_input_as_handled()


func _draw() -> void:
	_aura_overlay.queue_redraw()
	if _layout == null:
		return
	var dimensions: Vector2i = _layout.dimensions
	for row in dimensions.y:
		for column in dimensions.x:
			var origin := Vector2(column, row) * CELL_SIZE
			draw_texture_rect(SLOT, Rect2(origin, Vector2.ONE * CELL_SIZE), false, Color(1, 1, 1, 0.54))
	if _moving != null and _layout.has_item(_moving):
		var rect: Rect2i = _layout.placement(_moving)
		draw_rect(Rect2(rect.position * CELL_SIZE, rect.size * CELL_SIZE), Color("#ffb748"), false, 4.0)
	var grid_size := Vector2(dimensions * CELL_SIZE)
	var line_color := Color(0.78, 0.89, 1.0, 0.68)
	for column in dimensions.x + 1:
		var x: float = column * CELL_SIZE
		draw_line(Vector2(x, 0), Vector2(x, grid_size.y), line_color)
	for row in dimensions.y + 1:
		var y: float = row * CELL_SIZE
		draw_line(Vector2(0, y), Vector2(grid_size.x, y), line_color)


func _draw_aura() -> void:
	var source: CombatEquipment = _moving if _moving != null else _hovered
	if source == null:
		return
	var display: EquipmentLayout = visible_layout()
	if not display.has_item(source):
		return
	for cell in display.pattern_cells(source):
		var bounds := Rect2(Vector2(cell * CELL_SIZE) + Vector2.ONE * 2, Vector2.ONE * (CELL_SIZE - 4))
		_aura_overlay.draw_rect(bounds, Color(1.0, 0.74, 0.24, 0.23))
		_aura_overlay.draw_rect(bounds, Color("#ffd079"), false, 2.0)


func _position_button(button: Button, item: CombatEquipment) -> void:
	var display: EquipmentLayout = visible_layout()
	var footprint: Rect2i = display.placement(item)
	button.position = Vector2(footprint.position * CELL_SIZE)
	var right_margin: float = 14.0 if item.max_uses > 1 else 5.0
	if item.max_uses <= 1:
		var show_zone: bool = footprint.size.x >= 3 and item.attack != null \
			and item.attack.target_scope == AttackData.TargetScope.ALL_ENEMIES
		button.text = "Zone" if show_zone else ""
		if show_zone:
			right_margin = 48.0
	button.size = Vector2(footprint.size * CELL_SIZE)
	_position_icon(button.get_node("Icon"), button.size, display.rotation(item), right_margin)


func _add_item(item: CombatEquipment) -> void:
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.add_theme_constant_override("outline_size", 5)
	button.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.11))
	var idle := StyleBoxFlat.new()
	idle.bg_color = Color(0.12, 0.45, 0.55, 0.28)
	idle.border_color = Color(0.46, 0.90, 1.0, 0.95)
	idle.set_border_width_all(2)
	var hover: StyleBoxFlat = idle.duplicate()
	hover.bg_color.a = 0.65
	button.add_theme_stylebox_override("normal", idle)
	button.add_theme_stylebox_override("disabled", idle)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	var art := TextureRect.new()
	art.name = "Icon"
	art.texture = item.icon
	button.add_child(art)
	_position_button(button, item)
	button.pressed.connect(func() -> void:
		if _preparation:
			return
		if _moving != null:
			return
		if _attack_menus.has(item):
			var below: Vector2 = button.get_screen_position() \
				+ button.get_global_transform_with_canvas().basis_xform(Vector2(0, button.size.y))
			_attack_menus[item].popup(Rect2i(Vector2i(below), Vector2i.ZERO))
		else:
			item_pressed.emit(item))
	button.gui_input.connect(func(event: InputEvent) -> void: _handle_right_click(event, item, button.position))
	button.set_drag_forwarding(
		func(_pos: Vector2) -> Variant: return _drag_item(item, button),
		func(pos: Vector2, data: Variant) -> bool: return _can_drop_data(button.position + pos, data),
		func(pos: Vector2, data: Variant) -> void: _drop_data(button.position + pos, data))
	button.mouse_entered.connect(func() -> void:
		_hovered = item
		queue_redraw())
	button.mouse_exited.connect(func() -> void:
		_hovered = null
		queue_redraw())
	add_child(button)
	_buttons[item] = button
	if not _preparation and not item.alternative_attacks.is_empty():
		_add_attack_menu(item, button)


func _add_attack_menu(item: CombatEquipment, button: Button) -> void:
	var menu := PopupMenu.new()
	menu.name = "AttackMenu"
	var attacks: Array[AttackData] = [item.attack]
	attacks.append_array(item.alternative_attacks)
	for attack in attacks:
		menu.add_item(_attack_title(item, attack))
	menu.index_pressed.connect(func(index: int) -> void: attack_selected.emit(item, attacks[index]))
	button.add_child(menu)
	_attack_menus[item] = menu


func _attack_title(item: CombatEquipment, attack: AttackData) -> String:
	return "%s  ·  %s" % [attack.display_name, _attack_cost(item, attack)]


func _attack_cost(item: CombatEquipment, attack: AttackData) -> String:
	var cost: String = "%d PA  ·  %d énergie" % [item.action_point_cost, item.get_energy_cost(attack)]
	if attack.next_atb_multiplier > 1.0:
		cost += "  ·  ATB ×%.1f" % attack.next_atb_multiplier
	return cost


func _attack_details(item: CombatEquipment, attack: AttackData, attacker: Combatant) -> String:
	var details: String = "%s\n%s par cible et par coup, si non défendu" % [
		_attack_cost(item, attack), attacker.describe_attack_accuracy(attack)]
	if attack.target_scope == AttackData.TargetScope.ALL_ENEMIES:
		details += "\nZone : tous les ennemis vivants"
		details += " · dégâts partagés" if attack.split_damage_between_targets else " · dégâts non partagés"
	if not attack.description.is_empty():
		details += "\n" + attack.description
	return details
