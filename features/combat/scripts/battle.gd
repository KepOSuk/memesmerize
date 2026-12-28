class_name Battle
extends Node2D

signal combat_time_advanced(elapsed: float, total: float)
signal atb_filled(combatant: Combatant)
signal equipment_activated(user: Combatant, item: CombatEquipment)
signal attack_resolved(attacker: Combatant, target: Combatant, attack: AttackData, outcome: AttackData.Outcome)

enum Phase { SETUP, CHARGING, HERO_CHOICE, HERO_ACTION, ENEMY_ACTION, FINISHED }

const COMBO_PAUSE: float = 0.2
const COUNTER_HINT: String = "F"
const PASS_ENERGY_GAIN: int = 5
const MAX_ACTION_POINTS: int = 1
const MENU_SCENE: String = "res://features/main_menu/main_menu.tscn"

@export var hero: Combatant
@export var enemies: Array[Combatant] = []
@export var defense: DefenseController
@export var rewards: BattleRewards

@onready var _message_label: Label = %MessageLabel
@onready var _equipment_grid: EquipmentGrid = %EquipmentGrid
@onready var _pass_button: Button = %PassButton
@onready var _equipment_title: Label = %EquipmentTitle
@onready var _end_screen: Control = %EndScreen
@onready var _end_label: Label = %EndLabel
@onready var _menu_button: Button = %MenuButton
@onready var _loot_selection: LootSelection = %LootSelection
@onready var _equipment_mastery: EquipmentMasteryTracker = $"/root/EquipmentMastery"
@onready var _run_inventory: RunInventory = $"/root/SessionInventory"

var _phase: Phase = Phase.SETUP
var _fighters: Array[Combatant] = []
var _atb: Dictionary[Combatant, float] = {}
var _selected_target: Combatant
var _combat_time: float = 0.0
var _hero_action_points: int = 0
var _hero_atb_multiplier: float = 1.0
var _remaining_uses: Dictionary[CombatEquipment, int] = {}
var _equipment_layout := EquipmentLayout.new()
var _pending_rewards: BattleRewards


func _ready() -> void:
	_menu_button.pressed.connect(_on_menu_pressed)
	_loot_selection.validity_changed.connect(_on_loot_validity_changed)
	_end_screen.hide()
	if rewards != null and not rewards.is_valid():
		push_error("Récompenses de combat invalides.")
		_end_battle("Récompenses invalides")
		return
	if not _validate_combat_data():
		_end_battle("Données de combat invalides")
		return
	if not _equipment_layout.setup(hero.data.equipment):
		_end_battle("Équipement invalide")
		return
	_equipment_grid.setup(hero.data.equipment, _equipment_layout)
	DefenseController.register_inputs()
	hero.hit_resolver = defense.evaluate
	for fighter in _fighters:
		fighter.attack_resolved.connect(_on_attack_resolved.bind(fighter))
		_atb[fighter] = randf()
	for opponent in enemies:
		opponent.target_requested.connect(_on_target_requested.bind(opponent))
		opponent.died.connect(_on_enemy_died.bind(opponent))
	_select_target(enemies[0])
	for item in hero.data.equipment:
		_remaining_uses[item] = item.max_uses
		if item.action == CombatEquipment.Action.GUARD:
			defense.guard_available = true
	_equipment_grid.item_pressed.connect(_on_item_pressed)
	_equipment_grid.attack_selected.connect(_on_item_pressed)
	_equipment_grid.item_move_requested.connect(_on_item_move_requested)
	_pass_button.text = "Passer  ·  +%d énergie" % PASS_ENERGY_GAIN
	_pass_button.pressed.connect(_on_pass_pressed)
	hero.stamina_changed.connect(_on_hero_stamina_changed)
	_resume_charge()


func _validate_combat_data() -> bool:
	if hero == null or defense == null or enemies.is_empty():
		push_error("Battle needs a hero, defense and at least one enemy.")
		return false
	_fighters = [hero]
	for opponent in enemies:
		if opponent == null or _fighters.has(opponent):
			push_error("Battle enemies must be assigned and distinct.")
			return false
		_fighters.append(opponent)
		if opponent.data.enemy_moves.is_empty():
			push_error("Missing moves for %s." % opponent.data.display_name)
			return false
		for move in opponent.data.enemy_moves:
			if move == null or move.attacks.is_empty() or move.attacks.has(null):
				push_error("Invalid attack sequence for %s." % opponent.data.display_name)
				return false
			for attack in move.attacks:
				if attack.energy_cost < 0:
					push_error("Invalid energy cost for %s." % attack.display_name)
					return false
				if not attack.has_valid_hit_data():
					return false
			if move.energy_cost() > opponent.data.max_stamina:
				push_error("Attack sequence exceeds maximum energy for %s." % opponent.data.display_name)
				return false
		if opponent.data.enemy_recover_energy <= 0 or opponent.etd == null:
			push_error("Invalid energy recovery or ETD profile for %s." % opponent.data.display_name)
			return false
	for fighter in _fighters:
		var duration: float = fighter.data.atb_fill_seconds
		if not is_finite(duration) or duration <= 0.0:
			push_error("Invalid ATB duration for %s." % fighter.data.display_name)
			return false
	var equipment_ids: Array[StringName] = []
	for item in hero.data.equipment:
		if item == null:
			continue
		if item.id.is_empty() or equipment_ids.has(item.id) or item.energy_cost < 0 \
				or item.action_point_cost < 0 or item.action_point_cost > MAX_ACTION_POINTS:
			push_error("Invalid equipment ID or costs: %s." % item.display_name)
			return false
		equipment_ids.append(item.id)
		if item.action != CombatEquipment.Action.ATTACK:
			if not item.alternative_attacks.is_empty():
				push_error("Only attack equipment can offer alternative attacks: %s." % item.display_name)
				return false
			continue
		if not _validate_equipment_attacks(item):
			return false
	return hero.data.counter_attack == null or hero.data.counter_attack.has_valid_hit_data()


func _validate_equipment_attacks(item: CombatEquipment) -> bool:
	var attacks: Array[AttackData] = [item.attack]
	attacks.append_array(item.alternative_attacks)
	var ids: Array[StringName] = []
	for attack in attacks:
		if attack == null or attack.id.is_empty() or ids.has(attack.id) or attack.energy_cost < 0 \
				or not is_finite(attack.next_atb_multiplier * hero.data.atb_fill_seconds) \
				or attack.next_atb_multiplier < 1.0 \
				or attack.combo_hits < 1 or attack.combo_hits > 3 \
				or (attack.combo_hits > 1 and (hero.data.attack_frames == null or attack.stationary \
				or attack.target_scope != AttackData.TargetScope.SINGLE)):
			push_error("Invalid attack options for equipment: %s." % item.display_name)
			return false
		if not attack.has_valid_hit_data():
			return false
		ids.append(attack.id)
	return true


func get_combat_time() -> float:
	return _combat_time


func get_hero_action_points() -> int:
	return _hero_action_points


func _process(delta: float) -> void:
	if _phase != Phase.CHARGING:
		return
	var elapsed: float = delta
	for fighter in _fighters:
		if fighter.is_alive():
			elapsed = minf(elapsed, _time_to_fill(fighter))
	var newly_full: Array[Combatant] = []
	for fighter in _fighters:
		if not fighter.is_alive():
			continue
		var was_full: bool = _atb[fighter] == 1.0
		if elapsed >= _time_to_fill(fighter):
			_atb[fighter] = 1.0
			if not was_full:
				newly_full.append(fighter)
		else:
			_atb[fighter] += elapsed / _atb_duration(fighter)
		fighter.set_atb_progress(_atb[fighter])
	if elapsed > 0.0:
		_combat_time += elapsed
		for fighter in _fighters:
			fighter.advance_combat_time(elapsed)
		if hero.is_alive() and enemies.any(func(enemy: Combatant) -> bool: return enemy.is_alive()):
			for item in _equipment_layout.advance(elapsed):
				var before: int = hero.current_stamina
				hero.restore_stamina(item.energy_gain)
				var gained: int = hero.current_stamina - before
				if gained > 0:
					hero.show_popup("%s +%d énergie" % [item.display_name, gained], Color("#ffd079"))
				_activate_equipment(item)
		combat_time_advanced.emit(elapsed, _combat_time)
		if _check_battle_end():
			return
	for fighter in newly_full:
		if fighter.is_alive():
			if fighter == hero:
				_hero_action_points = MAX_ACTION_POINTS
				_hero_atb_multiplier = 1.0
			atb_filled.emit(fighter)
	var actor: Combatant
	for fighter in _fighters:
		if fighter.is_alive() and _atb[fighter] == 1.0:
			actor = fighter
			break
	if actor == hero:
		_set_phase(Phase.HERO_CHOICE)
		_message_label.text = "Choisissez une cible et une action." if enemies.size() > 1 \
			else "Prêt ! Choisissez une action."
	elif actor != null:
		_play_enemy_turn(actor)


func _time_to_fill(fighter: Combatant) -> float:
	return (1.0 - _atb[fighter]) * _atb_duration(fighter)


func _atb_duration(fighter: Combatant) -> float:
	return fighter.data.atb_fill_seconds * (_hero_atb_multiplier if fighter == hero else 1.0)


func _reset_atb(fighter: Combatant) -> void:
	_atb[fighter] = 0.0
	fighter.set_atb_progress(0.0)


func _resume_charge() -> void:
	_message_label.text = "Jauges ATB en charge…"
	_set_phase(Phase.CHARGING)


func _set_phase(next: Phase) -> void:
	print("[Combat] %s -> %s" % [Phase.keys()[_phase], Phase.keys()[next]])
	_phase = next
	set_process(_phase == Phase.CHARGING)
	_equipment_grid.set_rearrangement_enabled(_phase == Phase.HERO_CHOICE)
	for opponent in enemies:
		if opponent != null:
			opponent.set_targetable(_phase == Phase.HERO_CHOICE and opponent.is_alive())
	_refresh_actions()


func _on_target_requested(opponent: Combatant) -> void:
	if _phase == Phase.HERO_CHOICE and opponent.is_alive():
		_select_target(opponent)


func _select_target(opponent: Combatant) -> void:
	if _selected_target != null:
		_selected_target.set_selected_target(false)
	_selected_target = opponent
	if _selected_target != null:
		_selected_target.set_selected_target(true)


func _living_enemies() -> Array[Combatant]:
	return enemies.filter(func(opponent: Combatant) -> bool: return opponent.is_alive())


func _on_enemy_died(opponent: Combatant) -> void:
	_reset_atb(opponent)
	opponent.set_targetable(false)
	if opponent == _selected_target:
		var survivors: Array[Combatant] = _living_enemies()
		_select_target(null if survivors.is_empty() else survivors[0])


func _refresh_actions() -> void:
	_pass_button.disabled = _phase != Phase.HERO_CHOICE
	_equipment_title.text = "Équipement · %d/%d PA" % [_hero_action_points, MAX_ACTION_POINTS]
	for item in _remaining_uses:
		var default_available: bool = _can_use(item)
		var available: Array[AttackData] = []
		if not item.alternative_attacks.is_empty():
			if default_available:
				available.append(item.attack)
			for attack in item.alternative_attacks:
				if _can_use(item, attack):
					available.append(attack)
		_equipment_grid.update_item(item, default_available or not available.is_empty(), _remaining_uses[item])
		_equipment_grid.update_attack_menu(item, available)


func _on_hero_stamina_changed(_current: int, _maximum: int) -> void:
	if _phase == Phase.HERO_CHOICE:
		_refresh_actions()


func _can_use(item: CombatEquipment, attack: AttackData = null) -> bool:
	return _phase == Phase.HERO_CHOICE and _remaining_uses.has(item) \
		and item.action != CombatEquipment.Action.GUARD \
		and item.action != CombatEquipment.Action.TIMED_RECOVER \
		and (item.action != CombatEquipment.Action.ATTACK or _selected_target != null) \
		and (item.max_uses == 0 or _remaining_uses[item] > 0) \
		and (attack == null or (item.action == CombatEquipment.Action.ATTACK \
			and (attack == item.attack or item.alternative_attacks.has(attack)))) \
		and _hero_action_points >= item.action_point_cost \
		and hero.can_spend_stamina(item.get_energy_cost(attack))


func _on_item_move_requested(item: CombatEquipment, origin: Vector2i) -> void:
	if _phase != Phase.HERO_CHOICE:
		return
	if not _equipment_layout.move(item, origin):
		_message_label.text = "Emplacement indisponible. Choisissez une case libre."
		return
	_equipment_grid.finish_move()
	_message_label.text = "Équipement réorganisé. Choisissez une action."
	_refresh_actions()


func _activate_equipment(item: CombatEquipment) -> void:
	var bonus: int = _equipment_layout.activation_energy(item)
	if bonus > 0:
		var before: int = hero.current_stamina
		hero.restore_stamina(bonus)
		if hero.current_stamina > before:
			hero.show_popup("Synergie +%d énergie" % (hero.current_stamina - before), Color("#ffd079"))
	equipment_activated.emit(hero, item)


func _on_item_pressed(item: CombatEquipment, selected: AttackData = null) -> void:
	if not _can_use(item, selected):
		return
	var attack: AttackData = item.attack if selected == null else selected
	if not hero.spend_stamina(item.get_energy_cost(selected)):
		push_error("Equipment energy cost could not be paid: %s." % item.display_name)
		return
	_hero_action_points -= item.action_point_cost
	if item.action == CombatEquipment.Action.ATTACK:
		_hero_atb_multiplier = attack.next_atb_multiplier
	if item.max_uses > 0:
		_remaining_uses[item] -= 1
	_begin_hero_action()
	_equipment_mastery.record_use(item.id)
	print("[Combat] %s : %s" % [hero.data.display_name, item.display_name])
	var damage_bonus: int = _equipment_layout.damage_bonus(item)
	_activate_equipment(item)
	if item.consumed_when_empty and _remaining_uses[item] == 0:
		_equipment_layout.remove(item)
		_refresh_actions()
	match item.action:
		CombatEquipment.Action.ATTACK:
			_message_label.text = "%s : %s !" % [hero.data.display_name, attack.display_name]
			if attack.target_scope == AttackData.TargetScope.ALL_ENEMIES:
				var targets: Array[Combatant] = _living_enemies()
				targets.erase(_selected_target)
				targets.push_front(_selected_target)
				await hero.strike_group(targets, attack, damage_bonus)
			else:
				await hero.strike(_selected_target, attack, damage_bonus)
		CombatEquipment.Action.RECOVER:
			_message_label.text = "%s utilise : %s." % [hero.data.display_name, item.display_name]
			if item.health_gain > 0:
				hero.heal(item.health_gain)
			hero.restore_stamina(item.energy_gain)
			var pulse := Color(0.4, 1.0, 0.5) if item.health_gain > 0 else Color(1.0, 0.9, 0.4)
			await hero.play_pulse(pulse)
	_finish_action()


func _on_pass_pressed() -> void:
	if _phase != Phase.HERO_CHOICE:
		return
	_begin_hero_action()
	_message_label.text = "%s reprend son souffle." % hero.data.display_name
	print("[Combat] ", _message_label.text)
	hero.restore_stamina(PASS_ENERGY_GAIN)
	await hero.play_pulse(Color(1.0, 0.9, 0.4))
	_finish_action()


func _begin_hero_action() -> void:
	_reset_atb(hero)
	_set_phase(Phase.HERO_ACTION)


func _finish_action() -> void:
	if not _check_battle_end():
		_resume_charge()


func _check_battle_end() -> bool:
	if not hero.is_alive():
		_end_battle("Défaite...")
		return true
	for enemy in enemies:
		if enemy.is_alive():
			return false
	if _phase != Phase.FINISHED and rewards != null:
		_pending_rewards = rewards
		_loot_selection.present(rewards)
		_menu_button.text = "Valider le loot et revenir au menu"
	_end_battle("Victoire !")
	return true


func _play_enemy_turn(enemy: Combatant) -> void:
	_reset_atb(enemy)
	_set_phase(Phase.ENEMY_ACTION)
	var available: Array[AttackSequence] = enemy.data.enemy_moves.filter(
		func(move: AttackSequence) -> bool: return enemy.can_spend_stamina(move.energy_cost()))
	if available.is_empty():
		_message_label.text = "%s reprend son souffle." % enemy.data.display_name
		print("[Combat] ", _message_label.text)
		enemy.restore_stamina(enemy.data.enemy_recover_energy)
		await enemy.play_pulse(Color(1.0, 0.9, 0.4))
		_finish_action()
		return
	var move: AttackSequence = available.pick_random()
	defense.set_active(true)
	_message_label.text = "%s %s" % [enemy.data.display_name, move.announcement]
	print("[Combat] ", _message_label.text)
	var outcome: AttackData.Outcome = AttackData.Outcome.HIT
	for index in move.attacks.size():
		if not hero.is_alive():
			break
		if index > 0:
			await get_tree().create_timer(COMBO_PAUSE).timeout
		var attack: AttackData = move.attacks[index]
		if not enemy.spend_stamina(attack.energy_cost):
			push_error("Enemy energy cost could not be paid: %s." % attack.display_name)
			break
		outcome = await enemy.strike(hero, attack)
	if outcome == AttackData.Outcome.PARRIED and hero.data.counter_attack != null:
		await _play_counter(enemy)
	defense.set_active(false)
	_finish_action()


func _play_counter(enemy: Combatant) -> void:
	defense.set_active(false)
	_message_label.text = "Contre-attaque ! (%s)" % COUNTER_HINT
	print("[Combat] ", _message_label.text)
	if await defense.run_counter_window():
		await hero.strike(enemy, hero.data.counter_attack)


func _on_attack_resolved(target: Combatant, attack: AttackData, outcome: AttackData.Outcome, attacker: Combatant) -> void:
	attack_resolved.emit(attacker, target, attack, outcome)


func _end_battle(text: String) -> void:
	_set_phase(Phase.FINISHED)
	print("[Combat] ", text)
	_message_label.text = ""
	_end_label.text = text
	_end_screen.show()


func _on_loot_validity_changed(can_confirm: bool) -> void:
	_menu_button.disabled = not can_confirm


func _on_menu_pressed() -> void:
	if _phase != Phase.FINISHED or _menu_button.disabled:
		return
	if _pending_rewards != null:
		if not _run_inventory.claim(_pending_rewards, _loot_selection.get_selected_indices()):
			return
		_pending_rewards = null
		_loot_selection.hide()
		_menu_button.text = "Menu principal"
	var error: Error = get_tree().change_scene_to_file(MENU_SCENE)
	if error != OK:
		push_error("Impossible de revenir au menu : %s." % error_string(error))
