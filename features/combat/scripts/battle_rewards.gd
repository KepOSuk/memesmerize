class_name BattleRewards
extends Resource

@export_range(0, 100000, 1, "or_greater") var gold: int = 0
@export_range(0, 100000, 1, "or_greater") var selection_budget: int = 0
@export var offers: Array[LootOffer] = []
@export var trinket_ids: Array[StringName] = []
@export var materials: Array[MaterialDrop] = []


func is_valid() -> bool:
	if gold < 0 or selection_budget < 0:
		return false
	for offer in offers:
		if offer == null or offer.item == null or offer.item.id == &"" or offer.item.icon == null \
				or offer.item.footprint.size.x <= 0 or offer.item.footprint.size.y <= 0 \
				or offer.selection_value < 0 or not (offer.chance >= 0.0 and offer.chance <= 1.0):
			return false
	for drop in materials:
		if drop == null or drop.id == &"" or drop.display_name.strip_edges().is_empty() \
				or drop.amount <= 0 or not (drop.chance >= 0.0 and drop.chance <= 1.0):
			return false
	return true


func roll(loadout: TrinketLoadout) -> BattleRewards:
	var result := BattleRewards.new()
	result.gold = gold
	result.selection_budget = selection_budget
	result.trinket_ids = trinket_ids.duplicate()
	for offer in offers:
		if _roll_chance(loadout.offer_chance(offer.item.tags, offer.chance)):
			result.offers.append(offer)
	for drop in materials:
		if _roll_chance(loadout.material_chance(drop.id, drop.chance)):
			result.materials.append(drop)
	return result


func _roll_chance(chance: float) -> bool:
	return chance >= 1.0 or (chance > 0.0 and randf() < chance)


func selection_cost(indices: Array[int]) -> int:
	var seen: Dictionary[int, bool] = {}
	var cost: int = 0
	for index in indices:
		if index < 0 or index >= offers.size() or seen.has(index):
			return -1
		seen[index] = true
		cost += offers[index].selection_value
	return cost
