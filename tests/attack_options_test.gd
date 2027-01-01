extends SceneTree

const BATTLE := preload("res://features/combat/scenes/battle.tscn")
const BLIND_STRIKE: AttackData = preload("res://features/combat/resources/hero_stabilize.tres")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle: Battle = BATTLE.instantiate()
	var hero: Combatant = battle.hero
	var enemy: Combatant = battle.enemies[0]
	enemy.data = enemy.data.duplicate()
	enemy.data.max_health = 500
	enemy.data.atb_fill_seconds = 100.0
	var mastery: EquipmentMasteryTracker = root.get_node("EquipmentMastery")
	var hits: Array[AttackData] = []
	var fills: Array[int] = []
	var enemy_fills: Array[int] = []
	var activations: Array[CombatEquipment] = []
	battle.attack_resolved.connect(func(user: Combatant, _target: Combatant, attack: AttackData,
			_outcome: AttackData.Outcome) -> void:
		if user == hero:
			hits.append(attack))
	battle.atb_filled.connect(func(user: Combatant) -> void:
		if user == hero:
			fills.append(battle.get_hero_action_points())
		else:
			enemy_fills.append(battle.get_hero_action_points()))
	battle.equipment_activated.connect(func(_user: Combatant, item: CombatEquipment) -> void:
		activations.append(item))
	root.add_child(battle)
	hero.energy_regen_per_second = 0.0
	var staff: CombatEquipment = hero.data.equipment[0]
	var flick: AttackData = staff.alternative_attacks[0]
	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var button: Button = grid._buttons[staff]
	var menu: PopupMenu = button.get_node("AttackMenu")

	hero.receive_attack(BLIND_STRIKE, 1.0)
	battle._atb[hero] = 0.0
	battle._atb[enemy] = 0.0
	battle._process(0.999)
	_check(battle.get_hero_action_points() == 0 and fills.is_empty(),
		"The initial PA only becomes available on the hero's first effective fill.")
	battle._process(0.002)
	_check(not menu.is_item_disabled(0) and menu.is_item_disabled(1)
		and menu.get_item_text(1).contains("0/1"),
		"A fresh profile displays the mastery requirement even with enough energy.")
	_check(menu.get_item_text(0).contains("10 énergie") and menu.get_item_text(0).contains("98 %")
		and menu.get_item_text(1).contains("4 énergie") and menu.get_item_tooltip(1).contains("base : 100 %"),
		"The menu shows effective accuracy and costs, even for locked attacks: %s / %s / %s" % [
			menu.get_item_text(0), menu.get_item_text(1), menu.get_item_tooltip(1)])
	hero.remove_status(&"blind")
	await battle._on_item_pressed(staff, flick)
	_check(hero.current_stamina == hero.data.max_stamina and mastery.get_use_count(staff.id) == 0
		and battle.get_hero_action_points() == 1 and hits.is_empty(),
		"Selecting a locked option directly must not spend resources or count as use.")
	for use in 8:
		mastery.record_use(staff)
	hero.spend_stamina(hero.current_stamina - 6)
	button.pressed.emit()
	_check(menu.visible and menu.is_item_disabled(0) and not menu.is_item_disabled(1)
		and menu.is_item_disabled(2) and menu.is_item_disabled(3),
		"The staff remains accessible when only its cheapest option is affordable.")
	_check(menu.get_item_text(0).contains("100 %") and not menu.get_item_text(0).contains("base"),
		"The preview no longer shows the removed blindness penalty: %s" % menu.get_item_text(0))
	await battle._on_item_pressed(staff, staff.alternative_attacks[1])
	_check(hero.current_stamina == 6 and mastery.get_use_count(staff.id) == 8 and fills == [1],
		"An unaffordable variant spends nothing and does not count towards mastery.")
	var time_before: float = battle.get_combat_time()
	var health: int = enemy.current_health
	menu.index_pressed.emit(1)
	await _wait_for_charge(battle)
	_check(not menu.visible and hero.current_stamina == 2 and enemy.current_health == health - 3
		and hits == [flick] and battle.get_hero_action_points() == 0
		and is_equal_approx(enemy.etd.gauge, 3.0),
		"The pichenette pays its own energy and one PA for one light ETD hit.")
	battle._process(1.0)
	_check(fills == [1, 1] and is_equal_approx(battle.get_combat_time() - time_before, 1.0),
		"A pichenette leaves the next cycle at the normal duration.")

	for index in [1, 2]:
		var attack: AttackData = staff.alternative_attacks[index]
		var expected_duration: float = 2.3 if index == 1 else 3.9
		var expected_hits: int = index + 1
		var expected_damage: int = 31 if index == 1 else 48
		hero.restore_stamina(hero.data.max_stamina)
		var starting_energy: int = hero.current_stamina
		var fill_count: int = fills.size()
		hits.clear()
		health = enemy.current_health
		enemy.etd.clear()
		battle._atb[enemy] = 0.0
		time_before = battle.get_combat_time()
		await battle._on_item_pressed(staff, attack)
		_check(hits.size() == expected_hits and hits.all(func(hit: AttackData) -> bool: return hit == attack)
			and enemy.current_health == health - expected_damage
			and hero.current_stamina == starting_energy - 10 * expected_hits,
			"A combo resolves each hit separately, but charges its energy only once.")
		_check(is_equal_approx(battle.get_combat_time(), time_before) and battle.get_hero_action_points() == 0,
			"Neither the action clock nor PA advances during the combo animation.")
		battle._process(1.0)
		_check(fills.size() == fill_count and battle.get_hero_action_points() == 0
			and is_equal_approx(battle._atb[enemy], 0.01),
			"The normal deadline must neither restore PA nor delay enemy ATB.")
		if index == 1:
			battle._atb[enemy] = 0.995
			battle._process(0.501)
			_check(enemy_fills == [0] and battle.get_hero_action_points() == 0,
				"An actual enemy refill during the extended cycle must not restore hero PA.")
			await _wait_for_charge(battle)
		var elapsed: float = battle.get_combat_time() - time_before
		battle._process(expected_duration - elapsed - 0.001)
		_check(fills.size() == fill_count, "The hero fill event must wait for the extended deadline.")
		battle._process(0.002)
		_check(fills.size() == fill_count + 1 and fills.back() == 1
			and is_equal_approx(battle.get_combat_time() - time_before, expected_duration),
			"The extended fill event sees one restored PA at the exact combat time.")

		time_before = battle.get_combat_time()
		await battle._on_pass_pressed()
		battle._process(0.999)
		_check(fills.size() == fill_count + 1, "The next normal cycle must not fill early.")
		battle._process(0.002)
		_check(fills.size() == fill_count + 2 and fills.back() == 1
			and is_equal_approx(battle.get_combat_time() - time_before, 1.0),
			"The penalty expires at the first fill, and unused PA does not accumulate.")

	_check(activations.count(staff) == 3 and mastery.get_use_count(staff.id) == 11,
		"Each accepted action triggers equipment and mastery once, not once per hit.")
	battle.queue_free()
	await process_frame
	_check(mastery.get_use_count(staff.id) == 11, "Mastery counts must outlive the combat scene.")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Attack options tests passed.")
	quit(0 if _failures.is_empty() else 1)


func _wait_for_charge(battle: Battle) -> void:
	for frame in 300:
		if battle._phase == Battle.Phase.CHARGING:
			return
		await process_frame
	_check(false, "Battle did not resume charging after the action.")


func _check(valid: bool, message: String) -> void:
	if not valid:
		_failures.append(message)
