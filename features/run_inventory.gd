class_name RunInventory
extends Node

var _gold: int = 0
var _items: Array[CombatEquipment] = []


func reset() -> void:
	_gold = 0
	_items.clear()


func get_gold() -> int:
	return _gold


func get_items() -> Array[CombatEquipment]:
	return _items.duplicate()


func claim(rewards: BattleRewards, indices: Array[int]) -> bool:
	if rewards == null or not rewards.is_valid():
		push_error("Récompenses de combat invalides.")
		return false
	var cost: int = rewards.selection_cost(indices)
	if cost < 0 or cost > rewards.selection_budget:
		push_warning("Sélection de loot invalide ou hors budget.")
		return false
	_gold += rewards.gold
	for index in indices:
		_items.append(rewards.offers[index].item)
	return true
