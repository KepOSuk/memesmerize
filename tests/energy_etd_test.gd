extends SceneTree

const DUEL := preload("res://features/combat/scenes/battle.tscn")
const TRIO := preload("res://features/combat/scenes/battle_trio.tscn")
const OFFICER := preload("res://features/combat/resources/goblin_data.tres")
const SWEEP := preload("res://features/combat/resources/hero_sweep.tres")
const STABILIZE := preload("res://features/combat/resources/hero_stabilize.tres")
const STAFF := preload("res://features/combat/resources/hero_attack.tres")
const FLICK := preload("res://features/combat/resources/hero_staff_flick.tres")
const PRESSURE := preload("res://features/combat/resources/hero_staff_pressure.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _check_zone_and_clock()
	_check_threshold_damage_order()
	_check_etd_cycle()
	await _check_pressure_in_duel(true)
	await _check_pressure_in_duel(false)
	await _check_enemy_energy()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Energy and ETD tests passed.")
	quit(0 if _failures.is_empty() else 1)


func _check_zone_and_clock() -> void:
	var battle: Battle = TRIO.instantiate()
	var hero := battle.hero
	var officer := battle.enemies[0]
	officer.data = OFFICER.duplicate()
	officer.data.atb_fill_seconds = 2.0
	var patrol := battle.enemies[1]
	root.add_child(battle)
	hero.spend_stamina(5)
	patrol.spend_stamina(5)
	patrol.energy_regen_per_second = 2.0
	for fighter in [hero, officer, patrol, battle.enemies[2]]:
		battle._atb[fighter] = 0.0
	battle._atb[hero] = 0.5
	battle._process(2.0)
	for frame in 65:
		await process_frame
	_check(battle.get_combat_time() == 0.5 and hero.current_stamina == 55 and patrol.current_stamina == 36,
		"Regeneration must use each fighter's rate and only the elapsed ATB time before the hero's choice.")

	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var sweep: Button = grid.get_child(4)
	sweep.pressed.emit()
	await _wait_for_charge(battle)
	_check(battle.get_combat_time() == 0.5 and hero.current_stamina == 43 and patrol.current_stamina == 36
		and is_equal_approx(officer.etd.gauge, 12.0) and is_equal_approx(patrol.etd.gauge, 7.2)
		and is_equal_approx(battle.enemies[2].etd.gauge, 7.2)
		and officer.current_health == 61 and patrol.current_health == 18,
		"A real sweep must split damage and ETD three ways before individual modifiers, with no decay or regen during animation.")
	battle._process(0.5)
	_check(battle.get_combat_time() == 1.0 and hero.current_stamina == 44 and patrol.current_stamina == 37,
		"Resuming the clock must restore whole points and preserve the hero's fraction across actions.")
	battle.free()


func _check_threshold_damage_order() -> void:
	var battle: Battle = DUEL.instantiate()
	root.add_child(battle)
	var officer: Combatant = battle.enemies[0]
	var attack := AttackData.new()
	attack.etd_gain = 12.8
	officer.receive_attack(attack, 1.0)
	_check(officer.current_health == 60 and is_equal_approx(officer.etd.damage_multiplier, 1.2),
		"The first hit deals 100% and prepares 120% for the following hit.")
	attack.etd_gain = 19.2
	officer.receive_attack(attack, 1.0)
	_check(officer.current_health == 48 and officer.etd.staggered
		and is_equal_approx(officer.etd.damage_multiplier, 2.5),
		"The hit crossing the threshold deals 120% and prepares an immediate jump to 250%.")
	attack.etd_gain = 0.0
	officer.receive_attack(attack, 1.0)
	_check(officer.current_health == 23, "The next hit deals 250% even without adding ETD.")
	battle.free()


func _check_etd_cycle() -> void:
	var battle: Battle = TRIO.instantiate()
	battle.enemies[0].data = OFFICER.duplicate()
	battle.enemies[0].data.max_health = 200
	battle.enemies[1].data = battle.enemies[1].data.duplicate()
	battle.enemies[1].data.max_health = 200
	root.add_child(battle)
	var officer := battle.enemies[0]
	var patrol := battle.enemies[1]
	var pressure_gauge: Array[float] = []
	officer.etd.threshold_reached.connect(func() -> void: pressure_gauge.append(officer.etd.gauge))
	officer.receive_attack(SWEEP, 1.0)
	patrol.receive_attack(SWEEP, 1.0)
	_check(pressure_gauge == [32.0] and officer.current_health == 173
		and is_equal_approx(officer.etd.damage_multiplier, 2.5625)
		and not patrol.etd.staggered and patrol.current_health == 173,
		"The same pressure hit must stagger only the officer and preserve both targets' pre-impact damage.")
	officer.advance_combat_time(1.0)
	_check(is_equal_approx(officer.etd.gauge, 23.6) and officer.etd.peak == 36.0
		and is_equal_approx(officer.etd.damage_multiplier, 2.5625),
		"Pressure must decay only past the grace period while keeping the vulnerability independent of the gauge.")
	officer.receive_attack(STABILIZE, 1.0)
	_check(is_equal_approx(officer.etd.gauge, 23.6) and officer.etd.peak == 39.0
		and is_equal_approx(officer.etd.damage_multiplier, 2.609375),
		"A stabilization hit after the threshold grows the peak but never refills the secondary gauge.")
	officer.advance_combat_time(1.0)
	_check(is_equal_approx(officer.etd.gauge, 22.0),
		"Stabilization slows the secondary gauge without restarting its grace period.")
	officer.hit_resolver = func(_attack: AttackData) -> AttackData.Outcome: return AttackData.Outcome.DODGED
	officer.receive_attack(SWEEP, 1.0)
	_check(is_equal_approx(officer.etd.gauge, 22.0) and officer.etd.peak == 39.0
		and is_equal_approx(officer.etd.damage_multiplier, 2.609375),
		"A successful defense must preserve the gauge, peak and vulnerability.")
	officer.hit_resolver = Callable()
	var clean_sweep := SWEEP.duplicate() as AttackData
	clean_sweep.etd_gain = 0.0
	var officer_health: int = officer.current_health
	var patrol_health: int = patrol.current_health
	officer.receive_attack(clean_sweep, 1.0, 2)
	patrol.receive_attack(clean_sweep, 1.0, 2)
	_check(officer.current_health == officer_health - 35 and patrol.current_health == patrol_health - 15,
		"A 13.5 damage share must be scaled by each target's vulnerability before being rounded down.")
	_check(is_equal_approx(officer.etd.gauge, 22.0) and is_equal_approx(officer.etd.damage_multiplier, 2.609375),
		"A strike without ETD cannot refresh the stagger window or its vulnerability.")
	var hud: CombatantHud = officer.get_node("Hud")
	_check(hud._etd_progress < hud._etd_threshold_progress and hud._etd_peak_progress > hud._etd_threshold_progress,
		"The HUD shows secondary decay left of the threshold while the peak grows to its right.")
	officer.advance_combat_time(14.0)
	_check(officer.etd.gauge == 0.0 and officer.etd.peak == 0.0,
		"The peak must disappear with the gauge at zero.")
	var health: int = officer.current_health
	officer.receive_attack(STAFF, 1.0)
	_check(not officer.etd.staggered and is_equal_approx(officer.etd.damage_multiplier, 1.078125)
		and is_equal_approx(officer.etd.gauge, 5.0) and officer.current_health == health - 15,
		"At zero the bonus must disappear, and the next hit must start a fresh cycle at base damage.")
	var hero_hud: CombatantHud = battle.hero.get_node("Hud")
	_check(hud.size.y > hero_hud.size.y and is_equal_approx(hud._etd_progress, 5.0 / 64.0)
		and is_equal_approx(hud._damage_multiplier, 1.078125) and not hud._staggered,
		"The enemy HUD must reflect the current gauge and the reset vulnerability.")
	battle.free()


func _check_pressure_in_duel(with_stabilization: bool) -> void:
	var battle: Battle = DUEL.instantiate()
	var hero: Combatant = battle.hero
	var officer: Combatant = battle.enemies[0]
	officer.data = officer.data.duplicate()
	officer.data.atb_fill_seconds = 100.0
	var staff: CombatEquipment = hero.data.equipment[0]
	var mastery: EquipmentMasteryTracker = root.get_node("EquipmentMastery")
	mastery.record_use(staff)
	root.add_child(battle)
	battle._atb[hero] = 0.0
	battle._atb[officer] = 0.0
	battle._process(1.0)
	await battle._on_item_pressed(staff, PRESSURE)
	battle._process(1.0)
	var hud: CombatantHud = officer.get_node("Hud")
	_check(is_equal_approx(officer.etd.gauge, 1.56) and officer.etd.peak == 15.0
		and is_equal_approx(hud._etd_progress, 1.56 / 64.0)
		and is_equal_approx(hud._etd_peak_progress, 15.0 / 64.0),
		"At the next normal turn, a first pressure hit leaves a small live gauge and a visible peak.")
	if with_stabilization:
		await battle._on_item_pressed(staff, FLICK)
		_check(officer.etd.gauge == 18.0 and officer.etd.peak == 18.0,
			"A pichenette must add its gain to the remembered 15, not the decayed 1.56.")
		battle._process(1.0)
		var health: int = officer.current_health
		await battle._on_item_pressed(staff, PRESSURE)
		_check(officer.etd.staggered and officer.etd.peak == 33.0 and officer.current_health == health - 7,
			"Pressure, pichenette, pressure must breach the threshold and preserve the pre-impact multiplier.")
	else:
		await battle._on_item_pressed(staff, PRESSURE)
		_check(officer.etd.peak == 30.0 and not officer.etd.staggered,
			"Two pressure hits alone must fall just short of the officer's threshold.")
		battle._process(0.99)
		_check(officer.etd.gauge == 0.0 and officer.etd.peak == 0.0 and hud._etd_peak_progress == 0.0
			and battle._phase == Battle.Phase.CHARGING,
			"Repeated pressure must lose the entire peak before the hero can attack again.")
	battle.free()


func _check_enemy_energy() -> void:
	var battle: Battle = DUEL.instantiate()
	var enemy := battle.enemies[0]
	enemy.data = enemy.data.duplicate()
	var strike := AttackData.new()
	strike.stationary = true
	strike.damage = 1
	strike.energy_cost = 8
	var combo := AttackSequence.new()
	combo.attacks = [strike, strike]
	var cheap := strike.duplicate() as AttackData
	cheap.energy_cost = 6
	var single := AttackSequence.new()
	single.attacks = [cheap]
	enemy.data.enemy_moves = [combo, single]
	root.add_child(battle)
	enemy.spend_stamina(33)
	var energy_at_impact: Array[int] = []
	enemy.attack_resolved.connect(func(_target: Combatant, _attack: AttackData, _outcome: AttackData.Outcome) -> void:
		energy_at_impact.append(enemy.current_stamina))
	battle._play_enemy_turn(enemy)
	await _wait_for_charge(battle)
	_check(energy_at_impact == [1], "An enemy with 7 energy must choose only the affordable 6-energy move.")
	battle._play_enemy_turn(enemy)
	await _wait_for_charge(battle)
	_check(energy_at_impact == [1] and enemy.current_stamina == 13 and battle._atb[enemy] == 0.0
		and battle.get_combat_time() == 0.0,
		"With no affordable move, the enemy must spend its turn recovering energy, not deal damage or advance time.")
	enemy.data.enemy_moves = [combo]
	enemy.restore_stamina(3)
	battle._play_enemy_turn(enemy)
	await _wait_for_charge(battle)
	_check(energy_at_impact == [1, 8, 0],
		"An affordable combo must pay each strike separately, including when its cost equals the reserve.")
	battle.free()


func _wait_for_charge(battle: Battle) -> void:
	for frame in 300:
		if battle._phase == Battle.Phase.CHARGING:
			return
		await process_frame
	_check(false, "The battle did not return to charging after an action.")


func _check(valid: bool, message: String) -> void:
	if not valid:
		_failures.append(message)
