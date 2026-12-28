class_name EtdProfile
extends Resource

@export_range(0.01, 1000.0) var threshold: float = 32.0
@export_range(0.0, 10.0) var gain_multiplier: float = 1.0
@export_range(0.0, 10.0) var stabilization_sensitivity: float = 1.0
@export_range(0.0, 10.0) var decay_delay: float = 0.65
@export_range(0.01, 1000.0) var decay_per_second: float = 16.0
@export_range(0.0, 10.0) var reference_damage_multiplier: float = 1.0
@export_range(0.0, 10.0) var initial_bonus: float = 0.5
@export_range(0.0, 10.0) var bonus_per_hit: float = 0.1
@export_range(0.0, 10.0) var maximum_bonus: float = 1.0


func is_valid() -> bool:
	for value: float in [threshold, gain_multiplier, stabilization_sensitivity, decay_delay,
			decay_per_second, reference_damage_multiplier, initial_bonus, bonus_per_hit, maximum_bonus]:
		if not is_finite(value) or value < 0.0:
			return false
	return threshold > 0.0 and decay_per_second > 0.0 and maximum_bonus >= initial_bonus
