class_name LootSelection
extends VBoxContainer

signal placement_pending(pending: bool)

const DRAG_HINT: String = "Glisser une offre vers une grille · R pour pivoter"

@onready var _gold_label: Label = $GoldLabel
@onready var _budget_label: Label = $BudgetLabel
@onready var _hint: Label = $Hint
@onready var _offer_list: VBoxContainer = %LootOffers
@onready var _equipment_grid: EquipmentGrid = %LootEquipment
@onready var _bag_grid: EquipmentGrid = %LootBag

var _rewards: BattleRewards
var _inventory: RunInventory
var _equipment: EquipmentLayout
var _bag: EquipmentLayout
var _offers: Array[CombatEquipment] = []
var _buttons: Array[Button] = []
var _placement := EquipmentPlacement.new()


func _ready() -> void:
	_placement.can_displace = _is_offer
	_placement.accepts_new_item = _can_add_offer
	_placement.changed.connect(_refresh)
	_equipment_grid.configure_drag(_placement, _is_offer)
	_bag_grid.configure_drag(_placement, _is_offer)


func present(rewards: BattleRewards, inventory: RunInventory) -> bool:
	_inventory = inventory
	_equipment = inventory.get_equipment().copy()
	_bag = inventory.get_bag().copy()
	if _equipment == null or _bag == null:
		return false
	_rewards = rewards
	_gold_label.text = "+%d or · indépendant du budget" % rewards.gold
	for drop in rewards.materials:
		_gold_label.text += "\n+%d %s" % [drop.amount, drop.display_name]
	for id in rewards.trinket_ids:
		var trinket: TrinketData = inventory.reward_profile.definition(id)
		if trinket == null:
			push_error("Babiole inconnue en récompense : %s." % id)
			return false
		if inventory.reward_profile.rank(id) == 0:
			_gold_label.text += "\nBabiole obtenue : %s" % trinket.display_name
	for index in rewards.offers.size():
		var item: CombatEquipment = rewards.offers[index].item.duplicate()
		var button := Button.new()
		button.icon = item.icon
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 32)
		button.custom_minimum_size.y = 42
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.set_drag_forwarding(func(_pos: Vector2) -> Variant:
			if _placement.held_item != null or _location(item) != null:
				return null
			return EquipmentGrid.start_drag(button, item, 0, _placement),
			Callable(), Callable())
		button.pressed.connect(_remove_offer.bind(item))
		_offer_list.add_child(button)
		_offers.append(item)
		_buttons.append(button)
	_refresh(DRAG_HINT)
	show()
	return true


func get_placements() -> Array[RunInventory.LootPlacement]:
	var result: Array[RunInventory.LootPlacement] = []
	for index in _offers.size():
		var item: CombatEquipment = _offers[index]
		var location: EquipmentLayout = _location(item)
		if location != null:
			result.append(RunInventory.LootPlacement.new(index, location == _bag,
				location.placement(item).position, location.rotation(item)))
	return result


func _is_offer(item: CombatEquipment) -> bool:
	return _offers.has(item)


func _location(item: CombatEquipment) -> EquipmentLayout:
	if _bag.has_item(item):
		return _bag
	if _equipment.has_item(item):
		return _equipment
	return null


func _selected_cost() -> int:
	var indices: Array[int] = []
	var bag: EquipmentLayout = _placement.view_of(_bag)
	var equipment: EquipmentLayout = _placement.view_of(_equipment)
	for index in _offers.size():
		var item: CombatEquipment = _offers[index]
		if bag.has_item(item) or equipment.has_item(item) or _placement.held_item == item:
			indices.append(index)
	return _rewards.selection_cost(indices)


func _can_add_offer(item: CombatEquipment) -> bool:
	var index: int = _offers.find(item)
	if index < 0:
		push_error("Objet absent des offres de loot.")
		return false
	return _selected_cost() + _rewards.offers[index].selection_value <= _rewards.selection_budget


func _remove_offer(item: CombatEquipment) -> void:
	var location: EquipmentLayout = _location(item)
	if location == null or _placement.held_item != null:
		return
	location.remove(item)
	_refresh(DRAG_HINT)


func _refresh(hint: String) -> void:
	_budget_label.text = "Budget de sélection : %d / %d" % [_selected_cost(), _rewards.selection_budget]
	_hint.text = hint
	var pending: bool = _placement.held_item != null
	placement_pending.emit(pending)
	for index in _offers.size():
		var item: CombatEquipment = _offers[index]
		var placed: bool = _location(item) != null
		_buttons[index].disabled = pending
		_buttons[index].text = "%s · %d%s" % [
			item.display_name, _rewards.offers[index].selection_value, " · Retirer" if placed else ""]
		_buttons[index].tooltip_text = "Cliquer pour retirer du choix" if placed else item.description
	_show_grid(_equipment_grid, _equipment)
	_show_grid(_bag_grid, _bag)


func _show_grid(grid: EquipmentGrid, layout: EquipmentLayout) -> void:
	var items: Array[CombatEquipment] = _placement.view_of(layout).items()
	grid.setup(items, layout, true)
	for item in items:
		grid.update_item(item, true, item.max_uses if _is_offer(item) else _inventory.uses_left(item))
