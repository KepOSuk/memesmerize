class_name EquipmentLayout
extends RefCounted

const DIMENSIONS := Vector2i(8, 7)
const MIN_INTERVAL: float = 1.0
const TIME_EPSILON: float = 1.0e-9

var dimensions: Vector2i
var _auras_enabled: bool
var _placements: Dictionary[CombatEquipment, Rect2i] = {}
var _rotations: Dictionary[CombatEquipment, int] = {}
var _occupants: Dictionary[Vector2i, CombatEquipment] = {}
var _damage: Dictionary[CombatEquipment, int] = {}
var _haste: Dictionary[CombatEquipment, int] = {}
var _activation_energy: Dictionary[CombatEquipment, int] = {}
var _progress: Dictionary[CombatEquipment, float] = {}
var _summaries: Dictionary[CombatEquipment, String] = {}


func _init(size: Vector2i = DIMENSIONS, auras_enabled: bool = true) -> void:
	dimensions = size
	_auras_enabled = auras_enabled


func setup(items: Array[CombatEquipment]) -> bool:
	for item in items:
		if item == null or not add(item, item.footprint.position):
			push_error("Equipment needs an icon and a free footprint inside the grid.")
			return false
	return true


func add(item: CombatEquipment, origin: Vector2i, turns: int = 0) -> bool:
	var rect := Rect2i(origin, rotated_size(item, turns))
	if has_item(item) or item.icon == null or not _fits(item, rect):
		return false
	if item.action == CombatEquipment.Action.TIMED_RECOVER:
		if not is_finite(item.activation_interval) or item.activation_interval < MIN_INTERVAL \
				or item.energy_gain <= 0 or item.energy_cost != 0 or item.max_uses != 0:
			push_error("Invalid timed equipment: %s." % item.display_name)
			return false
	for aura in item.auras:
		if aura == null or not aura.is_valid() \
				or (aura.effect == EquipmentAura.Effect.SOURCE_DAMAGE and item.action != CombatEquipment.Action.ATTACK) \
				or (aura.effect == EquipmentAura.Effect.SOURCE_HASTE and item.action != CombatEquipment.Action.TIMED_RECOVER):
			push_error("Invalid aura on equipment: %s." % item.display_name)
			return false
	if _auras_enabled and item.action == CombatEquipment.Action.TIMED_RECOVER:
		_progress[item] = 0.0
	_placements[item] = rect
	_rotations[item] = posmod(turns, 4)
	_mark_cells(item, rect)
	_recalculate_auras()
	return true


func items() -> Array[CombatEquipment]:
	return _placements.keys()


func copy() -> EquipmentLayout:
	var result := EquipmentLayout.new(dimensions, _auras_enabled)
	for item in _placements:
		if not result.add(item, placement(item).position, rotation(item)):
			push_error("Impossible de copier les emplacements de la grille.")
			return null
	return result


func apply_arrangement(draft: EquipmentLayout) -> void:
	_placements.assign(draft._placements)
	_rotations.assign(draft._rotations)
	_occupants.assign(draft._occupants)
	for item in _progress.keys():
		if not has_item(item):
			_progress.erase(item)
	for item in draft._progress:
		if not _progress.has(item):
			_progress[item] = draft._progress[item]
	_recalculate_auras()


func bounds() -> Rect2i:
	return Rect2i(Vector2i.ZERO, dimensions)


func overlapping_items(rect: Rect2i, moving: CombatEquipment) -> Array[CombatEquipment]:
	var result: Array[CombatEquipment] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var occupant: CombatEquipment = _occupants.get(Vector2i(x, y))
			if occupant != null and occupant != moving and not result.has(occupant):
				result.append(occupant)
	return result


static func rotated_size(item: CombatEquipment, turns: int) -> Vector2i:
	var size: Vector2i = item.footprint.size
	return size if turns % 2 == 0 else Vector2i(size.y, size.x)


func rotation(item: CombatEquipment) -> int:
	return _rotations[item]


func reset_timers() -> void:
	for item in _progress:
		_progress[item] = 0.0


func placement(item: CombatEquipment) -> Rect2i:
	return _placements[item]


func has_item(item: CombatEquipment) -> bool:
	return _placements.has(item)


func move(item: CombatEquipment, origin: Vector2i, turns: int = -1) -> bool:
	if not has_item(item):
		return false
	var next_turns: int = rotation(item) if turns == -1 else posmod(turns, 4)
	var footprint := Rect2i(origin, rotated_size(item, next_turns))
	if not _fits(item, footprint):
		return false
	_unmark_cells(_placements[item])
	_placements[item] = footprint
	_rotations[item] = next_turns
	_mark_cells(item, footprint)
	_recalculate_auras()
	return true


func transfer(item: CombatEquipment, destination: EquipmentLayout, origin: Vector2i, turns: int = -1) -> bool:
	if not has_item(item):
		return false
	if destination == self:
		return move(item, origin, turns)
	if not destination.add(item, origin, rotation(item) if turns == -1 else turns):
		return false
	remove(item)
	return true


func remove(item: CombatEquipment) -> void:
	_unmark_cells(_placements[item])
	_placements.erase(item)
	_rotations.erase(item)
	_progress.erase(item)
	_recalculate_auras()


func pattern_cells(item: CombatEquipment) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not _auras_enabled:
		return result
	for aura in item.auras:
		for cell in _cells_for(item, aura):
			if not result.has(cell):
				result.append(cell)
	return result


func damage_bonus(item: CombatEquipment) -> int:
	return _damage.get(item, 0)


func activation_energy(item: CombatEquipment) -> int:
	return _activation_energy.get(item, 0)


func interval(item: CombatEquipment) -> float:
	var reduction: int = _haste.get(item, 0)
	return maxf(MIN_INTERVAL, item.activation_interval * (1.0 - reduction / 100.0))


func advance(elapsed: float) -> Array[CombatEquipment]:
	var activations: Array[CombatEquipment] = []
	for item in _progress:
		var progress: float = _progress[item] + elapsed / interval(item)
		var cycles: int = floori(progress + TIME_EPSILON)
		_progress[item] = maxf(0.0, progress - cycles)
		for cycle in cycles:
			activations.append(item)
	return activations


func summary(item: CombatEquipment) -> String:
	var text: String = _summaries.get(item, "")
	if damage_bonus(item) > 0:
		text += "\nBonus actuel : +%d dégâts" % damage_bonus(item)
	if activation_energy(item) > 0:
		text += "\nSynergie reçue : +%d énergie à l’activation" % activation_energy(item)
	if _progress.has(item):
		text += "\nRecharge automatique : %.2f s (horloge de combat)" % interval(item)
	return text


func _fits(item: CombatEquipment, rect: Rect2i) -> bool:
	return rect.has_area() and bounds().encloses(rect) and overlapping_items(rect, item).is_empty()


func _mark_cells(item: CombatEquipment, rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_occupants[Vector2i(x, y)] = item


func _unmark_cells(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			_occupants.erase(Vector2i(x, y))


func _cells_for(source: CombatEquipment, aura: EquipmentAura) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for offset in aura.offsets:
		var rotated: Vector2i = offset
		var size: Vector2i = source.footprint.size
		for turn in rotation(source):
			rotated = Vector2i(size.y - 1 - rotated.y, rotated.x)
			size = Vector2i(size.y, size.x)
		var cell: Vector2i = _placements[source].position + rotated
		if Rect2i(Vector2i.ZERO, dimensions).has_point(cell):
			result.append(cell)
	return result


func _covered(source: CombatEquipment, aura: EquipmentAura) -> Array[CombatEquipment]:
	var covered: Array[CombatEquipment] = []
	for cell in _cells_for(source, aura):
		var item: CombatEquipment = _occupants.get(cell)
		if item == null or item == source or covered.has(item):
			continue
		if aura.required_tag != &"" and not item.tags.has(aura.required_tag):
			continue
		if aura.effect == EquipmentAura.Effect.COVERED_ACTIVATION_ENERGY and item.action == CombatEquipment.Action.GUARD:
			continue
		covered.append(item)
		if covered.size() == aura.max_stacks:
			break
	return covered


func _recalculate_auras() -> void:
	if not _auras_enabled:
		return
	_damage.clear()
	_haste.clear()
	_activation_energy.clear()
	_summaries.clear()
	for source in _placements:
		for aura in source.auras:
			var covered: Array[CombatEquipment] = _covered(source, aura)
			_summaries[source] = str(_summaries.get(source, "")) + "\n" + aura.describe(covered.size())
			var total: int = covered.size() * aura.amount
			match aura.effect:
				EquipmentAura.Effect.SOURCE_DAMAGE:
					_damage[source] = damage_bonus(source) + total
				EquipmentAura.Effect.SOURCE_HASTE:
					_haste[source] = int(_haste.get(source, 0)) + total
				EquipmentAura.Effect.COVERED_ACTIVATION_ENERGY:
					for item in covered:
						_activation_energy[item] = activation_energy(item) + aura.amount
