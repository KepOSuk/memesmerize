class_name EquipmentMasteryTracker
extends Node

var _uses_by_id: Dictionary[StringName, int] = {}


func record_use(equipment_id: StringName) -> void:
	_uses_by_id[equipment_id] = get_use_count(equipment_id) + 1


func get_use_count(equipment_id: StringName) -> int:
	return _uses_by_id.get(equipment_id, 0)
