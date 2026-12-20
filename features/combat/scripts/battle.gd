class_name Battle
extends Node2D

enum EnemyMove { DOUBLE_STRIKE, HEAVY_STRIKE }

const ATTACK_STAMINA_COST: int = 10
const HERO_HEAL_AMOUNT: int = 10
const HERO_REST_STAMINA: int = 20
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
@onready var _attack_button: Button = %AttackButton
@onready var _heal_button: Button = %HealButton
@onready var _rest_button: Button = %RestButton
@onready var _end_screen: Control = %EndScreen
@onready var _end_label: Label = %EndLabel
@onready var _menu_button: Button = %MenuButton


func _ready() -> void:
	assert(hero != null and enemy != null and defense != null, "Battle needs hero, enemy and defense.")
	DefenseController.register_inputs()
	hero.hit_resolver = defense.evaluate
	_attack_button.text = "Attaquer (-%d stamina)" % ATTACK_STAMINA_COST
	_heal_button.text = "Soigner (+%d PV)" % HERO_HEAL_AMOUNT
	_rest_button.text = "Se reposer (+%d stamina)" % HERO_REST_STAMINA
	_attack_button.pressed.connect(_on_attack_pressed)
	_heal_button.pressed.connect(_on_heal_pressed)
	_rest_button.pressed.connect(_on_rest_pressed)
	_menu_button.pressed.connect(_on_menu_pressed)
	hero.stamina_changed.connect(_on_hero_stamina_changed)
	_end_screen.hide()
	_start_player_turn()


func _start_player_turn() -> void:
	_set_actions_enabled(true)
	_message_label.text = "À vous de jouer !"


func _set_actions_enabled(enabled: bool) -> void:
	_attack_button.disabled = not enabled or hero.current_stamina < ATTACK_STAMINA_COST
	_heal_button.disabled = not enabled
	_rest_button.disabled = not enabled


func _on_hero_stamina_changed(_current: int, _maximum: int) -> void:
	if not _heal_button.disabled:
		_attack_button.disabled = hero.current_stamina < ATTACK_STAMINA_COST


func _on_attack_pressed() -> void:
	if not hero.spend_stamina(ATTACK_STAMINA_COST):
		return
	_set_actions_enabled(false)
	_message_label.text = "%s attaque !" % hero.data.display_name
	await hero.strike(enemy, hero_attack)
	await _finish_player_turn()


func _on_heal_pressed() -> void:
	_set_actions_enabled(false)
	_message_label.text = "%s se soigne." % hero.data.display_name
	hero.heal(HERO_HEAL_AMOUNT)
	await hero.play_pulse(Color(0.4, 1.0, 0.5))
	await _finish_player_turn()


func _on_rest_pressed() -> void:
	_set_actions_enabled(false)
	_message_label.text = "%s se repose." % hero.data.display_name
	hero.restore_stamina(HERO_REST_STAMINA)
	await hero.play_pulse(Color(1.0, 0.9, 0.4))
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
