extends Control

const BATTLE_SCENE: String = "res://features/combat/scenes/battle.tscn"
const HERO_DATA: CombatantData = preload("res://features/combat/resources/hero_data.tres")

@onready var _inventory_summary: Label = %InventorySummary
@onready var _run_inventory: RunInventory = $"/root/SessionInventory"
@onready var _equipment_grid: EquipmentGrid = %EquippedItems
@onready var _bag_grid: EquipmentGrid = %BagItems
@onready var _preparation_hint: Label = %PreparationHint
@onready var _map_position: Label = %MapPosition
@onready var _map_message: Label = %MapMessage
@onready var _visit_buttons: Array[Button] = [%FirstStop, %SecondStop]
@onready var _buy_heal: Button = %BuyHeal
@onready var _trinket_picker: MenuButton = %TrinketPicker

var _placement := EquipmentPlacement.new()


func _ready() -> void:
	_equipment_grid.configure_drag(_placement)
	_bag_grid.configure_drag(_placement)
	_placement.changed.connect(_on_placement_changed)
	for index in _visit_buttons.size():
		_visit_buttons[index].pressed.connect(_on_map_stop_pressed.bind(index))
	_buy_heal.text = "Acheter un soin (+%d PV · %d or)" % [RunMap.HEAL_AMOUNT, RunMap.HEAL_PRICE]
	var popup: PopupMenu = _trinket_picker.get_popup()
	popup.hide_on_checkable_item_selection = false
	popup.index_pressed.connect(_on_trinket_pressed)
	_refresh_menu()


func _refresh_menu() -> void:
	var has_equipment: bool = _run_inventory.get_equipment() != null
	var has_map: bool = _run_inventory.has_map()
	var choices: Array[RunMap.Stop] = _run_inventory.get_map_choices()
	_inventory_summary.visible = has_equipment
	_inventory_summary.text = "Bourse : %d or" % _run_inventory.get_gold()
	if has_map:
		_inventory_summary.text += "  ·  PV : %d/%d" % [_run_inventory.get_health(), _run_inventory.get_max_health()]
	if has_equipment:
		_inventory_summary.text += "  ·  Jokers : %d/%d" % [
			_run_inventory.get_death_jokers(), RunInventory.DEFAULT_DEATH_JOKERS]
	%ContinueButton.visible = has_equipment and not has_map
	%NewGameButton.visible = choices.is_empty()
	%DuoButton.visible = choices.is_empty()
	%TrioButton.visible = choices.is_empty()
	%RunMap.visible = has_map
	%Preparation.visible = has_equipment
	_refresh_trinkets()
	if has_equipment:
		_refresh_preparation()
	if not has_map:
		return
	var stop: RunMap.Stop = _run_inventory.get_map_stop()
	_map_position.text = "Carte · %s" % RunMap.title(stop)
	_map_message.text = _run_inventory.get_map_message()
	_map_message.visible = not _map_message.text.is_empty()
	for index in _visit_buttons.size():
		var button: Button = _visit_buttons[index]
		button.visible = index < choices.size()
		if button.visible:
			button.text = RunMap.title(choices[index])
	_buy_heal.visible = stop == RunMap.Stop.MERCHANT
	_buy_heal.disabled = not _run_inventory.can_buy_map_heal()


func _refresh_preparation() -> void:
	_show_items(_equipment_grid, _run_inventory.get_equipment())
	_show_items(_bag_grid, _run_inventory.get_bag())


func _refresh_trinkets() -> void:
	var collection: RewardProfile = _run_inventory.reward_profile
	var owned: Array[StringName] = collection.owned()
	_trinket_picker.visible = not owned.is_empty()
	var popup: PopupMenu = _trinket_picker.get_popup()
	popup.clear()
	var featured: PackedStringArray = collection.featured()
	for id in owned:
		var data: TrinketData = collection.definition(id)
		var text: String = "%s · niv. %d" % [data.display_name, collection.rank(id)]
		if String(id) in featured:
			text += " · %s +%d %% (loot)" % [String(data.featured_material).capitalize(), data.material_chance_percent]
		popup.add_check_item(text)
		var index: int = popup.item_count - 1
		popup.set_item_metadata(index, String(id))
		popup.set_item_tooltip(index, data.description)
	_update_trinket_checks()


func _on_trinket_pressed(index: int) -> void:
	var collection: RewardProfile = _run_inventory.reward_profile
	var selected: PackedStringArray = collection.selected()
	var id: String = _trinket_picker.get_popup().get_item_metadata(index)
	var existing: int = selected.find(id)
	if existing >= 0:
		selected.remove_at(existing)
	else:
		selected.append(id)
	if collection.set_selected(selected):
		_update_trinket_checks()


func _update_trinket_checks() -> void:
	var selected: PackedStringArray = _run_inventory.reward_profile.selected()
	var popup: PopupMenu = _trinket_picker.get_popup()
	_trinket_picker.text = "Babioles · prochaine run (%d/%d)" % [selected.size(), RewardProfile.SLOT_COUNT]
	for index in popup.item_count:
		var equipped: bool = popup.get_item_metadata(index) in selected
		popup.set_item_checked(index, equipped)
		popup.set_item_disabled(index, not equipped and selected.size() >= RewardProfile.SLOT_COUNT)


func _show_items(grid: EquipmentGrid, layout: EquipmentLayout) -> void:
	var items: Array[CombatEquipment] = _placement.view_of(layout).items()
	grid.setup(items, layout, true)
	for item in items:
		grid.update_item(item, true, _run_inventory.uses_left(item))


func _on_placement_changed(message: String) -> void:
	_refresh_preparation()
	_preparation_hint.text = message
	if _placement.held_item == null:
		_run_inventory.save_checkpoint()


func _on_new_game_pressed(scene_path: String = BATTLE_SCENE) -> void:
	if _open_battle(scene_path):
		_run_inventory.start_new_run(scene_path)


func _on_continue_pressed() -> void:
	_open_battle(_run_inventory.get_encounter())


func _on_start_map_pressed() -> void:
	if _run_inventory.start_map(HERO_DATA):
		_preparation_hint.text = "Glisser pour déplacer · R pour pivoter."
		_refresh_menu()


func _on_map_stop_pressed(index: int) -> void:
	var choices: Array[RunMap.Stop] = _run_inventory.get_map_choices()
	if index >= choices.size():
		push_warning("Ce chemin n'est plus disponible.")
		return
	var stop: RunMap.Stop = choices[index]
	var scene_path: String = RunMap.encounter(stop)
	if not scene_path.is_empty():
		if _open_battle(scene_path):
			_run_inventory.choose_map_stop(stop)
	elif _run_inventory.choose_map_stop(stop):
		_refresh_menu()


func _on_buy_heal_pressed() -> void:
	if _run_inventory.buy_map_heal():
		_refresh_menu()


func _open_battle(scene_path: String) -> bool:
	var error: Error = get_tree().change_scene_to_file(scene_path)
	if error != OK:
		push_error("Impossible de lancer le combat : %s." % error_string(error))
		return false
	return true


func _on_quit_pressed() -> void:
	get_tree().quit()
