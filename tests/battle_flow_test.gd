extends SceneTree

const MENU_SCENE: String = "res://features/main_menu/main_menu.tscn"
const NEW_GAME_BUTTON: NodePath = ^"%NewGameButton"
const REWARDS := preload("res://features/combat/resources/patrol_rewards.tres")
const MAX_WAIT_FRAMES: int = 3600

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

	await _check_preparation()
	if current_scene == null or current_scene.scene_file_path != MENU_SCENE:
		_finish()
		return
	_check_full_bag()

	battle = await _start_battle()
	if battle != null:
		var inventory: RunInventory = root.get_node("SessionInventory")
		_check(inventory.get_gold() == 0 and inventory.get_items().is_empty(),
			"Starting a new run must reset its wallet and loot reserve.")
		_check(battle._equipment_layout.items().size() == battle.hero.data.equipment.size(),
			"A new run must restore the starting loadout.")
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
	var battle: Battle = await _start_battle(^"%DuoButton")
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
	battle = await _start_battle(^"%TrioButton")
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
	_click(hud.get_global_rect().get_center())


func _click(position: Vector2) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position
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
		await _check_loot_selection(battle, selection, inventory)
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
		_check(items.size() == (1 if pick_loot else 0), "Only loot dropped in the bag belongs there.")
		if pick_loot and items.size() == 1:
			var equipped: EquipmentLayout = inventory.get_equipment()
			var added: CombatEquipment = equipped.items().back()
			_check(items[0].id == &"energy_can" and added.id == &"energy_can"
				and items[0] != added and equipped.placement(added).position == Vector2i.ZERO,
				"Identical offers must stay separate and at their chosen destinations.")
			_check(inventory.get_bag().placement(items[0]) == Rect2i(0, 0, 2, 1)
				and inventory.get_bag().rotation(items[0]) == 1,
				"The bag must retain the placement and quarter turn chosen during loot.")
			var summary: Label = current_scene.get_node("%InventorySummary")
			_check(summary.visible and "25 or" in summary.text, "The menu must show the full gold reward.")
	return returned


func _check_loot_selection(battle: Battle, selection: LootSelection, inventory: RunInventory) -> void:
	await process_frame
	var options: Array[Button] = []
	for child in battle.get_node("%LootOffers").get_children():
		if child is Button:
			options.append(child)
	if options.size() != 5:
		_check(false, "Each offered copy must have its own drag source.")
		return
	var bag: EquipmentGrid = battle.get_node("%LootBag")
	var equipped: EquipmentGrid = battle.get_node("%LootEquipment")
	var budget: Label = selection.get_node("BudgetLabel")
	var hint: Label = selection.get_node("Hint")
	_check(options.all(func(button: Button) -> bool: return button.icon != null), "All offers must show their icons.")
	_drag(options[1].get_global_rect().get_center(), _cell_center(bag, Vector2i(3, 0)))
	_drag(options[0].get_global_rect().get_center(), _cell_center(bag, Vector2i(2, 0)))
	_check("90 / 100" in budget.text and "Budget dépassé" in hint.text,
		"An over-budget drop must leave the shield as the only staged item.")
	_click(options[1].get_global_rect().get_center())
	_drag(options[2].get_global_rect().get_center(), _cell_center(bag, Vector2i(4, 0)), true)
	_check(selection.get_placements().is_empty() and "ne tient pas" in hint.text,
		"A rotated offer cannot overflow the bag.")
	_drag(options[2].get_global_rect().get_center(), _cell_center(bag, Vector2i.ZERO), true)
	_drag(options[4].get_global_rect().get_center(), _cell_center(equipped, Vector2i(1, 1)))
	_check(selection.get_placements().size() == 1 and "verrouillé" in hint.text,
		"A loot drop cannot overwrite equipped gear.")
	_drag(options[4].get_global_rect().get_center(), _cell_center(equipped, Vector2i.ZERO))
	_check("16 / 100" in budget.text and selection.get_placements().size() == 2,
		"Both copies must count toward the budget when dropped into different grids.")
	var duplicate := RunInventory.LootPlacement.new(2, true, Vector2i.ZERO)
	_check(not inventory.claim(battle.rewards, [duplicate, duplicate])
		and inventory.get_gold() == 0 and inventory.get_items().is_empty() and current_scene == battle,
		"The staged choices must not change the run, and a repeated offer must not be claimable.")


func _check_preparation() -> void:
	var inventory: RunInventory = root.get_node("SessionInventory")
	var equipment: EquipmentLayout = inventory.get_equipment()
	var bag: EquipmentLayout = inventory.get_bag()
	var equipped_grid: EquipmentGrid = current_scene.get_node("%EquippedItems")
	var bag_grid: EquipmentGrid = current_scene.get_node("%BagItems")
	await process_frame
	_check(bag_grid.custom_minimum_size == Vector2(5, 4) * EquipmentGrid.CELL_SIZE
		and bag_grid.get_child_count() == 1, "The preparation screen must display the 5 × 4 bag and its loot.")
	if bag.items().size() != 1:
		return
	var shield: CombatEquipment = equipment.items()[1]
	var apple: CombatEquipment = equipment.items()[3]
	var loot_can: CombatEquipment = bag.items()[0]
	var other_can: CombatEquipment = equipment.items().back()
	var shield_start: Rect2i = equipment.placement(shield)
	_drag(_cell_center(equipped_grid, shield_start.position), _cell_center(bag_grid, Vector2i(4, 3)))
	_check(equipment.placement(shield) == shield_start and not bag.has_item(shield),
		"A transfer outside the bag must leave both layouts unchanged.")
	_drag(_cell_center(equipped_grid, Vector2i.ZERO), _cell_center(bag_grid, Vector2i(2, 0)))
	_drag(_cell_center(equipped_grid, shield_start.position), _cell_center(bag_grid, Vector2i.ZERO),
		false, Color("#ffd079"))
	await process_frame
	var held := root.gui_get_drag_data() as EquipmentGrid.Drag
	_check(held != null and held.item == loot_can and held.turns == 1
		and bag_grid.visible_layout().has_item(shield) and not bag_grid.visible_layout().has_item(loot_can),
		"An overlap with one distinct item must replace it and carry the displaced item in its original orientation.")
	_drop_in_headless(_cell_center(bag_grid, Vector2i(1, 0)), Color("#ff7178"))
	_check(bag.has_item(loot_can) and equipment.placement(shield) == shield_start
		and bag.placement(other_can).position == Vector2i(2, 0),
		"Overlapping two objects later in the chain must restore its initial state.")
	_drag(_cell_center(equipped_grid, shield_start.position), _cell_center(bag_grid, Vector2i.ZERO))
	await process_frame
	_cancel_drag()
	await process_frame
	_check(not root.gui_is_dragging() and bag.has_item(loot_can) and equipment.has_item(shield),
		"Escape must cancel the entire exchange.")
	_drag(_cell_center(equipped_grid, shield_start.position), _cell_center(bag_grid, Vector2i.ZERO))
	await process_frame
	_drop_in_headless(_cell_center(equipped_grid, shield_start.position), Color("#58edac"))
	_check(bag.has_item(shield) and not bag.has_item(loot_can)
		and bag.has_item(other_can) and equipment.placement(loot_can).position == shield_start.position
		and equipment.rotation(loot_can) == 1,
		"Dragging between grids must transfer the correct instance and preserve its rotation.")

	var battle: Battle = await _start_battle(^"%ContinueButton")
	if battle == null:
		return
	var enemy: Combatant = battle.enemies[0]
	enemy.data = enemy.data.duplicate()
	enemy.data.atb_fill_seconds = 100.0
	battle._atb[enemy] = 0.0
	if not await _wait_until(func() -> bool: return battle._phase == Battle.Phase.HERO_CHOICE):
		_check(false, "The continued battle did not reach the hero turn.")
		return
	_check(not battle.defense.guard_available and not battle._can_use(other_can)
		and not inventory.arrange(shield, false, Vector2i.ZERO),
		"The bag must not provide guard, usable items or transfers in combat.")
	var combat_grid: EquipmentGrid = battle.get_node("%EquipmentGrid")
	var pass_button: Button = battle.get_node("%PassButton")
	_drag(_cell_center(combat_grid, shield_start.position), _cell_center(combat_grid, Vector2i(2, 1)))
	await process_frame
	_check(root.gui_is_dragging() and pass_button.disabled and not battle._can_use(loot_can),
		"An unfinished exchange must not let the hero act or finish the turn.")
	_cancel_drag()
	await process_frame
	_check(not pass_button.disabled and equipment.placement(loot_can).position == shield_start.position,
		"Cancelling must restore the combat controls and original placement.")
	_drag(_cell_center(combat_grid, shield_start.position), _cell_center(combat_grid, Vector2i.ZERO), true)
	battle._on_item_pressed(loot_can)
	if not await _wait_until(func() -> bool: return battle._phase == Battle.Phase.HERO_CHOICE):
		_check(false, "The looted can did not finish its action.")
		return
	battle._on_item_pressed(apple)
	if not await _wait_until(func() -> bool: return battle._phase == Battle.Phase.HERO_CHOICE):
		_check(false, "The apple did not finish its action.")
		return
	battle._end_battle("Défaite...")
	battle._on_menu_pressed()
	await scene_changed
	_check(inventory.get_gold() == 25 and inventory.uses_left(loot_can) == loot_can.max_uses - 1
		and inventory.uses_left(other_can) == other_can.max_uses
		and equipment.placement(loot_can).position == Vector2i.ZERO
		and equipment.rotation(loot_can) == 2
		and not equipment.has_item(apple) and not bag.has_item(apple),
		"Positions, separate charges and consumed items must persist after leaving the continued battle.")


func _cell_center(grid: EquipmentGrid, cell: Vector2i) -> Vector2:
	return grid.get_global_transform_with_canvas() * ((Vector2(cell) + Vector2(0.5, 0.5)) * EquipmentGrid.CELL_SIZE)


func _cancel_drag() -> void:
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)


func _drag(from: Vector2, to: Vector2, rotate: bool = false, expected_color: Color = Color.TRANSPARENT) -> void:
	var approach := InputEventMouseMotion.new()
	approach.position = from
	root.push_input(approach, true)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = from
	press.pressed = true
	root.push_input(press, true)
	var start := InputEventMouseMotion.new()
	start.position = from + Vector2(14, 0)
	start.relative = Vector2(14, 0)
	start.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(start, true)
	_check(root.gui_is_dragging(), "Expected an active drag from %s (hover: %s)." % [from, root.gui_get_hovered_control()])
	if rotate:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_R
		key.pressed = true
		root.push_input(key, true)
	_drop_in_headless(to, expected_color)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = to
	root.push_input(release, true)


func _drop_in_headless(to: Vector2, expected_color: Color = Color.TRANSPARENT) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion, true)
	# The headless display server has no OS cursor position for native drop coordinates.
	var target: Control = root.gui_get_hovered_control()
	var grid := target as EquipmentGrid
	if grid == null and target != null:
		grid = target.get_parent() as EquipmentGrid
	var data := root.gui_get_drag_data() as EquipmentGrid.Drag
	if grid != null:
		var local: Vector2 = grid.get_global_transform_with_canvas().affine_inverse() * to
		if grid._can_drop_data(local, data):
			if expected_color != Color.TRANSPARENT:
				grid._highlight_drop(local, data)
				var rect := Rect2i(grid._cell_at(local), EquipmentLayout.rotated_size(data.item, data.turns))
				_check(grid._drop_highlight.visible and grid._drop_highlight.tint == expected_color
					and grid._drop_highlight.cells == rect,
					"The preview must cover exactly the rotated footprint and show the drop result.")
			grid._drop_data(local, data)
	root.gui_cancel_drag()
	if grid != null:
		grid._clear_drop_highlight()


func _check_full_bag() -> void:
	var inventory := RunInventory.new()
	for batch in 5:
		var top := RunInventory.LootPlacement.new(2, true, Vector2i(batch, 0))
		var bottom := RunInventory.LootPlacement.new(4, true, Vector2i(batch, 2))
		_check(inventory.claim(REWARDS, [top, bottom]), "Ten vertical cans should fit in the 5 × 4 bag.")
	var gold: int = inventory.get_gold()
	var apple := RunInventory.LootPlacement.new(0, true, Vector2i.ZERO)
	_check(not inventory.claim(REWARDS, [apple])
		and inventory.get_items().size() == 10 and inventory.get_gold() == gold,
		"An overflowing reward must not grant partial loot or gold.")
	_check(inventory.claim(REWARDS, []) and inventory.get_gold() == gold + REWARDS.gold,
		"A full bag must still allow claiming gold alone.")
	inventory.free()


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
