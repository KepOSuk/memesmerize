class_name EquipmentMasteryTracker
extends Node

const PROFILE_PATH := "user://profile.cfg"

var _uses_by_id: Dictionary[StringName, int] = {}
var _unlocked_by_id: Dictionary[StringName, PackedStringArray] = {}
var _save_path: String


func _ready() -> void:
	if get_tree().get_script() == null:
		load_profile(PROFILE_PATH)


func record_use(item: CombatEquipment) -> void:
	var count: int = get_use_count(item.id) + 1
	_uses_by_id[item.id] = count
	var unlocked: PackedStringArray = _unlocked_by_id.get(item.id, PackedStringArray())
	for attack in item.alternative_attacks:
		if attack.mastery_uses > 0 and count >= attack.mastery_uses and String(attack.id) not in unlocked:
			unlocked.append(String(attack.id))
	if not unlocked.is_empty():
		_unlocked_by_id[item.id] = unlocked
	if not _save_path.is_empty():
		var config := ConfigFile.new()
		config.set_value("profile", "uses", _uses_by_id)
		config.set_value("profile", "unlocked", _unlocked_by_id)
		SaveFile.write(config, _save_path)


func get_use_count(equipment_id: StringName) -> int:
	return _uses_by_id.get(equipment_id, 0)


func is_attack_unlocked(item: CombatEquipment, attack: AttackData) -> bool:
	var unlocked: PackedStringArray = _unlocked_by_id.get(item.id, PackedStringArray())
	return attack == item.attack or String(attack.id) in unlocked \
		or get_use_count(item.id) >= attack.mastery_uses


func load_profile(path: String) -> bool:
	var config := ConfigFile.new()
	var error: Error = SaveFile.read(config, path)
	if error == ERR_FILE_NOT_FOUND:
		_uses_by_id.clear()
		_unlocked_by_id.clear()
		_save_path = path
		return true
	if error != OK:
		return false
	var section: String = "mastery" if config.get_value("save", "version", 0) == 0 else "profile"
	var uses: Variant = config.get_value(section, "uses", false)
	var unlocked: Variant = config.get_value(section, "unlocked", {})
	if not (uses is Dictionary and unlocked is Dictionary):
		push_error("Profil de maîtrise invalide : %s." % path)
		return false
	var counts: Dictionary[StringName, int] = {}
	var unlocks: Dictionary[StringName, PackedStringArray] = {}
	for id: Variant in uses:
		var count: Variant = uses[id]
		if not _valid_id(id) or not (count is int and count >= 0):
			push_error("Compteur de maîtrise invalide : %s." % path)
			return false
		counts[StringName(id)] = count
	for id: Variant in unlocked:
		var attacks: Variant = unlocked[id]
		if not _valid_id(id) or not attacks is PackedStringArray:
			push_error("Déblocages de maîtrise invalides : %s." % path)
			return false
		unlocks[StringName(id)] = attacks
	_uses_by_id = counts
	_unlocked_by_id = unlocks
	_save_path = path
	return true


func _valid_id(id: Variant) -> bool:
	return (id is String or id is StringName) and not String(id).is_empty()
