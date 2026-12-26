class_name Battle
extends Node2D

enum EnemyMove { DOUBLE_STRIKE, HEAVY_STRIKE }

const TURN_PAUSE: float = 0.5
const COMBO_PAUSE: float = 0.2
const COUNTER_HINT: String = "F"

@export var hero: Combatant
@export var enemy: Combatant
@export var defense: DefenseController
@export var hero_attack: AttackData
@export var hero_counter: AttackData
@export var enemy_combo_first: AttackData
@export var enemy_combo_second: AttackData
@export var enemy_heavy: AttackData

@onready var _message_label: Label = %MessageLabel
@onready var _equipment_grid: EquipmentGrid = %EquipmentGrid
@onready var _end_screen: Control = %EndScreen
@onready var _end_label: Label = %EndLabel
@onready var _menu_button: Button = %MenuButton

var _player_turn: bool = false
var _remaining_uses: Dictionary[CombatEquipment, int] = {}


func _ready() -> void:
	assert(hero != null and enemy != null and defense != null, "Battle needs hero, enemy and defense.")
	DefenseController.register_inputs()
	hero.hit_resolver = defense.evaluate
	_menu_button.pressed.connect(_on_menu_pressed)
	_end_screen.hide()
	if not _equipment_grid.setup(hero.data.equipment):
		_end_battle("Équipement invalide")
		return
	for item in hero.data.equipment:
		_remaining_uses[item] = item.max_uses
		if item.action == CombatEquipment.Action.GUARD:
			defense.guard_available = true
	_equipment_grid.item_pressed.connect(_on_item_pressed)
	hero.stamina_changed.connect(_on_hero_stamina_changed)
	_start_player_turn()


func _start_player_turn() -> void:
	_set_actions_enabled(true)
	_message_label.text = "À vous de jouer !"


func _set_actions_enabled(enabled: bool) -> void:
	_player_turn = enabled
	for item in _remaining_uses:
		_equipment_grid.update_item(item, _can_use(item), _remaining_uses[item])


func _on_hero_stamina_changed(_current: int, _maximum: int) -> void:
	if _player_turn:
		_set_actions_enabled(true)


func _can_use(item: CombatEquipment) -> bool:
	return _player_turn and _remaining_uses.has(item) \
		and item.action != CombatEquipment.Action.GUARD \
		and (item.max_uses == 0 or _remaining_uses[item] > 0) \
		and hero.current_stamina >= item.energy_cost


func _on_item_pressed(item: CombatEquipment) -> void:
	if not _can_use(item):
		return
	if item.energy_cost > 0 and not hero.spend_stamina(item.energy_cost):
		push_error("Equipment energy cost could not be paid: %s." % item.display_name)
		return
	if item.max_uses > 0:
		_remaining_uses[item] -= 1
	_set_actions_enabled(false)
	match item.action:
		CombatEquipment.Action.ATTACK:
			_message_label.text = "%s attaque !" % hero.data.display_name
			await hero.strike(enemy, hero_attack)
		CombatEquipment.Action.RECOVER:
			_message_label.text = "%s utilise : %s." % [hero.data.display_name, item.display_name]
			if item.health_gain > 0:
				hero.heal(item.health_gain)
			hero.restore_stamina(item.energy_gain)
			var pulse := Color(0.4, 1.0, 0.5) if item.health_gain > 0 else Color(1.0, 0.9, 0.4)
			await hero.play_pulse(pulse)
	await _finish_player_turn()


func _finish_player_turn() -> void:
	if not enemy.is_alive():
		_end_battle("Victoire !")
		return
	await get_tree().create_timer(TURN_PAUSE).timeout
	await _play_enemy_turn()
	if not hero.is_alive():
		_end_battle("Défaite...")
		return
	if not enemy.is_alive():
		_end_battle("Victoire !")
		return
	_start_player_turn()


func _play_enemy_turn() -> void:
	var move: EnemyMove = EnemyMove.values().pick_random()
	defense.set_active(true)
	match move:
		EnemyMove.DOUBLE_STRIKE:
			_message_label.text = "%s enchaîne deux coups !" % enemy.data.display_name
			await enemy.strike(hero, enemy_combo_first)
			if hero.is_alive():
				await get_tree().create_timer(COMBO_PAUSE).timeout
				var outcome: AttackData.Outcome = await enemy.strike(hero, enemy_combo_second)
				if outcome == AttackData.Outcome.PARRIED:
					await _play_counter()
		EnemyMove.HEAVY_STRIKE:
			_message_label.text = "%s tente une attaque puissante !" % enemy.data.display_name
			await enemy.strike(hero, enemy_heavy)
	defense.set_active(false)
	await get_tree().create_timer(TURN_PAUSE).timeout


func _play_counter() -> void:
	defense.set_active(false)
	_message_label.text = "Contre-attaque ! (%s)" % COUNTER_HINT
	if await defense.run_counter_window():
		await hero.strike(enemy, hero_counter)


func _end_battle(text: String) -> void:
	_set_actions_enabled(false)
	_message_label.text = ""
	_end_label.text = text
	_end_screen.show()


func _on_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://features/main_menu/main_menu.tscn")
