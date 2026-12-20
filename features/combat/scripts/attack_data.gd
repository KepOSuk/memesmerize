class_name AttackData
extends Resource

enum Aura { NONE, YELLOW, RED, BLUE }
enum Outcome { HIT, BLOCKED, DODGED, PARRIED }

const RED_BLOCK_COST: int = 30
const BLUE_BLOCK_COST: int = 10

@export var damage: int = 10
@export var power: float = 1.0
@export var aura: Aura = Aura.NONE
## Time the aura is shown before the attacker jumps, giving the player time to read it.
@export var telegraph: float = 0.0
## Scale applied to the attacker while telegraphing (makes heavy attacks look menacing).
@export var telegraph_scale: float = 1.0


func is_blockable() -> bool:
	return aura == Aura.RED or aura == Aura.BLUE


func is_parryable() -> bool:
	return aura == Aura.BLUE


func block_cost() -> int:
	return RED_BLOCK_COST if aura == Aura.RED else BLUE_BLOCK_COST


func aura_color() -> Color:
	match aura:
		Aura.YELLOW:
			return Color(1.0, 0.85, 0.1)
		Aura.RED:
			return Color(1.0, 0.15, 0.1)
		Aura.BLUE:
			return Color(0.2, 0.55, 1.0)
	return Color.TRANSPARENT
