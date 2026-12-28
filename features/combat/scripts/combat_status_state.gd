class_name CombatStatusState
extends RefCounted

class ActiveStatus:
	var definition: CombatStatusData
	var stacks: int = 0
	var remaining: float = 0.0
	var tick_progress: float = 0.0

const TIME_EPSILON: float = 1.0e-9

var _active: Dictionary[StringName, ActiveStatus] = {}


func apply(definition: CombatStatusData) -> int:
	if definition == null or not definition.is_valid():
		push_error("Cannot apply an invalid combat status.")
		return 0
	var status: ActiveStatus = _active.get(definition.id)
	if status == null:
		status = ActiveStatus.new()
		status.definition = definition
		_active[definition.id] = status
	elif status.definition != definition:
		push_error("Conflicting combat status definitions for '%s'." % definition.id)
		return 0
	status.stacks = mini(status.stacks + 1, definition.max_stacks)
	status.remaining = definition.duration
	return status.stacks


func remove(id: StringName) -> bool:
	return _active.erase(id)


func clear() -> void:
	_active.clear()


func has_statuses() -> bool:
	return not _active.is_empty()


func active_statuses() -> Array[ActiveStatus]:
	return _active.values()


func accuracy_penalty() -> float:
	var points: int = 0
	for status in _active.values():
		if status.definition.effect == CombatStatusData.Effect.ACCURACY_PENALTY:
			points += status.definition.intensity * status.stacks
	return points / 100.0


func advance(elapsed: float) -> int:
	var damage: int = 0
	for id in _active.keys():
		var status: ActiveStatus = _active[id]
		var definition: CombatStatusData = status.definition
		if definition.effect == CombatStatusData.Effect.PERIODIC_DAMAGE:
			status.tick_progress += minf(elapsed, status.remaining)
			var ticks: int = floori((status.tick_progress + TIME_EPSILON) / definition.tick_interval)
			status.tick_progress = maxf(0.0, status.tick_progress - ticks * definition.tick_interval)
			damage += ticks * definition.intensity * status.stacks
		status.remaining -= elapsed
		if status.remaining <= TIME_EPSILON:
			_active.erase(id)
	return damage
