class_name RunInventory
extends Node

const BAG_DIMENSIONS := Vector2i(5, 4)
const DEFAULT_DEATH_JOKERS: int = 2
const CHECKPOINT_PATH := "user://run.cfg"
const HERO_DATA: CombatantData = preload("res://features/combat/resources/hero_data.tres")
const PATROL_REWARDS: BattleRewards = preload("res://features/combat/resources/patrol_rewards.tres")

class LootPlacement extends RefCounted:
	var index: int
	var to_bag: bool
	var origin: Vector2i
	var turns: int

	func _init(offer_index: int, in_bag: bool, cell: Vector2i, rotation: int = 0) -> void:
		index = offer_index
		to_bag = in_bag
		origin = cell
		turns = rotation


var _gold: int = 0
var _equipment: EquipmentLayout
var _bag := EquipmentLayout.new(BAG_DIMENSIONS, false)
var _uses: Dictionary[CombatEquipment, int] = {}
var _battle_active: bool = false
var _encounter: String = ""
var _map_stop: RunMap.Stop = RunMap.Stop.NONE
var _map_battle_pending: bool = false
var _health: int = 0
var _max_health: int = 0
var _death_jokers: int = DEFAULT_DEATH_JOKERS
var _merchant_used: bool = false
var _map_message: String = ""
var _checkpoint_path: String
var reward_profile := RewardProfile.new()
var trinket_loadout := TrinketLoadout.new()


func _ready() -> void:
	if get_parent() == get_tree().root and get_tree().get_script() == null:
		reward_profile.load_profile(RewardProfile.PROFILE_PATH)
		load_checkpoint(CHECKPOINT_PATH)


func start_new_run(encounter: String) -> void:
	if _battle_active:
		push_error("Impossible de relancer une run pendant un combat.")
		return
	_encounter = encounter
	_gold = 0
	_equipment = null
	_bag = EquipmentLayout.new(BAG_DIMENSIONS, false)
	_uses.clear()
	_map_stop = RunMap.Stop.NONE
	_map_battle_pending = false
	_health = 0
	_max_health = 0
	_death_jokers = DEFAULT_DEATH_JOKERS
	_merchant_used = false
	_map_message = ""
	trinket_loadout = reward_profile.start_loadout()


func start_map(hero: CombatantData) -> bool:
	if _battle_active or hero == null or hero.max_health <= 0:
		push_error("Impossible de démarrer la carte avec ces données de run.")
		return false
	var layout := EquipmentLayout.new()
	if not layout.setup(hero.equipment):
		return false
	start_new_run("")
	_set_initial_equipment(layout, hero.equipment)
	_map_stop = RunMap.Stop.START
	_max_health = hero.max_health
	_health = _max_health
	save_checkpoint()
	return true


func has_map() -> bool:
	return _map_stop != RunMap.Stop.NONE


func get_map_stop() -> RunMap.Stop:
	return _map_stop


func get_map_message() -> String:
	return _map_message


func get_health() -> int:
	return _health


func get_max_health() -> int:
	return _max_health


func get_death_jokers() -> int:
	return _death_jokers


func consume_death_joker() -> bool:
	if not _battle_active or _death_jokers <= 0:
		return false
	_death_jokers -= 1
	return true


func get_map_choices() -> Array[RunMap.Stop]:
	if not has_map() or _health == 0 or _battle_active:
		return []
	if _map_battle_pending:
		return [_map_stop]
	return RunMap.connections(_map_stop)


func choose_map_stop(stop: RunMap.Stop) -> bool:
	if stop not in get_map_choices():
		push_warning("Étape inaccessible : %s." % RunMap.title(stop))
		return false
	_map_stop = stop
	_map_message = ""
	_map_battle_pending = not RunMap.encounter(stop).is_empty()
	if stop == RunMap.Stop.EVENT:
		if _health < _max_health and randf() < 0.5:
			var healed: int = mini(RunMap.EVENT_HEAL, _max_health - _health)
			_health += healed
			_map_message = "Un kit de secours : +%d PV." % healed
		else:
			_gold += RunMap.EVENT_GOLD
			_map_message = "Une bourse oubliée : +%d or." % RunMap.EVENT_GOLD
	elif stop == RunMap.Stop.END:
		_map_message = "Run terminée !"
	save_checkpoint()
	return true


func can_buy_map_heal() -> bool:
	return _map_stop == RunMap.Stop.MERCHANT and not _battle_active and not _merchant_used \
		and _health > 0 and _health < _max_health and _gold >= RunMap.HEAL_PRICE


func buy_map_heal() -> bool:
	if not can_buy_map_heal():
		push_warning("Le soin du marchand est indisponible.")
		return false
	var healed: int = mini(RunMap.HEAL_AMOUNT, _max_health - _health)
	_health += healed
	_gold -= RunMap.HEAL_PRICE
	_merchant_used = true
	_map_message = "Soin acheté : +%d PV." % healed
	save_checkpoint()
	return true


func finish_map_battle(remaining_health: int) -> void:
	if not _map_battle_pending or remaining_health < 0 or remaining_health > _max_health:
		push_error("Résultat de combat invalide pour la carte.")
		return
	_health = remaining_health
	_map_battle_pending = false
	_map_message = "Run terminée · défaite." if _health == 0 else "Victoire · étape franchie."
	save_checkpoint()


func get_encounter() -> String:
	if has_map():
		return RunMap.encounter(_map_stop) if _map_battle_pending else ""
	return _encounter


func begin_battle(starting_equipment: Array[CombatEquipment]) -> bool:
	if _battle_active:
		push_error("Un combat utilise déjà cet inventaire.")
		return false
	if _equipment == null:
		var layout := EquipmentLayout.new()
		if not layout.setup(starting_equipment):
			return false
		_set_initial_equipment(layout, starting_equipment)
	_equipment.reset_timers()
	_battle_active = true
	save_checkpoint()
	return true


func _set_initial_equipment(layout: EquipmentLayout, starting_equipment: Array[CombatEquipment]) -> void:
	_equipment = layout
	for item in starting_equipment:
		_uses[item] = item.max_uses


func end_battle() -> void:
	_battle_active = false


func get_equipment() -> EquipmentLayout:
	return _equipment


func get_bag() -> EquipmentLayout:
	return _bag


func uses_left(item: CombatEquipment) -> int:
	return _uses.get(item, 0)


func consume_use(item: CombatEquipment) -> void:
	if not _battle_active or not _equipment.has_item(item) or uses_left(item) <= 0:
		push_error("Objet indisponible pour la consommation.")
		return
	_uses[item] -= 1
	if item.consumed_when_empty and _uses[item] == 0:
		_equipment.remove(item)
		_uses.erase(item)


func arrange(item: CombatEquipment, to_bag: bool, origin: Vector2i, turns: int = -1) -> bool:
	if _battle_active or _equipment == null:
		push_warning("Le rangement du sac est réservé à la préparation hors combat.")
		return false
	var source: EquipmentLayout = _bag if _bag.has_item(item) else _equipment
	var destination: EquipmentLayout = _bag if to_bag else _equipment
	if not source.has_item(item):
		push_error("Objet absent de l'inventaire.")
		return false
	if not source.transfer(item, destination, origin, turns):
		return false
	save_checkpoint()
	return true


func get_gold() -> int:
	return _gold


func get_items() -> Array[CombatEquipment]:
	return _bag.items()


func claim(rewards: BattleRewards, placements: Array[LootPlacement]) -> bool:
	if rewards == null or not rewards.is_valid():
		push_error("Récompenses de combat invalides.")
		return false
	var indices: Array[int] = []
	for placement in placements:
		if placement == null:
			push_warning("Placement de loot manquant.")
			return false
		indices.append(placement.index)
	var cost: int = rewards.selection_cost(indices)
	if cost < 0 or cost > rewards.selection_budget:
		push_warning("Sélection de loot invalide ou hors budget.")
		return false
	var bag: EquipmentLayout = _bag
	var equipment: EquipmentLayout = _equipment
	if not placements.is_empty():
		bag = _bag.copy()
		equipment = _equipment.copy() if _equipment != null else null
		if bag == null or (_equipment != null and equipment == null):
			return false
	var obtained: Array[CombatEquipment] = []
	for placement in placements:
		var destination: EquipmentLayout = bag if placement.to_bag else equipment
		var item: CombatEquipment = rewards.offers[placement.index].item.duplicate()
		if destination == null or not destination.add(item, placement.origin, placement.turns):
			push_warning("Emplacement de loot indisponible : %s." % item.display_name)
			return false
		obtained.append(item)
	if not reward_profile.claim(rewards.trinket_ids, rewards.materials):
		return false
	_gold += rewards.gold
	for item in obtained:
		_uses[item] = item.max_uses
	_bag = bag
	_equipment = equipment
	return true


func save_checkpoint() -> void:
	if _checkpoint_path.is_empty() or _equipment == null:
		return
	var config := ConfigFile.new()
	config.set_value("run", "state", {
		"gold": _gold,
		"encounter": _encounter,
		"stop": int(_map_stop),
		"battle_pending": _map_battle_pending,
		"health": _health,
		"max_health": _max_health,
		"death_jokers": _death_jokers,
		"merchant_used": _merchant_used,
		"message": _map_message,
		"equipment": _encode_layout(_equipment),
		"bag": _encode_layout(_bag),
		"trinkets": trinket_loadout.serialize(),
	})
	SaveFile.write(config, _checkpoint_path)


func load_checkpoint(path: String) -> bool:
	if _battle_active:
		push_error("Impossible de charger une run pendant un combat.")
		return false
	var config := ConfigFile.new()
	var error: Error = SaveFile.read(config, path)
	if error == ERR_FILE_NOT_FOUND:
		_checkpoint_path = path
		return true
	if error != OK:
		return false
	var state: Variant = config.get_value("run", "state", false)
	if not state is Dictionary or not _valid_checkpoint(state):
		push_error("Point de reprise de run invalide : %s." % path)
		return false
	var equipment := EquipmentLayout.new()
	var bag := EquipmentLayout.new(BAG_DIMENSIONS, false)
	var uses: Dictionary[CombatEquipment, int] = {}
	var catalog: Dictionary[StringName, CombatEquipment] = {}
	for item in HERO_DATA.equipment:
		catalog[item.id] = item
	for offer in PATROL_REWARDS.offers:
		catalog[offer.item.id] = offer.item
	if not _decode_layout(state["equipment"], equipment, catalog, uses) \
			or not _decode_layout(state["bag"], bag, catalog, uses):
		push_error("Inventaire du point de reprise invalide : %s." % path)
		return false
	var loadout := TrinketLoadout.new()
	if state.has("trinkets") and not loadout.restore(state["trinkets"], reward_profile):
		push_error("Babioles du point de reprise invalides : %s." % path)
		return false
	_gold = state["gold"]
	_encounter = state["encounter"]
	_map_stop = state["stop"] as RunMap.Stop
	_map_battle_pending = state["battle_pending"]
	_health = state["health"]
	_max_health = state["max_health"]
	_death_jokers = state.get("death_jokers", DEFAULT_DEATH_JOKERS)
	_merchant_used = state["merchant_used"]
	_map_message = state["message"]
	_equipment = equipment
	_bag = bag
	_uses = uses
	trinket_loadout = loadout
	_checkpoint_path = path
	return true


func _valid_checkpoint(state: Dictionary) -> bool:
	var stop: Variant = state.get("stop")
	var encounter: Variant = state.get("encounter")
	var pending: Variant = state.get("battle_pending")
	var health: Variant = state.get("health")
	var maximum: Variant = state.get("max_health")
	var gold: Variant = state.get("gold")
	var jokers: Variant = state.get("death_jokers", DEFAULT_DEATH_JOKERS)
	if not (stop is int and stop in RunMap.Stop.values() and encounter is String and pending is bool \
			and health is int and maximum is int and health >= 0 and health <= maximum \
			and jokers is int and jokers >= 0 \
			and gold is int and gold >= 0 and state.get("merchant_used") is bool and state.get("message") is String):
		return false
	if stop == RunMap.Stop.NONE:
		return not pending and maximum == 0 and encounter in [
			RunMap.encounter(RunMap.Stop.DUEL), RunMap.encounter(RunMap.Stop.ELITE), RunMap.encounter(RunMap.Stop.PATROL)]
	return encounter.is_empty() and maximum == HERO_DATA.max_health \
		and (not pending or (health > 0 and not RunMap.encounter(stop).is_empty()))


func _encode_layout(layout: EquipmentLayout) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in layout.items():
		result.append({"id": String(item.id), "cell": layout.placement(item).position,
			"turns": layout.rotation(item), "uses": uses_left(item)})
	return result


func _decode_layout(entries: Variant, layout: EquipmentLayout, catalog: Dictionary[StringName, CombatEquipment],
		uses: Dictionary[CombatEquipment, int]) -> bool:
	if not entries is Array or entries.size() > layout.dimensions.x * layout.dimensions.y:
		return false
	for entry: Variant in entries:
		if not entry is Dictionary:
			return false
		var id: Variant = entry.get("id")
		var cell: Variant = entry.get("cell")
		var turns: Variant = entry.get("turns")
		var remaining: Variant = entry.get("uses")
		if not (id is String and cell is Vector2i and layout.bounds().has_point(cell) \
				and turns is int and turns >= 0 and turns < 4 and remaining is int):
			return false
		var definition: CombatEquipment = catalog.get(StringName(id))
		if definition == null or remaining < 0 or remaining > definition.max_uses \
				or (definition.consumed_when_empty and remaining == 0):
			return false
		var item: CombatEquipment = definition.duplicate()
		if not layout.add(item, cell, turns):
			return false
		uses[item] = remaining
	return true
