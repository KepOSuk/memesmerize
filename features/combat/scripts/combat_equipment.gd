class_name CombatEquipment
extends Resource

enum Action { ATTACK, GUARD, RECOVER }

@export var display_name: String
@export var icon: Texture2D
@export var footprint: Rect2i = Rect2i(0, 0, 1, 1)
@export var action: Action
@export var energy_cost: int = 0
@export var health_gain: int = 0
@export var energy_gain: int = 0
@export var max_uses: int = 0
@export var consumed_when_empty: bool = false


func describe() -> String:
	match action:
		Action.ATTACK:
			return "Attaquer · %d énergie" % energy_cost
		Action.GUARD:
			return "Passif · maintenir Q pour bloquer"
		Action.RECOVER:
			if health_gain > 0:
				return "+%d PV, +%d énergie" % [health_gain, energy_gain]
			return "+%d énergie" % energy_gain
	return ""
