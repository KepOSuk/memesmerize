class_name TrinketData
extends Resource

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var levels: Array[TrinketLevel] = []
@export var featured_material: StringName
@export_range(0, 1000) var material_chance_percent: int


func is_valid() -> bool:
	if id == &"" or display_name.strip_edges().is_empty() or levels.is_empty() \
			or material_chance_percent < 0 or (featured_material == &"") != (material_chance_percent == 0):
		return false
	for level in levels:
		if level == null or not level.is_valid():
			return false
	return true
