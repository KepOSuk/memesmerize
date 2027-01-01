class_name LootOffer
extends Resource

@export var item: CombatEquipment
@export_range(0, 100000, 1, "or_greater") var selection_value: int = 0
@export_range(0.0, 1.0, 0.01) var chance: float = 1.0
