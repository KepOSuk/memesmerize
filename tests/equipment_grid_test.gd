extends SceneTree

const BATTLE := preload("res://features/combat/scenes/battle.tscn")
const TRIO := preload("res://features/combat/scenes/battle_trio.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle: Battle = BATTLE.instantiate()
	battle.hero.data = battle.hero.data.duplicate()
	battle.hero.data.equipment = battle.hero.data.equipment.filter(
		func(item: CombatEquipment) -> bool: return item.action != CombatEquipment.Action.TIMED_RECOVER)
	var mastery: EquipmentMasteryTracker = root.get_node("EquipmentMastery")
	mastery.record_use(battle.hero.data.equipment[0])
	var harmless := AttackData.new()
	harmless.damage = 0
	var move := AttackSequence.new()
	move.attacks = [harmless]
	var enemy: Combatant = battle.enemies[0]
	enemy.data = enemy.data.duplicate()
	enemy.data.enemy_moves = [move]
	root.add_child(battle)
	await process_frame

	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var staff: Button = grid.get_child(0)
	var staff_menu: PopupMenu = staff.get_node("AttackMenu")
	var shield: Button = grid.get_child(1)
	var can: Button = grid.get_child(2)
	var apple: Button = grid.get_child(3)
	var cell: int = EquipmentGrid.CELL_SIZE
	_check(grid.size == Vector2(8, 7) * cell, "The visible grid should be 8 by 7.")
	_check(staff.size == Vector2(3, 1) * cell and shield.size == Vector2(2, 2) * cell
		and can.size == Vector2(1, 2) * cell and apple.size == Vector2.ONE * cell,
		"Each item must cover its configured cells exactly.")
	_check(shield.disabled and battle.defense.guard_available, "The shield must grant passive guard only.")

	var hero := battle.hero
	hero.energy_regen_per_second = 0.0
	await _wait_for_turn(apple)
	hero.take_damage(30)
	hero.spend_stamina(50)
	await _click(apple)
	_check(hero.current_health == 90 and hero.current_stamina == 20,
		"The apple must restore 20 HP and 10 energy.")
	_check(not apple.visible and staff.disabled and can.disabled,
		"The apple must disappear and lock other actions during resolution.")
	await _wait_for_turn(staff)

	for use in 3:
		var spent: int = hero.current_stamina - 5
		hero.spend_stamina(spent)
		_check(not staff.disabled and staff_menu.is_item_disabled(0) and not staff_menu.is_item_disabled(1),
			"Five energy should allow the pichenette, but not the classic staff attack.")
		await _click(can)
		_check(hero.current_stamina == 25, "The can must restore 20 energy per use.")
		_check(can.text == str(2 - use), "The displayed number of uses must decrease.")
		await _wait_for_turn(staff)
	_check(can.visible and can.disabled, "The empty can must remain visible but disabled.")
	await _click(can)
	_check(hero.current_stamina == 25 and not staff.disabled, "The empty can cannot be used again.")

	var enemy_health := enemy.current_health
	await _click(staff)
	_check(staff_menu.visible and hero.current_stamina == 25,
		"Clicking the staff must open its attack menu without spending energy.")
	staff_menu.index_pressed.emit(0)
	_check(hero.current_stamina == 15, "Selecting the classic attack must spend 10 energy.")
	await _wait_for_turn(staff)
	_check(enemy.current_health == enemy_health - hero.data.equipment[0].attack.damage,
		"Clicking the staff must perform the normal attack.")
	battle.queue_free()
	await process_frame

	var next: Battle = BATTLE.instantiate()
	next.hero.data = next.hero.data.duplicate()
	next.hero.data.equipment = next.hero.data.equipment.filter(
		func(item: CombatEquipment) -> bool: return item.action != CombatEquipment.Action.GUARD)
	root.add_child(next)
	await process_frame
	var next_grid: EquipmentGrid = next.get_node("%EquipmentGrid")
	var fresh_can: Button = next_grid.get_child(1)
	var fresh_apple: Button = next_grid.get_child(2)
	_check(fresh_can.text == "3" and fresh_apple.visible, "Consumables must reset in a new battle.")
	next.defense.set_active(true)
	Input.action_press(DefenseController.ACTION_GUARD)
	var heavy: AttackData = preload("res://features/combat/resources/goblin_heavy.tres")
	_check(next.defense.evaluate(heavy) == AttackData.Outcome.HIT,
		"Holding Q without a shield must not block.")
	Input.action_release(DefenseController.ACTION_GUARD)
	next.queue_free()
	await process_frame
	await _check_dispersion_grenade()
	await _check_auras()
	_check_timed_floor()
	_check_rotated_aura()

	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Equipment grid tests passed.")
	quit(0 if _failures.is_empty() else 1)


func _check_dispersion_grenade() -> void:
	var battle: Battle = TRIO.instantiate()
	root.add_child(battle)
	for enemy in battle.enemies:
		battle._atb[enemy] = 0.0
	battle._atb[battle.hero] = 0.0
	battle._process(1.0)
	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	if grid.get_child_count() < 6:
		_check(false, "The grenade is missing from the equipment grid.")
		battle.queue_free()
		return
	var grenade: Button = grid.get_child(5)
	var art: TextureRect = grenade.get_node("Icon")
	_check(grenade.size == Vector2.ONE * EquipmentGrid.CELL_SIZE and art.size.x > 0.0,
		"The grenade icon must fit in one equipment cell.")
	var impacts: Array[Combatant] = []
	battle.attack_resolved.connect(func(attacker: Combatant, target: Combatant, _attack: AttackData, _outcome: AttackData.Outcome) -> void:
		if attacker == battle.hero:
			impacts.append(target))
	await _click(grenade)
	_check(not grenade.visible and grenade.disabled and battle._phase == Battle.Phase.HERO_ACTION,
		"The grenade must be consumed immediately and use the hero's turn.")
	var pass_button: Button = battle.get_node("%PassButton")
	await _wait_for_turn(pass_button)
	_check(impacts == battle.enemies and battle.hero.current_stamina == 60,
		"The grenade must hit all three enemies once without spending energy.")
	for enemy in battle.enemies:
		_check(enemy.current_health == 17, "Each enemy must lose exactly 10 HP, without splitting damage.")
	grenade.pressed.emit()
	_check(not pass_button.disabled and impacts.size() == 3,
		"A used grenade must not start another action.")
	battle.queue_free()
	await process_frame


func _check_auras() -> void:
	var battle: Battle = BATTLE.instantiate()
	root.add_child(battle)
	battle.set_process(false)
	await process_frame
	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var hero := battle.hero
	var staff: CombatEquipment = hero.data.equipment[0]
	var can: CombatEquipment = hero.data.equipment[2]
	var chrono: CombatEquipment = hero.data.equipment.back()
	var layout: EquipmentLayout = battle._equipment_layout
	var events: Array[CombatEquipment] = []
	battle.equipment_activated.connect(func(_user: Combatant, item: CombatEquipment) -> void: events.append(item))
	hero.energy_regen_per_second = 0.0
	hero.spend_stamina(40)
	for step in 4:
		battle._atb[hero] = 0.0
		battle._atb[battle.enemies[0]] = 0.0
		battle._process(0.95)
	_check(events.is_empty() and hero.current_stamina == 20, "The can must not activate before four seconds.")
	battle._process(0.051)
	_check(battle._phase == Battle.Phase.HERO_CHOICE, "The hero must be able to arrange equipment at their turn.")
	var origin: Vector2 = grid.global_position
	var cell: int = EquipmentGrid.CELL_SIZE
	_right_click(origin + Vector2(2.5, 3.5) * cell)
	_check(grid._moving == can, "A right-click on the can must start arranging it.")
	_right_click(origin + Vector2(4.5, 1.5) * cell)
	_check(layout.placement(can) == can.footprint and grid._moving == can,
		"A right-click move must reject an occupied destination without dropping the selection.")
	_right_click(origin + Vector2(1.5, 3.5) * cell)
	_check(layout.placement(can).position == Vector2i(1, 3) and can.footprint.position == Vector2i(2, 3)
		and layout.damage_bonus(staff) == 1 and grid._buttons[staff].tooltip_text.contains("+1 dégâts"),
		"Two non-adjacent cells covering one can must give one stack without mutating the shared definition.")
	_right_click(origin + Vector2(1.5, 3.5) * cell)
	_right_click(origin + Vector2(3.5, 3.5) * cell)
	_check(layout.damage_bonus(staff) == 0 and is_equal_approx(layout.interval(chrono), 3.4),
		"Moving out of one motif and into another must remove the old buff and apply haste only once.")
	_right_click(origin + Vector2(1.5, 1.5) * cell)
	_right_click(origin + Vector2(4.5, 0.5) * cell)
	_check(layout.activation_energy(staff) == 2 and events.is_empty(),
		"A weapon covering two event cells must receive one bonus; moving must not trigger activation.")
	battle._process(5.0)
	_check(events.is_empty() and is_equal_approx(battle.get_combat_time(), 3.85),
		"The can must not accumulate clock time during choice.")
	var enemy: Combatant = battle.enemies[0]
	var base_damage: int = staff.attack.damage
	var health: int = enemy.current_health
	battle._on_item_pressed(staff)
	_check(events == [staff] and hero.current_stamina == 12,
		"The active bonus must resolve exactly once, after paying the item cost.")
	await _wait_for_turn(grid._buttons[staff])
	_check(events == [staff, chrono] and hero.current_stamina == 16,
		"The timed can must preserve its progress on move and activate once when charging resumes.")
	_check(enemy.current_health == health - base_damage - 1 and staff.attack.damage == base_damage,
		"The passive aura must affect the real attack without changing its shared definition.")
	battle.queue_free()
	await process_frame


func _check_timed_floor() -> void:
	var items: Array[CombatEquipment] = []
	var can := CombatEquipment.new()
	can.icon = preload("res://features/combat/assets/equipment/chrono_can.svg")
	can.action = CombatEquipment.Action.TIMED_RECOVER
	can.energy_gain = 4
	var aura := EquipmentAura.new()
	aura.effect = EquipmentAura.Effect.SOURCE_HASTE
	aura.offsets = [Vector2i(1, 0), Vector2i(3, 0)]
	aura.amount = 90
	aura.max_stacks = 2
	can.auras = [aura]
	items.append(can)
	for x in [1, 3]:
		var neighbor := CombatEquipment.new()
		neighbor.icon = can.icon
		neighbor.footprint.position.x = x
		items.append(neighbor)
	var layout := EquipmentLayout.new()
	_check(layout.setup(items) and layout.interval(can) == 1.0, "Stacked haste must respect the one-second floor.")
	_check(layout.advance(0.99).is_empty() and layout.advance(0.01) == [can]
		and layout.advance(0.0).is_empty(), "An exact deadline must trigger once, without an extra activation.")
	layout.remove(items[1])
	layout.remove(items[2])
	_check(layout.interval(can) == 4.0, "Removing items must clear their passive effects immediately.")


func _check_rotated_aura() -> void:
	var icon: Texture2D = preload("res://features/combat/assets/equipment/chrono_can.svg")
	var source := CombatEquipment.new()
	source.icon = icon
	source.footprint = Rect2i(2, 2, 1, 2)
	var aura := EquipmentAura.new()
	aura.effect = EquipmentAura.Effect.COVERED_ACTIVATION_ENERGY
	aura.offsets = [Vector2i(-1, 0)]
	aura.amount = 2
	source.auras = [aura]
	var layout := EquipmentLayout.new()
	var neighbors: Array[CombatEquipment] = []
	var cells: Array[Vector2i] = [Vector2i(1, 2), Vector2i(3, 1), Vector2i(3, 3), Vector2i(2, 3)]
	for cell in cells:
		var neighbor := CombatEquipment.new()
		neighbor.icon = icon
		neighbor.footprint.position = cell
		neighbors.append(neighbor)
		_check(layout.add(neighbor, cell), "Could not add an aura target.")
	_check(layout.add(source, Vector2i(2, 2), 1), "Could not place the rotated aura source.")
	for turn in [1, 2, 3, 0]:
		# This target occupies the source's original footprint; put it back only for the horizontal turns.
		if turn == 2 or turn == 0:
			layout.remove(neighbors[3])
		_check(layout.move(source, Vector2i(2, 2), turn), "The aura source must allow each quarter turn.")
		if turn == 3:
			_check(layout.add(neighbors[3], cells[3]), "Could not restore the third-turn target.")
		_check(layout.pattern_cells(source) == [cells[turn]], "The negative aura offset must rotate with the footprint.")
		for index in neighbors.size():
			_check(layout.activation_energy(neighbors[index]) == (2 if index == turn else 0),
				"Only the target in the rotated aura must receive energy.")
	var blocker := CombatEquipment.new()
	blocker.icon = icon
	_check(layout.add(blocker, Vector2i(3, 2)) and not layout.move(source, Vector2i(2, 2), 1)
		and layout.activation_energy(neighbors[0]) == 2 and layout.placement(source) == source.footprint,
		"A rejected rotation must preserve occupancy and bonuses without editing the shared footprint.")


func _right_click(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.position = position
		event.pressed = pressed
		root.push_input(event, true)


func _click(button: Button) -> void:
	var center := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = center
	root.push_input(motion, true)
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame


func _wait_for_turn(button: Button) -> void:
	for frame in 600:
		if not button.disabled:
			return
		await process_frame
	_check(false, "The player did not regain control after the enemy turn.")


func _check(valid: bool, message: String) -> void:
	if not valid:
		_failures.append(message)
