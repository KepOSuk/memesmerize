extends SceneTree

const BATTLE := preload("res://features/combat/scenes/battle.tscn")

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle: Battle = BATTLE.instantiate()
	var harmless := AttackData.new()
	harmless.damage = 0
	battle.enemy_heavy = harmless
	battle.enemy_combo_first = harmless
	battle.enemy_combo_second = harmless
	root.add_child(battle)
	await process_frame

	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var staff: Button = grid.get_child(0)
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
		_check(staff.disabled, "The staff must be disabled below its 10 energy cost.")
		await _click(can)
		_check(hero.current_stamina == 25, "The can must restore 20 energy per use.")
		_check(can.text == str(2 - use), "The displayed number of uses must decrease.")
		await _wait_for_turn(staff)
	_check(can.visible and can.disabled, "The empty can must remain visible but disabled.")
	await _click(can)
	_check(hero.current_stamina == 25 and not staff.disabled, "The empty can cannot be used again.")

	var enemy_health := battle.enemy.current_health
	await _click(staff)
	_check(hero.current_stamina == 15, "Clicking the staff must spend 10 energy.")
	await _wait_for_turn(staff)
	_check(battle.enemy.current_health == enemy_health - battle.hero_attack.damage,
		"Clicking the staff must perform the normal attack.")
	battle.queue_free()
	await process_frame

	var next: Battle = BATTLE.instantiate()
	next.hero.data = next.hero.data.duplicate()
	next.hero.data.equipment.remove_at(1)
	root.add_child(next)
	await process_frame
	var next_grid: EquipmentGrid = next.get_node("%EquipmentGrid")
	var fresh_can: Button = next_grid.get_child(1)
	var fresh_apple: Button = next_grid.get_child(2)
	_check(fresh_can.text == "3" and fresh_apple.visible, "Consumables must reset in a new battle.")
	next.defense.set_active(true)
	Input.action_press(DefenseController.ACTION_GUARD)
	_check(next.defense.evaluate(next.enemy_heavy) == AttackData.Outcome.HIT,
		"Holding Q without a shield must not block.")
	Input.action_release(DefenseController.ACTION_GUARD)
	next.queue_free()
	await process_frame

	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Equipment grid tests passed.")
	quit(0 if _failures.is_empty() else 1)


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
