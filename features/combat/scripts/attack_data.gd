class_name AttackData
extends Resource

enum Aura { NONE, YELLOW, RED, BLUE }
enum Outcome { HIT, BLOCKED, DODGED, PARRIED, MISSED }
enum TargetScope { SINGLE, ALL_ENEMIES }

const RED_BLOCK_COST: int = 30
const BLUE_BLOCK_COST: int = 10

@export var id: StringName
@export var display_name: String
@export var tags: Array[StringName] = []
@export_multiline var description: String
@export var damage: int = 10
@export_range(0.0, 1.0, 0.01) var accuracy: float = 1.0
@export var on_hit_statuses: Array[CombatStatusData] = []
## Paid per enemy strike or once for a hero equipment alternative.
@export_range(0, 999) var energy_cost: int = 0
@export_range(0, 999) var mastery_uses: int = 0
@export_range(1, 3) var combo_hits: int = 1
@export_range(1.0, 10.0, 0.1) var next_atb_multiplier: float = 1.0
@export_range(0.0, 1000.0) var etd_gain: float = 0.0
@export_range(0.1, 10.0) var etd_decay_multiplier: float = 1.0
@export var target_scope: TargetScope = TargetScope.SINGLE
@export var split_damage_between_targets: bool = true
@export var stationary: bool = false
@export var power: float = 1.0
@export var aura: Aura = Aura.NONE
## Time the aura is shown before the attacker jumps, giving the player time to read it.
@export var telegraph: float = 0.0
## Scale applied to the attacker while telegraphing (makes heavy attacks look menacing).
@export var telegraph_scale: float = 1.0


static func share_per_target(amount: float, target_count: int) -> float:
	return amount / target_count


func has_valid_hit_data() -> bool:
	if not is_finite(accuracy) or accuracy < 0.0 or accuracy > 1.0:
		push_error("Invalid accuracy for attack '%s'." % id)
		return false
	var ids: Array[StringName] = []
	for status in on_hit_statuses:
		if status == null or not status.is_valid() or ids.has(status.id):
			push_error("Invalid or duplicate on-hit status for attack '%s'." % id)
			return false
		ids.append(status.id)
	return true


func damage_per_target(target_count: int, damage_multiplier: float = 1.0, bonus_damage: int = 0) -> int:
	var total: int = damage + bonus_damage
	var share: float = share_per_target(total, target_count) if split_damage_between_targets else float(total)
	return floori(share * damage_multiplier)


func is_parryable() -> bool:
	return aura == Aura.BLUE


func block_cost() -> int:
	match aura:
		Aura.RED:
			return RED_BLOCK_COST
		Aura.BLUE:
			return BLUE_BLOCK_COST
	return 0


func aura_color() -> Color:
	match aura:
		Aura.YELLOW:
			return Color(1.0, 0.85, 0.1)
		Aura.RED:
			return Color(1.0, 0.15, 0.1)
		Aura.BLUE:
			return Color(0.2, 0.55, 1.0)
	return Color.TRANSPARENT


func aura_label() -> String:
	match aura:
		Aura.YELLOW:
			return "Aura jaune"
		Aura.RED:
			return "Aura rouge"
		Aura.BLUE:
			return "Aura bleue"
	return "Sans aura"
