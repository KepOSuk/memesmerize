class_name EtdProfile
extends Resource

@export_range(0.01, 1000.0) var threshold: float = 32.0
@export_range(0.0, 10.0) var gain_multiplier: float = 1.0
@export_range(0.0, 10.0) var stabilization_sensitivity: float = 1.0
@export_range(0.0, 10.0) var decay_delay: float = 0.65
@export_range(0.01, 1000.0) var decay_per_second: float = 16.0
@export_range(0.0, 10.0) var reference_damage_multiplier: float = 1.0
@export_range(0.01, 10.0) var buildup_bonus_at_threshold: float = 0.5
@export_range(0.0, 10.0) var stagger_bonus: float = 1.0
@export_range(0.01, 10.0) var maximum_buildup_bonus: float = 1.0


func peak_limit() -> float:
	return threshold * maximum_buildup_bonus / buildup_bonus_at_threshold


func is_valid() -> bool:
	for value: float in [threshold, gain_multiplier, stabilization_sensitivity, decay_delay,
			decay_per_second, reference_damage_multiplier, buildup_bonus_at_threshold, stagger_bonus,
			maximum_buildup_bonus]:
		if not is_finite(value) or value < 0.0:
			return false
	return threshold > 0.0 and decay_per_second > 0.0 and buildup_bonus_at_threshold > 0.0 \
		and maximum_buildup_bonus >= buildup_bonus_at_threshold and is_finite(peak_limit())
