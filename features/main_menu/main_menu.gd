extends Control

const BATTLE_SCENE: String = "res://features/combat/scenes/battle.tscn"

@onready var _inventory_summary: Label = %InventorySummary
@onready var _run_inventory: RunInventory = $"/root/SessionInventory"


func _ready() -> void:
	var items: Array[CombatEquipment] = _run_inventory.get_items()
	if _run_inventory.get_gold() == 0 and items.is_empty():
		return
	var names: PackedStringArray = []
	for item in items:
		names.append(item.display_name)
	_inventory_summary.text = "Bourse : %d or\nLoot en réserve : %s" % [
		_run_inventory.get_gold(), "aucun" if names.is_empty() else ", ".join(names)]
	_inventory_summary.show()


func _on_new_game_pressed(scene_path: String = BATTLE_SCENE) -> void:
	var error: Error = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("Impossible de lancer le combat : %s." % error_string(error))
		return
	_run_inventory.reset()


func _on_quit_pressed() -> void:
	get_tree().quit()
