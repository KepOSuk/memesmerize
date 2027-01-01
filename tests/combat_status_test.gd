extends SceneTree

const DUEL: PackedScene = preload("res://features/combat/scenes/battle.tscn")
const HEAVY: AttackData = preload("res://features/combat/resources/goblin_heavy.tres")
const BLIND_STRIKE: AttackData = preload("res://features/combat/resources/hero_stabilize.tres")
const BURN_STRIKE: AttackData = preload("res://features/combat/resources/goblin_double_second.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_check_precision_and_defense()
	_check_status_lifecycle()
	await _check_defense_hints()
	await _check_battle_clock()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Combat status tests passed.")
	quit(0 if _failures.is_empty() else 1)


func _duel() -> Battle:
	var battle: Battle = DUEL.instantiate()
	root.add_child(battle)
	battle.set_process(false)
	return battle


func _check_precision_and_defense() -> void:
	var battle: Battle = _duel()
	var hero: Combatant = battle.hero
	var enemy: Combatant = battle.enemies[0]
	var between_thresholds: int = -1
	for candidate in 256:
		seed(candidate)
		var roll: float = randf()
		if roll >= 0.84 and roll < 0.9:
			between_thresholds = candidate
			break
	_check(between_thresholds >= 0, "A seeded roll must distinguish 84% from 90%.")
	seed(between_thresholds)
	battle.defense.set_active(true)
	Input.action_press(DefenseController.ACTION_GUARD)
	_check(hero.receive_attack(HEAVY, -1.0, 1, enemy) == AttackData.Outcome.BLOCKED
		and hero.current_health == hero.data.max_health and hero.current_stamina == 30,
		"A real block must stop a roll that would hit and still pay the guard cost.")
	Input.action_release(DefenseController.ACTION_GUARD)
	battle.defense.set_active(false)
	_check(hero.receive_attack(HEAVY, -1.0, 1, enemy) == AttackData.Outcome.HIT,
		"A successful defense must not consume the seeded accuracy roll.")

	for hit in 4:
		enemy.receive_attack(BLIND_STRIKE, 1.0)
	_check(is_equal_approx(enemy.get_attack_accuracy(HEAVY), 0.84)
		and is_equal_approx(hero.get_attack_accuracy(HEAVY), 0.9),
		"Blindness must cap at three stacks and affect only the blinded attacker.")
	var attack: AttackData = HEAVY.duplicate()
	attack.on_hit_statuses = BURN_STRIKE.on_hit_statuses
	var health: int = hero.current_health
	seed(between_thresholds)
	_check(hero.receive_attack(attack, -1.0, 1, enemy) == AttackData.Outcome.MISSED
		and hero.current_health == health and not hero.remove_status(&"burn"),
		"An undefended accuracy miss must apply neither damage nor on-hit statuses.")
	attack.accuracy = 0.0
	attack.etd_gain = 500.0
	var etd_progress: float = enemy.etd.gauge
	_check(enemy.receive_attack(attack, 1.0) == AttackData.Outcome.MISSED
		and enemy.etd.gauge == etd_progress, "A missed attack must not advance ETD.")
	enemy.advance_combat_time(3.0)
	_check(is_equal_approx(enemy.get_attack_accuracy(HEAVY), 0.9),
		"Blindness must stop reducing accuracy at expiration.")
	battle.free()


func _check_status_lifecycle() -> void:
	var battle: Battle = _duel()
	var hero: Combatant = battle.hero
	var hud: CombatantHud = hero.get_node("%Hud")
	var attack: AttackData = BURN_STRIKE.duplicate()
	attack.damage = 0
	hero.receive_attack(attack, -1.0)
	hero.advance_combat_time(0.75)
	_check(hero.current_health == 100, "Burn must wait until its first tick.")
	hero.receive_attack(attack, -1.0)
	hero.receive_attack(attack, -1.0)
	hero.advance_combat_time(0.25)
	var badge: Panel = hud._status_icons.get(&"burn")
	_check(hud._status_icons.size() == 1 and badge != null
		and badge.get_node("Count").text == "2" and badge.tooltip_text.contains("4 PV")
		and badge.tooltip_text.contains("2.8 s"), "The HUD must show one icon, its capped stacks and the current effect and duration.")
	_check(hero.current_health == 96, "Refreshing capped burn must not restart its tick timer.")
	hero.advance_combat_time(4.0)
	_check(hero.current_health == 88 and not hero.remove_status(&"burn"),
		"Burn must tick only up to the refreshed expiry, even across a long advance.")
	_check(not hud.has_statuses(), "An expired status must disappear from the HUD.")
	hero.receive_attack(attack, -1.0)
	_check(hero.remove_status(&"burn"), "An active status must be removable by id.")
	_check(not hud.has_statuses(), "A manually removed status must disappear from the HUD.")
	hero.advance_combat_time(1.0)
	_check(hero.current_health == 88, "A removed status cannot tick.")

	hero.data = hero.data.duplicate()
	hero.data.status_immunities.append(&"burn")
	_check(hero.receive_attack(BURN_STRIKE, -1.0) == AttackData.Outcome.HIT
		and hero.current_health == 70 and not hero.remove_status(&"burn"),
		"Immunity must reject the status without preventing a successful impact's direct damage.")
	battle.free()


func _check_defense_hints() -> void:
	var battle: Battle = _duel()
	var enemy: Combatant = battle.enemies[0]
	enemy.data = enemy.data.duplicate()
	var move := AttackSequence.new()
	move.attacks = [HEAVY, BURN_STRIKE]
	enemy.data.enemy_moves = [move]
	enemy.receive_attack(BLIND_STRIKE, 1.0)
	var hint: Label = battle.get_node("%ControlsHint")
	var blue_hints: Array[String] = []
	battle.attack_resolved.connect(func(user: Combatant, _target: Combatant, attack: AttackData,
			_outcome: AttackData.Outcome) -> void:
		if user == enemy and attack == BURN_STRIKE:
			blue_hints.append(hint.text))
	battle._play_enemy_turn(enemy)
	_check(hint.text.contains("Aura rouge") and hint.text.contains("88 %")
		and hint.text.contains("350 ms") and hint.text.contains("30 énergie")
		and not hint.text.contains("parade"), "Unexpected red strike hint: %s" % hint.text)
	for frame in 300:
		if battle._phase == Battle.Phase.CHARGING:
			break
		await process_frame
	_check(blue_hints.size() == 1 and blue_hints[0].contains("Aura bleue") and blue_hints[0].contains("150 ms")
		and blue_hints[0].contains("10 énergie") and blue_hints[0].contains("98 %"),
		"The blue strike must show its own options and effective accuracy: %s" % [blue_hints])
	_check(battle._phase == Battle.Phase.CHARGING and not hint.text.contains(HEAVY.display_name),
		"Strike-specific instructions must clear after the enemy turn.")
	var hud: CombatantHud = enemy.get_node("%Hud")
	_check(hud.disabled and hud.mouse_filter != Control.MOUSE_FILTER_IGNORE
		and hud.tooltip_text.contains("prochain impact") and hud.tooltip_text.contains("Trait doré"),
		"The ETD legend must be available even when target selection is disabled.")
	battle.free()


func _check_battle_clock() -> void:
	var battle: Battle = _duel()
	await process_frame
	var hero: Combatant = battle.hero
	var enemy: Combatant = battle.enemies[0]
	var attack: AttackData = BURN_STRIKE.duplicate()
	attack.damage = 0
	enemy.take_damage(enemy.current_health - 2)
	enemy.receive_attack(attack, 1.0)
	var hud: CombatantHud = enemy.get_node("%Hud")
	battle._atb[hero] = 0.5
	battle._atb[enemy] = 0.0
	battle._process(0.5)
	var badge: Panel = hud._status_icons[&"burn"]
	var tooltip: String = badge.tooltip_text
	var hover := InputEventMouseMotion.new()
	hover.position = badge.get_global_rect().get_center()
	root.push_input(hover, true)
	_check(root.gui_get_hovered_control() == badge, "The status badge must receive hover on the targetable HUD.")
	await create_timer(1.1).timeout
	_check(battle._phase == Battle.Phase.HERO_CHOICE and enemy.current_health == 2
		and is_equal_approx(battle.get_combat_time(), 0.5), "Burn must pause during hero choice.")
	battle._on_pass_pressed()
	await create_timer(0.2).timeout
	_check(battle._phase == Battle.Phase.HERO_ACTION and enemy.current_health == 2
		and is_equal_approx(battle.get_combat_time(), 0.5), "Burn must pause during action resolution.")
	_check(tooltip.contains("2.5 s") and badge.tooltip_text == tooltip,
		"The enemy badge must keep the same combat-clock time during choice and animation.")
	var fills: Array[Combatant] = []
	battle.atb_filled.connect(func(fighter: Combatant) -> void: fills.append(fighter))
	for frame in 120:
		if battle._phase == Battle.Phase.FINISHED:
			break
		await process_frame
	var result: Label = battle.get_node("%EndLabel")
	_check(not enemy.is_alive() and battle._phase == Battle.Phase.FINISHED
		and result.text == "Victoire !" and not fills.has(enemy) and not hud.has_statuses(),
		"A lethal tick on a filling enemy must end the fight without giving it a turn.")
	battle.free()


func _check(valid: bool, message: String) -> void:
	if not valid:
		_failures.append(message)
