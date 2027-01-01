class_name EtdState
extends RefCounted

signal changed(progress: float, peak_progress: float, threshold_progress: float, damage_multiplier: float, staggered: bool)
signal threshold_reached

const MIN_DECAY_MULTIPLIER: float = 0.1

var gauge: float = 0.0
var peak: float = 0.0
var staggered: bool = false
var damage_multiplier: float:
	get:
		return _profile.reference_damage_multiplier + peak / _profile.threshold * _profile.buildup_bonus_at_threshold \
			+ (_profile.stagger_bonus if staggered else 0.0)

var _profile: EtdProfile
var _decay_delay_left: float = 0.0
var _decay_multiplier: float = 1.0


func _init(profile: EtdProfile) -> void:
	_profile = profile


func apply_hit(attack: AttackData, target_count: int) -> void:
	if not is_finite(attack.etd_gain) or attack.etd_gain < 0.0 \
			or not is_finite(attack.etd_decay_multiplier) or attack.etd_decay_multiplier <= 0.0:
		push_error("Invalid ETD parameters for %s." % attack.display_name)
		return
	var gain: float = AttackData.share_per_target(attack.etd_gain, target_count) * _profile.gain_multiplier
	if gain <= 0.0:
		if not staggered and gauge < peak:
			gauge = peak
			publish()
		return
	peak = minf(peak + gain, _profile.peak_limit())
	if not staggered:
		gauge = minf(peak, _profile.threshold)
		_decay_delay_left = _profile.decay_delay
	var previous_hit_was_pressure: bool = _decay_multiplier > 1.0
	_decay_multiplier = attack.etd_decay_multiplier
	if _decay_multiplier < 1.0:
		_decay_multiplier = maxf(MIN_DECAY_MULTIPLIER,
			lerpf(1.0, _decay_multiplier, _profile.stabilization_sensitivity))
	elif previous_hit_was_pressure and _decay_multiplier > 1.0:
		_decay_multiplier *= attack.etd_decay_multiplier
	if not staggered and gauge >= _profile.threshold:
		staggered = true
		threshold_reached.emit()
	publish()


func advance(elapsed: float) -> void:
	if gauge <= 0.0:
		return
	var decay_time: float = elapsed - _decay_delay_left
	_decay_delay_left = maxf(0.0, -decay_time)
	if decay_time <= 0.0:
		return
	gauge = maxf(0.0, gauge - decay_time * _profile.decay_per_second * _decay_multiplier)
	if is_zero_approx(gauge):
		clear()
	else:
		publish()


func clear() -> void:
	gauge = 0.0
	peak = 0.0
	staggered = false
	_decay_delay_left = 0.0
	_decay_multiplier = 1.0
	publish()


func publish() -> void:
	var limit: float = _profile.peak_limit()
	changed.emit(gauge / limit, peak / limit, _profile.threshold / limit, damage_multiplier, staggered)
