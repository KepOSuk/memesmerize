class_name EquipmentGrid
extends Control

signal item_pressed(item: CombatEquipment)
signal attack_selected(item: CombatEquipment, attack: AttackData)
signal item_move_requested(item: CombatEquipment, origin: Vector2i)

const DIMENSIONS := EquipmentLayout.DIMENSIONS
const CELL_SIZE: int = 36
const SLOT := preload("res://features/combat/assets/equipment/slot.png")

var _buttons: Dictionary[CombatEquipment, Button] = {}
var _attack_menus: Dictionary[CombatEquipment, PopupMenu] = {}
var _layout: EquipmentLayout
var _moving: CombatEquipment
var _hovered: CombatEquipment
var _rearrangement_enabled: bool = false


func setup(items: Array[CombatEquipment], layout: EquipmentLayout) -> void:
	_layout = layout
	custom_minimum_size = Vector2(DIMENSIONS * CELL_SIZE)
	for item in items:
		_add_item(item)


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


func update_item(item: CombatEquipment, enabled: bool, uses_left: int) -> void:
	var button: Button = _buttons[item]
	button.visible = not item.consumed_when_empty or uses_left > 0
	button.disabled = not enabled
	if item.max_uses > 1:
		button.text = str(uses_left)
	button.tooltip_text = "%s\n%s" % [item.display_name, item.describe()]
	if item.action == CombatEquipment.Action.ATTACK or item.action == CombatEquipment.Action.RECOVER:
		button.tooltip_text += "\nCoût : %d PA" % item.action_point_cost
	if item.max_uses > 0:
		button.tooltip_text += "\n%d/%d utilisations restantes" % [uses_left, item.max_uses]
	if button.visible:
		button.position = Vector2(_layout.placement(item).position * CELL_SIZE)
		button.tooltip_text += _layout.summary(item)
		if _rearrangement_enabled:
			button.tooltip_text += "\nClic droit : déplacer"
	else:
		if _hovered == item:
			_hovered = null
	var art: TextureRect = button.get_node("Icon")
	art.self_modulate.a = 0.42 if item.max_uses > 0 and uses_left == 0 else 1.0
	queue_redraw()


func update_attack_menu(item: CombatEquipment, available: Array[AttackData]) -> void:
	if not _attack_menus.has(item):
		return
	var menu: PopupMenu = _attack_menus[item]
	menu.set_item_disabled(0, not available.has(item.attack))
	for index in item.alternative_attacks.size():
		menu.set_item_disabled(index + 1, not available.has(item.alternative_attacks[index]))


func _gui_input(event: InputEvent) -> void:
	_handle_right_click(event, null, Vector2.ZERO)


func _handle_right_click(event: InputEvent, item: CombatEquipment, offset: Vector2) -> void:
	var click := event as InputEventMouseButton
	if not _rearrangement_enabled or click == null or click.button_index != MOUSE_BUTTON_RIGHT or not click.pressed:
		return
	if _moving == null:
		_moving = item
		queue_redraw()
	else:
		var origin := Vector2i(((offset + click.position) / CELL_SIZE).floor())
		item_move_requested.emit(_moving, origin)
	get_viewport().set_input_as_handled()


func _draw() -> void:
	for row in DIMENSIONS.y:
		for column in DIMENSIONS.x:
			var origin := Vector2(column, row) * CELL_SIZE
			draw_texture_rect(SLOT, Rect2(origin, Vector2.ONE * CELL_SIZE), false, Color(1, 1, 1, 0.54))
	var source: CombatEquipment = _moving if _moving != null else _hovered
	if source != null and _layout.has_item(source):
		for cell in _layout.pattern_cells(source):
			var bounds := Rect2(Vector2(cell * CELL_SIZE) + Vector2.ONE * 2, Vector2.ONE * (CELL_SIZE - 4))
			draw_rect(bounds, Color(1.0, 0.74, 0.24, 0.46))
			draw_rect(bounds, Color("#ffd079"), false, 2.0)
	if _moving != null and _layout.has_item(_moving):
		var rect: Rect2i = _layout.placement(_moving)
		draw_rect(Rect2(rect.position * CELL_SIZE, rect.size * CELL_SIZE), Color("#ffb748"), false, 4.0)
	var grid_size := Vector2(DIMENSIONS * CELL_SIZE)
	var line_color := Color(0.78, 0.89, 1.0, 0.68)
	for column in DIMENSIONS.x + 1:
		var x: float = column * CELL_SIZE
		draw_line(Vector2(x, 0), Vector2(x, grid_size.y), line_color)
	for row in DIMENSIONS.y + 1:
		var y: float = row * CELL_SIZE
		draw_line(Vector2(0, y), Vector2(grid_size.x, y), line_color)


func _add_item(item: CombatEquipment) -> void:
	var button := Button.new()
	var footprint: Rect2i = _layout.placement(item)
	button.position = Vector2(footprint.position * CELL_SIZE)
	button.size = Vector2(footprint.size * CELL_SIZE)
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
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.show_behind_parent = false
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 5
	art.offset_top = 4
	if item.max_uses > 1:
		art.offset_right = -14
	elif item.footprint.size.x >= 3 and item.attack != null \
			and item.attack.target_scope == AttackData.TargetScope.ALL_ENEMIES:
		button.text = "Zone"
		art.offset_right = -48
	else:
		art.offset_right = -5
	art.offset_bottom = -4
	button.add_child(art)
	button.pressed.connect(func() -> void:
		if _moving != null:
			return
		if _attack_menus.has(item):
			var below: Vector2 = button.get_screen_position() \
				+ button.get_global_transform_with_canvas().basis_xform(Vector2(0, button.size.y))
			_attack_menus[item].popup(Rect2i(Vector2i(below), Vector2i.ZERO))
		else:
			item_pressed.emit(item))
	button.gui_input.connect(func(event: InputEvent) -> void: _handle_right_click(event, item, button.position))
	button.mouse_entered.connect(func() -> void:
		_hovered = item
		queue_redraw())
	button.mouse_exited.connect(func() -> void:
		_hovered = null
		queue_redraw())
	add_child(button)
	_buttons[item] = button
	if not item.alternative_attacks.is_empty():
		_add_attack_menu(item, button)


func _add_attack_menu(item: CombatEquipment, button: Button) -> void:
	var menu := PopupMenu.new()
	menu.name = "AttackMenu"
	var attacks: Array[AttackData] = [item.attack]
	attacks.append_array(item.alternative_attacks)
	for attack in attacks:
		var title: String = "%s  ·  %d PA  ·  %d énergie" % [
			attack.display_name, item.action_point_cost, item.get_energy_cost(attack)]
		if attack.next_atb_multiplier > 1.0:
			title += "  ·  ATB ×%.1f" % attack.next_atb_multiplier
		menu.add_item(title)
		menu.set_item_tooltip(menu.item_count - 1, attack.description)
	menu.index_pressed.connect(func(index: int) -> void: attack_selected.emit(item, attacks[index]))
	button.add_child(menu)
	_attack_menus[item] = menu
