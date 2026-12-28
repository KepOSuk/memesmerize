class_name CombatEquipment
extends Resource

enum Action { ATTACK, GUARD, RECOVER, TIMED_RECOVER }

@export var id: StringName
@export var display_name: String
@export var tags: Array[StringName] = []
@export_multiline var description: String
@export var icon: Texture2D
@export var footprint: Rect2i = Rect2i(0, 0, 1, 1)
@export var action: Action
@export var attack: AttackData
@export var alternative_attacks: Array[AttackData] = []
@export_range(0, 1) var action_point_cost: int = 1
@export var energy_cost: int = 0
@export var health_gain: int = 0
@export var energy_gain: int = 0
@export var max_uses: int = 0
@export var consumed_when_empty: bool = false
@export var auras: Array[EquipmentAura] = []
@export_range(1.0, 60.0, 0.1) var activation_interval: float = 4.0


func get_energy_cost(selected: AttackData = null) -> int:
	return energy_cost if selected == null or selected == attack else selected.energy_cost


func describe() -> String:
	match action:
		Action.ATTACK:
			if not alternative_attacks.is_empty():
				return "Clic gauche : choisir une attaque"
			if attack != null and attack.target_scope == AttackData.TargetScope.ALL_ENEMIES:
				if not attack.split_damage_between_targets:
					return "%d dégâts par ennemi · %d énergie" % [attack.damage, energy_cost]
				return "Tous les ennemis · %d énergie" % energy_cost
			return "Attaquer · %d énergie" % energy_cost
		Action.GUARD:
			return "Passif · maintenir Q pour bloquer"
		Action.RECOVER:
			if health_gain > 0:
				return "+%d PV, +%d énergie" % [health_gain, energy_gain]
			return "+%d énergie" % energy_gain
		Action.TIMED_RECOVER:
			return "Automatique · +%d énergie" % energy_gain
	return ""
