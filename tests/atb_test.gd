extends SceneTree

const BATTLE := preload("res://features/combat/scenes/battle.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle: Battle = BATTLE.instantiate()
	var hero := battle.hero
	var enemy: Combatant = battle.enemies[0]
	var enemy_attack := AttackData.new()
	enemy_attack.damage = 1
	var move := AttackSequence.new()
	move.attacks = [enemy_attack]
	enemy.data = enemy.data.duplicate()
	enemy.data.enemy_moves = [move]
	var fills: Array[Combatant] = []
	battle.atb_filled.connect(func(combatant: Combatant) -> void: fills.append(combatant))
	root.add_child(battle)
	var pass_button: Button = battle.get_node("%PassButton")
	var initial_hero: float = battle._atb[hero]
	var initial_enemy: float = battle._atb[enemy]
	_check(initial_hero >= 0.0 and initial_hero <= 1.0 and initial_enemy >= 0.0 and initial_enemy <= 1.0,
		"Initial ATB values must be normalized.")
	_check(pass_button.disabled, "Actions start disabled before either gauge has charged.")

	battle._atb[hero] = 0.0
	battle._atb[enemy] = 0.0
	battle._process(0.99)
	_check(pass_button.disabled and is_equal_approx(battle._atb[hero], 0.99),
		"A gauge starting from zero must not fill in less than one second.")
	battle._process(0.011)
	_check(not pass_button.disabled and battle._atb[hero] == 1.0 and battle._atb[enemy] == 1.0,
		"After one second both gauges must be full, and the hero wins an exact tie.")
	_check(fills == [hero, enemy], "Both fills must be emitted once on an exact tie.")

	hero.spend_stamina(20)
	var health_before: int = hero.current_health
	for frame in 90:
		await process_frame
	_check(battle._atb[enemy] == 1.0 and not pass_button.disabled and hero.current_health == health_before,
		"Wait mode must freeze the enemy while the hero is choosing.")

	pass_button.pressed.emit()
	_check(hero.current_stamina == 45 and pass_button.disabled and battle._atb[hero] == 0.0,
		"Pass must spend the hero's ATB and recover exactly five energy.")
	for frame in 6:
		await process_frame
	_check(battle._atb[enemy] == 1.0 and battle._atb[hero] == 0.0,
		"Neither gauge may charge during the pass animation.")
	for frame in 300:
		if hero.current_health < health_before:
			break
		await process_frame
	_check(hero.current_health < health_before and battle._atb[enemy] == 0.0
		and battle._atb[hero] < 1.0 and pass_button.disabled,
		"The enemy must act on its own full gauge, before the hero recharges.")
	_check(fills == [hero, enemy] and is_equal_approx(battle.get_combat_time(), 1.0),
		"A gauge already full after a tie must act without another fill event or a clock advance.")

	battle.queue_free()
	await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("ATB tests passed.")
	quit(0 if _failures.is_empty() else 1)


func _check(valid: bool, message: String) -> void:
	if not valid:
		_failures.append(message)
