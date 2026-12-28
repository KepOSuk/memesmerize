class_name BattleRewards
extends Resource

@export_range(0, 100000, 1, "or_greater") var gold: int = 0
@export_range(0, 100000, 1, "or_greater") var selection_budget: int = 0
@export var offers: Array[LootOffer] = []


func is_valid() -> bool:
	if gold < 0 or selection_budget < 0:
		return false
	for offer in offers:
		if offer == null or offer.item == null or offer.item.id == &"" or offer.selection_value < 0:
			return false
	return true


func selection_cost(indices: Array[int]) -> int:
	var seen: Dictionary[int, bool] = {}
	var cost: int = 0
	for index in indices:
		if index < 0 or index >= offers.size() or seen.has(index):
			return -1
		seen[index] = true
		cost += offers[index].selection_value
	return cost
