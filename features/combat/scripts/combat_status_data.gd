class_name CombatStatusData
extends Resource

enum Effect { PERIODIC_DAMAGE, ACCURACY_PENALTY }

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
@export var effect: Effect = Effect.PERIODIC_DAMAGE
## Per stack: integer PV per tick, or percentage points of accuracy lost.
@export_range(1, 999) var intensity: int = 1
@export_range(0.01, 60.0) var duration: float = 3.0
@export_range(1, 99) var max_stacks: int = 1
@export_range(0.01, 60.0) var tick_interval: float = 1.0


func describe(stacks: int) -> String:
	var total: int = intensity * stacks
	match effect:
		Effect.PERIODIC_DAMAGE:
			return "%d PV perdus toutes les %s s" % [total, str(tick_interval)]
		Effect.ACCURACY_PENALTY:
			return "−%d points de précision" % total
	return ""


func is_valid() -> bool:
	if id == &"" or display_name.is_empty() or intensity <= 0 or max_stacks <= 0 \
			or not is_finite(duration) or duration < 0.01:
		return false
	match effect:
		Effect.PERIODIC_DAMAGE:
			return is_finite(tick_interval) and tick_interval >= 0.01 and tick_interval <= duration
		Effect.ACCURACY_PENALTY:
			return true
	return false
