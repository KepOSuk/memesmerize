class_name TrinketLevel
extends Resource

@export var recovery_tag: StringName
@export_range(0, 1000) var recovery_percent: int
@export var offer_tag: StringName
@export_range(0, 1000) var offer_chance_percent: int


func is_valid() -> bool:
	return recovery_percent >= 0 and offer_chance_percent >= 0 \
		and (recovery_percent == 0 or recovery_tag != &"") \
		and (offer_chance_percent == 0 or offer_tag != &"")
