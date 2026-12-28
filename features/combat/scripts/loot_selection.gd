class_name LootSelection
extends VBoxContainer

signal validity_changed(can_confirm: bool)

@onready var _gold_label: Label = $GoldLabel
@onready var _budget_label: Label = $BudgetLabel

var _rewards: BattleRewards
var _options: Array[CheckBox] = []


func present(rewards: BattleRewards) -> void:
	_rewards = rewards
	_gold_label.text = "+%d or · indépendant du budget" % rewards.gold
	for offer in rewards.offers:
		var option := CheckBox.new()
		option.text = "%s · %d" % [offer.item.display_name, offer.selection_value]
		option.tooltip_text = offer.item.describe()
		option.toggled.connect(_on_option_toggled)
		add_child(option)
		_options.append(option)
	_on_option_toggled(false)
	show()


func get_selected_indices() -> Array[int]:
	var indices: Array[int] = []
	for index in _options.size():
		if _options[index].button_pressed:
			indices.append(index)
	return indices


func _on_option_toggled(_pressed: bool) -> void:
	var cost: int = _rewards.selection_cost(get_selected_indices())
	var within_budget: bool = cost <= _rewards.selection_budget
	_budget_label.text = "Budget de sélection : %d / %d%s" % [
		cost, _rewards.selection_budget, "" if within_budget else " · dépassé"]
	validity_changed.emit(within_budget)
