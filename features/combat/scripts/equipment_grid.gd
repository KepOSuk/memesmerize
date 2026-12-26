class_name EquipmentGrid
extends Control

signal item_pressed(item: CombatEquipment)

const DIMENSIONS := Vector2i(8, 7)
const CELL_SIZE: int = 36
const SLOT := preload("res://features/combat/assets/equipment/slot.png")

var _buttons: Dictionary[CombatEquipment, Button] = {}


func setup(items: Array[CombatEquipment]) -> bool:
	var occupied: Array[Rect2i] = []
	for item in items:
		if item == null or item.icon == null or item.footprint.size.x < 1 or item.footprint.size.y < 1 \
				or not Rect2i(Vector2i.ZERO, DIMENSIONS).encloses(item.footprint):
			push_error("Equipment must have an icon and fit inside the grid.")
			return false
		for footprint in occupied:
			if footprint.intersects(item.footprint):
				push_error("Overlapping equipment: %s." % item.display_name)
				return false
		occupied.append(item.footprint)
	custom_minimum_size = Vector2(DIMENSIONS * CELL_SIZE)
	for item in items:
		_add_item(item)
	return true


func update_item(item: CombatEquipment, enabled: bool, uses_left: int) -> void:
	var button: Button = _buttons[item]
	button.visible = not item.consumed_when_empty or uses_left > 0
	button.disabled = not enabled
	button.text = str(uses_left) if item.max_uses > 1 else ""
	button.tooltip_text = "%s\n%s" % [item.display_name, item.describe()]
	if item.max_uses > 0:
		button.tooltip_text += "\n%d/%d utilisations restantes" % [uses_left, item.max_uses]
	var art: TextureRect = button.get_node("Icon")
	art.self_modulate.a = 0.42 if item.max_uses > 0 and uses_left == 0 else 1.0


func _draw() -> void:
	for row in DIMENSIONS.y:
		for column in DIMENSIONS.x:
			var origin := Vector2(column, row) * CELL_SIZE
			draw_texture_rect(SLOT, Rect2(origin, Vector2.ONE * CELL_SIZE), false, Color(1, 1, 1, 0.54))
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
	button.position = Vector2(item.footprint.position * CELL_SIZE)
	button.size = Vector2(item.footprint.size * CELL_SIZE)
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
	art.offset_right = -14 if item.max_uses > 1 else -5
	art.offset_bottom = -4
	button.add_child(art)
	button.pressed.connect(func() -> void: item_pressed.emit(item))
	add_child(button)
	_buttons[item] = button
