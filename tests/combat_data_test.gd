extends SceneTree

const BATTLE := preload("res://features/combat/scenes/battle.tscn")
const WEAPON: CombatEquipment = preload("res://tests/fixtures/training_weapon.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle: Battle = BATTLE.instantiate()
	var hero := battle.hero
	var enemy: Combatant = battle.enemies[0]
	hero.data = hero.data.duplicate()
	hero.data.equipment = [WEAPON]
	enemy.data = enemy.data.duplicate()
	var combo: AttackSequence = enemy.data.enemy_moves[0]
	enemy.data.enemy_moves = [combo]
	var clock_steps: Array[Vector2] = []
	var fills: Array[Combatant] = []
	var activations: Array[CombatEquipment] = []
	var impacts: Array[AttackData] = []
	var outcomes: Array[AttackData.Outcome] = []
	battle.combat_time_advanced.connect(func(elapsed: float, total: float) -> void:
		clock_steps.append(Vector2(elapsed, total)))
	battle.atb_filled.connect(func(combatant: Combatant) -> void: fills.append(combatant))
	battle.equipment_activated.connect(func(user: Combatant, item: CombatEquipment) -> void:
		_check(user == hero, "The equipment event must identify its user.")
		activations.append(item))
	battle.attack_resolved.connect(func(attacker: Combatant, target: Combatant, attack: AttackData, outcome: AttackData.Outcome) -> void:
		_check((attacker == hero and target == enemy) or (attacker == enemy and target == hero),
			"The impact must identify its attacker and target.")
		impacts.append(attack)
		outcomes.append(outcome))
	root.add_child(battle)
	battle._atb[hero] = 0.75
	battle._atb[enemy] = 0.5
	battle._process(0.5)
	for frame in 15:
		await process_frame
	_check(clock_steps == [Vector2(0.25, 0.25)] and fills == [hero]
		and battle.get_combat_time() == 0.25,
		"Charging must stop at the hero's fill boundary and stay frozen during choice.")

	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var button: Button = grid.get_child(0)
	button.pressed.emit()
	var enemy_health: int = enemy.current_health
	_check(activations == [WEAPON] and hero.current_stamina == 56 and impacts.is_empty(),
		"The new weapon must pay its configured cost and emit activation before impact.")
	for frame in 180:
		if battle._phase != Battle.Phase.HERO_ACTION:
			break
		await process_frame
	_check(battle._phase == Battle.Phase.CHARGING and battle.get_combat_time() == 0.25,
		"The full attack animation must leave the clock frozen until charging resumes.")
	_check(impacts == [WEAPON.attack] and enemy.current_health == enemy_health - 7,
		"The resolved attack and damage must come from the test weapon resource.")

	battle._process(0.5)
	_check(clock_steps == [Vector2(0.25, 0.25), Vector2(0.25, 0.5)] and fills == [hero, enemy],
		"After charging resumes, the enemy fill must emit once at the next boundary.")
	var enemy_visual: Node2D = enemy.get_node("Visual")
	var parry_sent: bool = false
	var counter_opened: bool = false
	for frame in 300:
		if battle._phase != Battle.Phase.ENEMY_ACTION:
			break
		if impacts.size() == 2 and not parry_sent and absf(enemy_visual.rotation) > 0.1:
			var reaction := InputEventAction.new()
			reaction.action = DefenseController.ACTION_PARRY
			reaction.pressed = true
			root.push_input(reaction)
			parry_sent = true
		counter_opened = counter_opened or battle.defense._counter_open
		await process_frame
	_check(battle._phase == Battle.Phase.CHARGING and battle.get_combat_time() == 0.5
		and clock_steps.size() == 2 and activations == [WEAPON],
		"The whole enemy sequence and counter window must leave the clock frozen.")
	_check(impacts == [WEAPON.attack, combo.attacks[0], combo.attacks[1]]
		and outcomes == [AttackData.Outcome.HIT, AttackData.Outcome.HIT, AttackData.Outcome.PARRIED]
		and parry_sent and counter_opened and hero.current_stamina == 48,
		"The configured combo must resolve in order and accept a timed parry while paused.")

	battle.queue_free()
	await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Combat data and clock tests passed.")
	quit(0 if _failures.is_empty() else 1)


func _check(valid: bool, message: String) -> void:
	if not valid:
		_failures.append(message)
