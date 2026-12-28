class_name AttackSequence
extends Resource

## Announcement following the attacker's name.
@export var announcement: String
@export var attacks: Array[AttackData] = []


func energy_cost() -> int:
	var total: int = 0
	for attack in attacks:
		total += attack.energy_cost
	return total
