class_name MaterialDrop
extends Resource

@export var id: StringName
@export var display_name: String
@export_range(1, 1000) var amount: int = 1
@export_range(0.0, 1.0, 0.01) var chance: float = 1.0
