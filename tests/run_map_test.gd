extends SceneTree

const MENU_SCENE: String = "res://features/main_menu/main_menu.tscn"

var _inventory: RunInventory
var _failures: Array[String] = []
var _checkpoint_path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_inventory = root.get_node("SessionInventory")
	_checkpoint_path = "user://run_map_test_%d.cfg" % OS.get_process_id()
	_check(_inventory.load_checkpoint(_checkpoint_path), "Could not enable the test checkpoint.")
	if change_scene_to_file(MENU_SCENE) != OK or not await _wait_for_menu():
		_check(false, "Could not load the main menu.")
	else:
		await _check_event_route()
		if current_scene != null and current_scene.scene_file_path == MENU_SCENE:
			await _check_elite_route()
	if FileAccess.file_exists(_checkpoint_path):
		_check(DirAccess.remove_absolute(_checkpoint_path) == OK, "Could not remove the test checkpoint.")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Run map test passed.")
	quit(0 if _failures.is_empty() else 1)


func _check_event_route() -> void:
	_press(^"%StartMapButton")
	_check(_inventory.get_health() == 100 and not _inventory.choose_map_stop(RunMap.Stop.END),
		"Starting a run must grant full health without allowing the player to skip ahead.")
	var duel: Battle = await _open_battle(^"%FirstStop")
	if duel == null:
		return
	var spent_item: CombatEquipment
	var stored_item: CombatEquipment
	for item in _inventory.get_equipment().items():
		if item.consumed_when_empty and item.max_uses == 1:
			spent_item = item
		elif item.action == CombatEquipment.Action.GUARD:
			stored_item = item
	if spent_item == null or stored_item == null:
		_check(false, "The duel needs a starting consumable and shield for the carry-over test.")
		return
	_inventory.consume_use(spent_item)
	duel.hero.take_damage(40)
	if not await _win(duel):
		return
	_check(_inventory.get_health() == 60 and _inventory.get_gold() == 25
		and _inventory.get_map_choices() == [RunMap.Stop.EVENT, RunMap.Stop.ELITE],
		"Returning after the duel must record health, gold and the two connected stops.")
	var reloaded := RunInventory.new()
	_check(reloaded.load_checkpoint(_checkpoint_path) and reloaded.get_health() == 60
		and reloaded.get_gold() == 25 and reloaded.get_encounter().is_empty()
		and reloaded.get_map_choices() == [RunMap.Stop.EVENT, RunMap.Stop.ELITE],
		"Returning to the menu must commit the result, not leave the duel pending on disk.")
	reloaded.free()
	_check(_inventory.arrange(stored_item, true, Vector2i.ZERO),
		"The shield must be transferable between map encounters.")
	_press(^"%FirstStop")
	var event_health: int = _inventory.get_health()
	var event_gold: int = _inventory.get_gold()
	_check((event_health == 80 and event_gold == 25) or (event_health == 60 and event_gold == 35),
		"The event must grant exactly one of its two rewards.")
	_check(not _inventory.choose_map_stop(RunMap.Stop.EVENT),
		"The event must not be farmable.")
	_press(^"%FirstStop")
	_press(^"%BuyHeal")
	var healed_pv: int = mini(event_health + 30, 100)
	var heal_button: Button = current_scene.get_node("%BuyHeal")
	_check(_inventory.get_health() == healed_pv and _inventory.get_gold() == event_gold - 15
		and heal_button.disabled and not _inventory.can_buy_map_heal(),
		"The merchant must cap the heal, charge once and disable subsequent purchases.")
	var patrol: Battle = await _open_battle(^"%FirstStop")
	if patrol == null:
		return
	_check(patrol.enemies.size() == 2 and patrol.hero.current_health == healed_pv
		and _inventory.get_bag().has_item(stored_item) and not patrol.defense.guard_available
		and not _inventory.get_equipment().has_item(spent_item),
		"The patrol must load the carried health, bag and consumed equipment.")
	if not await _win(patrol):
		return
	_press(^"%FirstStop")
	_check(_inventory.get_map_stop() == RunMap.Stop.END and _inventory.get_map_choices().is_empty()
		and _inventory.get_gold() == event_gold - 15 + 25,
		"The arrival must end the run after the second victory without duplicating gold.")


func _check_elite_route() -> void:
	_press(^"%StartMapButton")
	_check(_inventory.get_gold() == 0 and _inventory.get_bag().items().is_empty(),
		"A new map run must not inherit the previous run's wallet or bag.")
	var duel: Battle = await _open_battle(^"%FirstStop")
	if duel == null:
		return
	duel.hero.take_damage(13)
	if not await _win(duel):
		return
	var elite: Battle = await _open_battle(^"%SecondStop")
	if elite == null:
		return
	_check(elite.enemies.size() == 3 and elite.hero.current_health == 87,
		"The elite branch must load all three opponents and the duel's remaining health.")
	if not await _win(elite):
		return
	_check(_inventory.get_gold() == 70 and _inventory.get_map_choices() == [RunMap.Stop.MERCHANT],
		"The elite must add its bonus to ordinary combat loot before unlocking the merchant.")
	_press(^"%FirstStop")
	var patrol: Battle = await _open_battle(^"%FirstStop")
	if patrol == null:
		return
	_check(_inventory.get_death_jokers() == RunInventory.DEFAULT_DEATH_JOKERS,
		"A fresh run must start with two death jokers.")
	patrol.hero.spend_stamina(patrol.hero.current_stamina)
	patrol.hero.take_damage(patrol.hero.current_health)
	_check(patrol.hero.is_alive() and patrol.hero.current_health == 50
		and patrol.hero.current_stamina == patrol.hero.data.max_stamina
		and _inventory.get_death_jokers() == 1 and not patrol._check_battle_end(),
		"The first death must consume a joker and revive the hero at 50% health and 100% energy.")
	patrol.hero.spend_stamina(30)
	patrol.hero.take_damage(patrol.hero.current_health)
	_check(patrol.hero.is_alive() and patrol.hero.current_health == 50
		and patrol.hero.current_stamina == patrol.hero.data.max_stamina
		and _inventory.get_death_jokers() == 0 and not patrol._check_battle_end(),
		"The second death must consume the last joker and revive the hero again.")
	patrol.hero.take_damage(patrol.hero.current_health)
	patrol._check_battle_end()
	_press(^"%MenuButton")
	_check(await _wait_for_menu() and _inventory.get_health() == 0
		and _inventory.get_death_jokers() == 0
		and _inventory.get_map_choices().is_empty() and _inventory.get_gold() == 70,
		"A defeat with no jokers left must end the route without unlocking the arrival or awarding gold.")


func _open_battle(button: NodePath) -> Battle:
	_press(button)
	for frame in 10:
		await process_frame
		if current_scene is Battle:
			return current_scene as Battle
	_check(false, "The selected stop did not open a battle.")
	return null


func _win(battle: Battle) -> bool:
	for enemy in battle.enemies:
		enemy.take_damage(enemy.current_health)
	battle._check_battle_end()
	_press(^"%MenuButton")
	var returned: bool = await _wait_for_menu()
	_check(returned, "Validating combat loot did not return to the map.")
	return returned


func _wait_for_menu() -> bool:
	for frame in 10:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == MENU_SCENE:
			return true
	return false


func _press(path: NodePath) -> void:
	var button: Button = current_scene.get_node(path)
	_check(button.visible and not button.disabled, "Expected an available button: %s." % path)
	if button.visible and not button.disabled:
		button.pressed.emit()


func _check(condition: bool, failure: String) -> void:
	if not condition:
		_failures.append(failure)
