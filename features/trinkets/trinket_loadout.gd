class_name TrinketLoadout
extends RefCounted

var _ranks: Dictionary[StringName, int] = {}
var _featured := PackedStringArray()
var _levels: Array[TrinketLevel] = []
var _material_bonuses: Dictionary[StringName, int] = {}


func recovery_amount(tags: Array[StringName], base: int) -> int:
	var percent: int = 0
	for level in _levels:
		if level.recovery_tag in tags:
			percent += level.recovery_percent
	return roundi(base * (1.0 + percent / 100.0))


func offer_chance(tags: Array[StringName], base: float) -> float:
	var percent: int = 0
	for level in _levels:
		if level.offer_tag in tags:
			percent += level.offer_chance_percent
	return minf(1.0, base * (1.0 + percent / 100.0))


func material_chance(id: StringName, base: float) -> float:
	return minf(1.0, base * (1.0 + _material_bonuses.get(id, 0) / 100.0))


func serialize() -> Dictionary:
	return {"ranks": _ranks.duplicate(), "featured": _featured.duplicate()}


func restore(state: Variant, collection: RewardProfile) -> bool:
	if not state is Dictionary:
		return false
	var saved_ranks: Variant = state.get("ranks")
	var saved_featured: Variant = state.get("featured")
	if not (saved_ranks is Dictionary and saved_ranks.size() <= RewardProfile.SLOT_COUNT \
			and saved_featured is PackedStringArray and saved_featured.size() <= 3):
		return false
	var ranks: Dictionary[StringName, int] = {}
	var levels: Array[TrinketLevel] = []
	var bonuses: Dictionary[StringName, int] = {}
	var featured := PackedStringArray()
	for id in saved_featured:
		var data: TrinketData = collection.definition(StringName(id))
		if data == null or data.featured_material == &"" or id in featured:
			return false
		featured.append(id)
	for id: Variant in saved_ranks:
		if not collection.valid_rank(id, saved_ranks[id]) or ranks.has(StringName(id)):
			return false
		var key := StringName(id)
		var data: TrinketData = collection.definition(key)
		var rank: int = saved_ranks[id]
		ranks[key] = rank
		levels.append(data.levels[rank - 1])
		if String(key) in featured:
			bonuses[data.featured_material] = bonuses.get(data.featured_material, 0) + data.material_chance_percent
	_ranks = ranks
	_featured = featured
	_levels = levels
	_material_bonuses = bonuses
	return true
