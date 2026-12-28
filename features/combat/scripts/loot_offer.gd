class_name LootOffer
extends Resource

@export var item: CombatEquipment
@export_range(0, 100000, 1, "or_greater") var selection_value: int = 0
