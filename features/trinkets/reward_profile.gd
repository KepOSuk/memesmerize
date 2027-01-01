class_name RewardProfile
extends RefCounted

const PROFILE_PATH := "user://rewards.cfg"
const SLOT_COUNT := 2
const CATALOG: Array[TrinketData] = []

var _catalog: Dictionary[StringName, TrinketData] = {}
var _ranks: Dictionary[StringName, int] = {}
var _materials: Dictionary[StringName, int] = {}
var _selected := PackedStringArray()
var _featured := PackedStringArray()
var _rng := RandomNumberGenerator.new()
var _save_path: String
var _profile_available: bool = true


func _init(definitions: Array[TrinketData] = CATALOG) -> void:
	for definition in definitions:
		if definition == null or not definition.is_valid() or _catalog.has(definition.id):
			push_error("Définition de babiole manquante, invalide ou dupliquée.")
			continue
		_catalog[definition.id] = definition


func definition(id: StringName) -> TrinketData:
	return _catalog.get(id)


func owned() -> Array[StringName]:
	return _ranks.keys()


func rank(id: StringName) -> int:
	return _ranks.get(id, 0)


func material_count(id: StringName) -> int:
	return _materials.get(id, 0)


func claim(ids: Array[StringName], drops: Array[MaterialDrop]) -> bool:
	var next := _ranks.duplicate()
	for id in ids:
		if not _catalog.has(id):
			push_error("Babiole inconnue en récompense : %s." % id)
			return false
		if not next.has(id):
			next[id] = 1
	if next == _ranks and drops.is_empty():
		return true
	var materials := _materials.duplicate()
	for drop in drops:
		materials[drop.id] = materials.get(drop.id, 0) + drop.amount
	var changed_collection: bool = next != _ranks
	if not _commit(next, materials):
		return false
	if changed_collection:
		_featured.clear()
	return true


func upgrade(id: StringName) -> bool:
	var current: int = rank(id)
	if current == 0 or current >= definition(id).levels.size():
		push_warning("La babiole %s ne peut pas être améliorée." % id)
		return false
	var next := _ranks.duplicate()
	next[id] = current + 1
	return _commit(next, _materials)


func set_selected(ids: PackedStringArray) -> bool:
	if ids.size() > SLOT_COUNT:
		push_warning("Deux babioles au maximum peuvent être équipées.")
		return false
	var seen := PackedStringArray()
	for id in ids:
		if rank(StringName(id)) == 0 or id in seen:
			push_warning("Babiole non possédée ou sélectionnée deux fois : %s." % id)
			return false
		seen.append(id)
	_selected = seen
	return true


func selected() -> PackedStringArray:
	return _selected.duplicate()


func featured() -> PackedStringArray:
	if _featured.is_empty():
		var eligible: Array[StringName] = []
		for id in owned():
			if definition(id).featured_material != &"":
				eligible.append(id)
		var count: int = mini(eligible.size(), _rng.randi_range(2, 3)) if eligible.size() > 2 else eligible.size()
		for index in count:
			var picked: int = _rng.randi_range(index, eligible.size() - 1)
			var id: StringName = eligible[picked]
			eligible[picked] = eligible[index]
			_featured.append(String(id))
	return _featured.duplicate()


func start_loadout() -> TrinketLoadout:
	var ranks: Dictionary[StringName, int] = {}
	for id in _selected:
		ranks[StringName(id)] = rank(StringName(id))
	var loadout := TrinketLoadout.new()
	if not loadout.restore({"ranks": ranks, "featured": featured()}, self):
		push_error("La préparation des babioles de la run est invalide.")
	_featured.clear()
	return loadout


func load_profile(path: String) -> bool:
	_profile_available = false
	var config := ConfigFile.new()
	var error: Error = SaveFile.read(config, path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		return false
	var saved: Variant = config.get_value("trinkets", "ranks", {}) if error == OK else {}
	var saved_materials: Variant = config.get_value("materials", "stock", {}) if error == OK else {}
	var ranks: Dictionary[StringName, int] = {}
	var materials: Dictionary[StringName, int] = {}
	if not saved is Dictionary:
		push_error("Collection de babioles invalide : %s." % path)
		return false
	for id: Variant in saved:
		if not valid_rank(id, saved[id]) or ranks.has(StringName(id)):
			push_error("Niveau de babiole invalide dans %s : %s." % [path, id])
			return false
		ranks[StringName(id)] = saved[id]
	if not saved_materials is Dictionary:
		push_error("Stock de matières premières invalide : %s." % path)
		return false
	for id: Variant in saved_materials:
		var count: Variant = saved_materials[id]
		if not ((id is String or id is StringName) and not String(id).is_empty() \
				and count is int and count > 0) or materials.has(StringName(id)):
			push_error("Matière première invalide dans %s : %s." % [path, id])
			return false
		materials[StringName(id)] = count
	_ranks = ranks
	_materials = materials
	_selected.clear()
	_featured.clear()
	_save_path = path
	_profile_available = true
	return true


func valid_rank(id: Variant, value: Variant) -> bool:
	if not (id is String or id is StringName) or not value is int:
		return false
	var data: TrinketData = definition(StringName(id))
	return data != null and value >= 1 and value <= data.levels.size()


func _commit(ranks: Dictionary[StringName, int], materials: Dictionary[StringName, int]) -> bool:
	if not _profile_available:
		push_error("Profil de récompenses indisponible : la sauvegarde n'a pas été chargée.")
		return false
	if not _save_path.is_empty():
		var config := ConfigFile.new()
		config.set_value("trinkets", "ranks", ranks)
		config.set_value("materials", "stock", materials)
		if not SaveFile.write(config, _save_path):
			return false
	_ranks = ranks
	_materials = materials
	return true
