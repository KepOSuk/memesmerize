extends SceneTree

const HERO: CombatantData = preload("res://features/combat/resources/hero_data.tres")
const REWARDS: BattleRewards = preload("res://features/combat/resources/patrol_rewards.tres")
const MENU: PackedScene = preload("res://features/main_menu/main_menu.tscn")

var _failures: Array[String] = []
var _profile_path: String
var _run_path: String
var _trinket_path: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var prefix: String = "user://save_test_%d" % OS.get_process_id()
	_profile_path = prefix + "_profile.cfg"
	_run_path = prefix + "_run.cfg"
	_trinket_path = prefix + "_trinkets.cfg"
	_check_mastery()
	_check_run()
	_check_trinkets()
	for path: String in [_profile_path, _run_path, _trinket_path,
			_profile_path + ".tmp", _run_path + ".tmp", _trinket_path + ".tmp"]:
		if FileAccess.file_exists(path):
			_check(DirAccess.remove_absolute(path) == OK, "Could not remove test save: " + path)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("Profile and run save tests passed.")
	quit(0 if _failures.is_empty() else 1)


func _check_mastery() -> void:
	var staff: CombatEquipment = HERO.equipment[0]
	var legacy := ConfigFile.new()
	legacy.set_value("mastery", "uses", {"staff": 0, "shield": 4})
	_check(legacy.save(_profile_path) == OK, "Could not write legacy profile.")
	var mastery := EquipmentMasteryTracker.new()
	_check(mastery.load_profile(_profile_path) and mastery.get_use_count(&"shield") == 4,
		"An unversioned mastery-only profile migrates without losing another item's count.")
	var thresholds: Array[int] = [1, 3, 8]
	for count in range(9):
		for index in thresholds.size():
			_check(mastery.is_attack_unlocked(staff, staff.alternative_attacks[index]) == (count >= thresholds[index]),
				"Unexpected unlock state for index %d at %d uses." % [index, count])
		if count < 8:
			mastery.record_use(staff)
	mastery.free()
	var reloaded := EquipmentMasteryTracker.new()
	_check(reloaded.load_profile(_profile_path) and reloaded.get_use_count(staff.id) == 8,
		"The migrated profile keeps the latest counter after reopening.")
	var revised_attack: AttackData = staff.alternative_attacks[2].duplicate()
	revised_attack.mastery_uses = 20
	_check(reloaded.is_attack_unlocked(staff, revised_attack),
		"An earned unlock remains available even if its threshold later rises.")
	reloaded.free()


func _check_run() -> void:
	var run := RunInventory.new()
	_check(run.load_checkpoint(_run_path) and run.start_map(HERO), "Could not start a saved map.")
	var can: CombatEquipment = HERO.equipment[2]
	var encounter: String = RunMap.encounter(RunMap.Stop.DUEL)
	_check(run.choose_map_stop(RunMap.Stop.DUEL) and run.begin_battle(HERO.equipment), "Could not enter the duel.")
	run.consume_use(can)
	_check(run.consume_death_joker() and run.get_death_jokers() == 1,
		"Using a death joker during combat must decrement the run counter.")
	var pending := RunInventory.new()
	_check(pending.load_checkpoint(_run_path) and pending.get_encounter() == encounter
		and pending.get_health() == HERO.max_health
		and pending.get_death_jokers() == RunInventory.DEFAULT_DEATH_JOKERS
		and pending.uses_left(_find_can(pending.get_equipment())) == can.max_uses,
		"A closed game mid-fight resumes the pending encounter before spending consumables or jokers.")
	pending.free()

	_check(run.claim(REWARDS, [RunInventory.LootPlacement.new(2, true, Vector2i.ZERO, 1)]),
		"Could not claim the duplicate can into the bag.")
	run.end_battle()
	run.finish_map_battle(50)
	_check(run.choose_map_stop(RunMap.Stop.ELITE) and run.begin_battle(HERO.equipment), "Could not enter the elite fight.")
	_check(run.claim(REWARDS, []), "Could not claim gold after the elite fight.")
	run.end_battle()
	run.finish_map_battle(50)
	_check(run.choose_map_stop(RunMap.Stop.MERCHANT) and run.buy_map_heal(), "Could not buy the merchant's heal.")
	var gold: int = run.get_gold()
	run.free()

	var resumed := RunInventory.new()
	if not resumed.load_checkpoint(_run_path):
		_check(false, "Could not reopen the committed checkpoint.")
		resumed.free()
		return
	var equipped_can: CombatEquipment = _find_can(resumed.get_equipment())
	var bag_can: CombatEquipment = _find_can(resumed.get_bag())
	_check(equipped_can != null and bag_can != null and equipped_can != bag_can
		and resumed.uses_left(equipped_can) == can.max_uses - 1 and resumed.uses_left(bag_can) == can.max_uses
		and resumed.get_bag().rotation(bag_can) == 1 and resumed.get_bag().placement(bag_can).position == Vector2i.ZERO,
		"Identical item IDs restore as separate copies with individual charges and placement.")
	_check(resumed.get_map_stop() == RunMap.Stop.MERCHANT and resumed.get_health() == 80
		and resumed.get_death_jokers() == 1
		and resumed.get_gold() == gold and not resumed.can_buy_map_heal()
		and resumed.get_map_choices() == [RunMap.Stop.PATROL],
		"The checkpoint keeps the path, health, jokers, gold, and used merchant service.")
	_check(resumed.start_map(HERO) and resumed.get_gold() == 0 and resumed.get_items().is_empty()
		and resumed.get_health() == HERO.max_health
		and resumed.get_death_jokers() == RunInventory.DEFAULT_DEATH_JOKERS
		and resumed.uses_left(can) == can.max_uses,
		"A new run resets run resources, jokers and consumables.")
	var profile := EquipmentMasteryTracker.new()
	var staff: CombatEquipment = HERO.equipment[0]
	_check(profile.load_profile(_profile_path) and profile.is_attack_unlocked(staff, staff.alternative_attacks[2]),
		"The new run still has the earned profile options.")
	profile.free()
	resumed.free()


func _check_trinkets() -> void:
	var definitions: Array[TrinketData] = []
	for index in 4:
		var definition := TrinketData.new()
		definition.id = StringName("test_trinket_%d" % index)
		definition.display_name = "Test %d" % index
		definition.featured_material = StringName("test_material_%d" % index)
		definition.material_chance_percent = 25
		var first := TrinketLevel.new()
		first.recovery_tag = &"drink"
		first.recovery_percent = 10
		var second: TrinketLevel = first.duplicate()
		second.recovery_percent = 15
		var third: TrinketLevel = second.duplicate()
		third.offer_tag = &"drink"
		third.offer_chance_percent = 20
		definition.levels = [first, second, third]
		definitions.append(definition)
	var run := RunInventory.new()
	run.reward_profile = RewardProfile.new(definitions)
	var profile: RewardProfile = run.reward_profile
	_check(profile.load_profile(_trinket_path) and profile.owned().is_empty()
		and profile.featured().is_empty(), "A fresh profile has no trinkets or featured bonuses.")
	_check(run.load_checkpoint(_run_path), "Could not load a run with no equipped trinkets.")
	var rewards := BattleRewards.new()
	for definition in definitions:
		rewards.trinket_ids.append(definition.id)
	_check(run.claim(rewards, []), "A victory can grant unique trinkets without selecting equipment.")
	var featured: PackedStringArray = profile.featured()
	var unique: Dictionary[String, bool] = {}
	for id in featured:
		unique[id] = true
	_check(featured.size() in [2, 3] and unique.size() == featured.size()
		and profile.featured() == featured, "The preview draws two or three distinct, stable candidates.")
	if featured.is_empty():
		run.free()
		return
	var featured_id := StringName(featured[0])
	var featured_data: TrinketData = profile.definition(featured_id)
	_check(profile.upgrade(featured_id), "The second rank can be earned by a future progression source.")
	_check(not profile.set_selected([featured[0], featured[0]])
		and not profile.set_selected([featured[0], "not_owned"])
		and not profile.set_selected(["one", "two", "three"]), "Invalid loadouts are rejected.")
	_check_trinket_picker(profile, featured_id)
	_check(run.start_map(HERO), "Could not start with the selected trinket.")
	_check(profile.upgrade(featured_id) and run.claim(rewards, [])
		and profile.rank(featured_id) == 3 and profile.owned().size() == 4,
		"A repeated unique reward cannot reset the upgraded rank or duplicate an item.")
	_check(run.trinket_loadout.recovery_amount([&"drink"], 20) == 23
		and run.trinket_loadout.recovery_amount([&"food"], 20) == 20
		and is_equal_approx(run.trinket_loadout.offer_chance([&"drink"], 0.5), 0.5),
		"A mid-run upgrade does not change the active rank or apply to other tags.")
	_check(is_equal_approx(run.trinket_loadout.material_chance(featured_data.featured_material, 0.8), 1.0)
		and is_equal_approx(run.trinket_loadout.material_chance(
			profile.definition(StringName(featured[1])).featured_material, 0.8), 0.8),
		"Only actually equipped featured trinkets boost their specific material.")
	var drop := MaterialDrop.new()
	drop.id = featured_data.featured_material
	drop.display_name = "Test material"
	drop.amount = 2
	drop.chance = 0.8
	rewards.materials = [drop]
	var unavailable: MaterialDrop = drop.duplicate()
	unavailable.id = &"unavailable"
	unavailable.chance = 0.0
	rewards.materials.append(unavailable)
	var rolled: BattleRewards = rewards.roll(run.trinket_loadout)
	_check(rolled.materials == [drop] and run.claim(rolled, []) and profile.material_count(drop.id) == 2,
		"Guaranteed modified material drops are credited outside the equipment budget; zero-probability drops are excluded.")
	run.save_checkpoint()
	run.free()

	var resumed := RunInventory.new()
	resumed.reward_profile = RewardProfile.new(definitions)
	var reopened: RewardProfile = resumed.reward_profile
	_check(reopened.load_profile(_trinket_path) and reopened.rank(featured_id) == 3
		and reopened.material_count(drop.id) == 2, "Materials persist without loading any run checkpoint.")
	_check(resumed.load_checkpoint(_run_path)
		and is_equal_approx(resumed.trinket_loadout.material_chance(drop.id, 0.8), 1.0)
		and is_equal_approx(resumed.trinket_loadout.offer_chance([&"drink"], 0.5), 0.5),
		"Reopening the run preserves its original loadout and active bonuses.")
	_check(reopened.set_selected([String(featured_id)]) and resumed.start_map(HERO)
		and is_equal_approx(resumed.trinket_loadout.offer_chance([&"drink"], 0.5), 0.6)
		and is_equal_approx(resumed.trinket_loadout.offer_chance([&"food"], 0.5), 0.5)
		and reopened.material_count(drop.id) == 2,
		"A new run applies the upgraded chance but keeps the permanent material stock.")
	_check(resumed.claim(rolled, []) and reopened.material_count(drop.id) == 4,
		"Materials from different runs accumulate in the same profile.")
	resumed.free()


func _check_trinket_picker(profile: RewardProfile, featured_id: StringName) -> void:
	var session: RunInventory = root.get_node("SessionInventory")
	var original: RewardProfile = session.reward_profile
	session.reward_profile = profile
	var menu: Node = MENU.instantiate()
	root.add_child(menu)
	var picker: MenuButton = menu.get_node("%TrinketPicker")
	var popup: PopupMenu = picker.get_popup()
	var first: int = profile.owned().find(featured_id)
	var second: int = (first + 1) % profile.owned().size()
	var third: int = (first + 2) % profile.owned().size()
	_check(picker.visible and "loot" in popup.get_item_text(first),
		"The pre-run picker shows the featured material bonus before selection.")
	popup.index_pressed.emit(first)
	popup.index_pressed.emit(second)
	_check(popup.is_item_checked(first) and popup.is_item_checked(second) and popup.is_item_disabled(third),
		"The picker prevents adding a third trinket.")
	popup.index_pressed.emit(second)
	_check(not popup.is_item_disabled(third) and profile.selected() == PackedStringArray([String(featured_id)]),
		"Removing a trinket frees its slot before the run.")
	menu.free()
	session.reward_profile = original


func _find_can(layout: EquipmentLayout) -> CombatEquipment:
	if layout != null:
		for item in layout.items():
			if item.id == &"energy_can":
				return item
	return null


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
