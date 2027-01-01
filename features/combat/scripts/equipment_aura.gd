class_name EquipmentAura
extends Resource

enum Effect { SOURCE_DAMAGE, SOURCE_HASTE, COVERED_ACTIVATION_ENERGY }

## Offsets from the source's unrotated top-left cell; negative offsets rotate with the footprint.
@export var offsets: Array[Vector2i] = []
@export var required_tag: StringName
@export var effect: Effect
## Damage, percentage points of interval reduction, or energy per activation.
@export_range(1, 100, 1) var amount: int = 1
@export_range(1, 56, 1) var max_stacks: int = 1


func is_valid() -> bool:
	return not offsets.is_empty() and amount > 0 and max_stacks > 0


func describe(stacks: int) -> String:
	var detail: String
	match effect:
		Effect.SOURCE_DAMAGE:
			detail = "+%d dégâts par objet couvert" % amount
		Effect.SOURCE_HASTE:
			detail = "Intervalle réduit de %d %% par objet couvert" % amount
		Effect.COVERED_ACTIVATION_ENERGY:
			detail = "+%d énergie quand un objet couvert s’active" % amount
	var tag := " · %s" % required_tag if required_tag != &"" else ""
	return "%s%s (%d/%d)" % [detail, tag, stacks, max_stacks]
