extends SceneTree

const MENU_SCENE: String = "res://features/main_menu/main_menu.tscn"
const NEW_GAME_BUTTON: NodePath = ^"CenterContainer/Menu/NewGameButton"
const MAX_WAIT_FRAMES: int = 1800

var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if change_scene_to_file(MENU_SCENE) != OK:
		_check(false, "Could not load the main menu.")
		_finish()
		return
	await scene_changed
	var battle: Battle = await _start_battle()
	if battle == null:
		_finish()
		return

	# Slow only this opponent's ATB to make a staff-only victory deterministic.
	var enemy: Combatant = battle.enemies[0]
	enemy.data = enemy.data.duplicate()
	enemy.data.atb_fill_seconds = 10.0
	battle._atb[battle.hero] = 0.0
	battle._atb[enemy] = 0.0
	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var staff: Button = grid.get_child(0)
	for strike in 5:
		if not await _wait_until(func() -> bool: return not staff.disabled):
			_check(false, "The staff never became available for strike %d." % (strike + 1))
			_finish()
			return
		grid.item_pressed.emit(battle.hero.data.equipment[0])

	if not await _check_result_and_return(battle, "Victoire !", 18, true):
		_finish()
		return

	battle = await _start_battle()
	if battle != null:
		var inventory: RunInventory = root.get_node("SessionInventory")
		_check(inventory.get_gold() == 0 and inventory.get_items().is_empty(),
			"Starting a new run must reset its wallet and loot reserve.")
		_check(battle.hero.current_health == 100 and battle.hero.current_stamina == 60
			and battle.enemies[0].current_health == 70 and battle.enemies[0].data.atb_fill_seconds == 1.0,
			"A replay must restore the default combatants and reset their resources.")
		var pass_button: Button = battle.get_node("%PassButton")
		var end_screen: Control = battle.get_node("%EndScreen")
		var ended: bool = await _wait_until(func() -> bool:
			if not pass_button.disabled:
				pass_button.pressed.emit()
			return end_screen.visible
		)
		_check(ended, "An undefended duel must eventually end in defeat.")
		if ended:
			await _check_result_and_return(battle, "Défaite...", 60)
	if current_scene != null and current_scene.scene_file_path == MENU_SCENE:
		await _check_group_battles()
	_finish()


func _start_battle(button_path: NodePath = NEW_GAME_BUTTON) -> Battle:
	var button: Button = current_scene.get_node(button_path)
	button.pressed.emit()
	await _wait_until(func() -> bool: return current_scene is Battle)
	_check(current_scene is Battle, "New Game must open the battle scene.")
	return current_scene as Battle


func _check_group_battles() -> void:
	var battle: Battle = await _start_battle(^"CenterContainer/Menu/DuoButton")
	if battle == null:
		return
	if battle.enemies.size() != 2:
		_check(false, "The duo menu button must start a battle with two enemies.")
		return
	var duo_grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var duo_staff: Button = duo_grid.get_child(0)
	var duo_sweep: Button = duo_grid.get_child(4)
	if not await _use_on_next_turn(duo_staff) or not await _use_on_next_turn(duo_staff) \
			or not await _use_on_next_turn(duo_sweep):
		return
	if not await _check_result_and_return(battle, "Victoire !", 30):
		return
	battle = await _start_battle(^"CenterContainer/Menu/TrioButton")
	if battle == null or battle.enemies.size() != 3:
		_check(false, "The trio menu button must start a battle with three enemies.")
		return

	var hero := battle.hero
	var enemies := battle.enemies
	var fills: Array[Combatant] = []
	var enemy_turns: Array[Combatant] = []
	var targets: Array[Combatant] = []
	var impact_frames: Array[int] = []
	battle.atb_filled.connect(func(fighter: Combatant) -> void: fills.append(fighter))
	battle.attack_resolved.connect(func(attacker: Combatant, target: Combatant, _attack: AttackData, _outcome: AttackData.Outcome) -> void:
		if attacker == hero:
			targets.append(target)
			impact_frames.append(Engine.get_process_frames())
		else:
			enemy_turns.append(attacker))
	battle._atb[hero] = 0.0
	for opponent in enemies:
		battle._atb[opponent] = 0.0
		opponent.data = opponent.data.duplicate()
		opponent.data.atb_fill_seconds = 1.0
	battle._process(1.0)
	_check(fills == [hero, enemies[0], enemies[1], enemies[2]] and battle._phase == Battle.Phase.HERO_CHOICE,
		"All gauges must fill once on a tie, with the hero playing first.")
	var grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var staff: Button = grid.get_child(0)
	var sweep: Button = grid.get_child(4)
	var second_hud: CombatantHud = enemies[1].get_node("Hud")
	_click_hud(second_hud)
	_press_weapon(staff)
	var tied_time: float = battle.get_combat_time()
	if not await _wait_until(func() -> bool: return enemy_turns.size() == 3):
		_check(false, "All three full enemies must get a turn.")
		return
	_check(targets == [enemies[1]] and enemies[0].current_health == 27 and enemies[1].current_health == 12
		and enemies[2].current_health == 27,
		"Clicking the second HUD must direct the staff only at the second enemy.")
	_check(enemy_turns == enemies and fills.size() == 4 and battle.get_combat_time() == tied_time,
		"Tied enemies must play in roster order without charging or emitting fills again.")
	for opponent in enemies:
		opponent.data.atb_fill_seconds = 100.0

	if not await _use_on_next_turn(sweep):
		return
	_check(targets.slice(1) == [enemies[1], enemies[0], enemies[2]] and enemies[0].current_health == 18
		and enemies[1].current_health == 3 and enemies[2].current_health == 18
		and impact_frames[1] == impact_frames[2] and impact_frames[2] == impact_frames[3],
		"The first sweep must resolve three identical shares at a single impact frame.")
	if not await _use_on_next_turn(staff):
		return
	var end_screen: Control = battle.get_node("%EndScreen")
	_check(not enemies[1].is_alive() and not end_screen.visible and second_hud.disabled
		and battle._atb[enemies[1]] == 0.0 and battle._selected_target == enemies[0],
		"Defeating one enemy must clear its gauge, disable its HUD and select a survivor without ending the battle.")
	var fill_count: int = fills.count(enemies[1])
	enemies[1].data.atb_fill_seconds = 0.1
	if not await _use_on_next_turn(sweep):
		return
	_check(targets.slice(5) == [enemies[0], enemies[2]] and enemies[0].current_health == 5
		and enemies[2].current_health == 5 and not end_screen.visible and fills.count(enemies[1]) == fill_count
		and enemy_turns.size() == 3,
		"The next sweep must divide 27 between just two living enemies, rounding both shares down.")
	if await _use_on_next_turn(sweep):
		await _check_result_and_return(battle, "Victoire !", 12)


func _use_on_next_turn(button: Button) -> bool:
	if not await _wait_until(func() -> bool: return not button.disabled):
		_check(false, "The expected weapon did not become available.")
		return false
	_press_weapon(button)
	var resolved: bool = await _wait_until(func() -> bool:
		var battle: Battle = current_scene
		return battle._phase != Battle.Phase.HERO_ACTION
	)
	_check(resolved, "The weapon action did not finish.")
	return resolved


func _press_weapon(button: Button) -> void:
	button.pressed.emit()
	var menu: PopupMenu = button.get_node_or_null("AttackMenu")
	if menu != null and menu.visible and not menu.is_item_disabled(0):
		menu.index_pressed.emit(0)


func _click_hud(hud: CombatantHud) -> void:
	var center: Vector2 = hud.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = center
		event.pressed = pressed
		root.push_input(event, true)


func _check_result_and_return(battle: Battle, expected: String, energy: int, pick_loot: bool = false) -> bool:
	var end_screen: Control = battle.get_node("%EndScreen")
	if not await _wait_until(func() -> bool: return end_screen.visible):
		_check(false, "The result screen never opened: %s" % expected)
		return false
	var end_label: Label = battle.get_node("%EndLabel")
	var pass_button: Button = battle.get_node("%PassButton")
	_check(end_label.text == expected, "Unexpected battle result: %s" % end_label.text)
	_check(battle._phase == Battle.Phase.FINISHED and pass_button.disabled,
		"The result must lock player actions.")
	pass_button.pressed.emit()
	_check(battle.hero.current_stamina == energy,
		"Unexpected energy after battle: expected %d, got %d." % [energy, battle.hero.current_stamina])
	var menu_button: Button = battle.get_node("%MenuButton")
	var selection: LootSelection = battle.get_node("%LootSelection")
	var inventory: RunInventory = root.get_node("SessionInventory")
	var victory: bool = expected == "Victoire !"
	_check(selection.visible == victory and inventory.get_gold() == 0 and inventory.get_items().is_empty(),
		"Only victory may offer loot, and nothing is granted before confirmation.")
	if pick_loot:
		_check_loot_selection(battle, selection, menu_button, inventory)
	menu_button.pressed.emit()
	var returned: bool = await _wait_until(func() -> bool:
		return current_scene != null and current_scene.scene_file_path == MENU_SCENE
	)
	_check(returned, "The result button must return to the menu.")
	if returned:
		var expected_gold: int = 25 if victory else 0
		var items: Array[CombatEquipment] = inventory.get_items()
		_check(inventory.get_gold() == expected_gold,
			"Victory must award the same gold with or without selected loot; defeat must award none.")
		_check(items.size() == (2 if pick_loot else 0), "Only selected loot may enter the inventory.")
		if pick_loot and items.size() == 2:
			_check(items[0].id == &"energy_can" and items[1].id == &"energy_can",
				"Two offered copies must survive the scene transition as two inventory entries.")
			var summary: Label = current_scene.get_node("%InventorySummary")
			_check(summary.visible and "Cannette, Cannette" in summary.text and "25 or" in summary.text,
				"The menu must show the received loot and separate gold.")
	return returned


func _check_loot_selection(
	battle: Battle, selection: LootSelection, confirm: Button, inventory: RunInventory
) -> void:
	var options: Array[CheckBox] = []
	for child in selection.get_children():
		if child is CheckBox:
			options.append(child)
	if options.size() != 5:
		_check(false, "Each offered copy must have a separate checkbox.")
		return
	var budget: Label = selection.get_node("BudgetLabel")
	options[0].button_pressed = true
	options[1].button_pressed = true
	_check(confirm.disabled and "105 / 100" in budget.text, "Shield and apple must exceed the budget.")
	confirm.pressed.emit()
	_check(not inventory.claim(battle.rewards, [0, 1]) and not inventory.claim(battle.rewards, [2, 2])
		and inventory.get_gold() == 0 and inventory.get_items().is_empty() and current_scene == battle,
		"Over-budget claims and repeated use of one offer must be rejected without granting anything.")
	options[0].button_pressed = false
	options[2].button_pressed = true
	_check(not confirm.disabled and "98 / 100" in budget.text, "Shield and one can must fit the budget.")
	options[1].button_pressed = false
	options[4].button_pressed = true
	_check(not confirm.disabled and "16 / 100" in budget.text, "Two offered copies must both count toward the budget.")


func _wait_until(condition: Callable) -> bool:
	for frame in MAX_WAIT_FRAMES:
		if condition.call():
			return true
		await process_frame
	return false


func _check(valid: bool, message: String) -> void:
	if not valid:
		_failures.append(message)


func _finish() -> void:
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Battle flow tests passed.")
	quit(0 if _failures.is_empty() else 1)
