class_name Combatant
extends Node2D

signal health_changed(current_health: int, max_health: int)
signal stamina_changed(current_stamina: int, max_stamina: int)
signal died
signal target_requested
signal attack_resolved(target: Combatant, attack: AttackData, outcome: AttackData.Outcome)

const JUMP_HEIGHT: float = 70.0
const STRIKE_STOP_DISTANCE: float = 90.0
const AURA_POINTS: int = 24
const SPRITE_HEIGHT: float = 108.0
const BREATH_SCALE: float = 1.03
const BREATH_HALF_DURATION: float = 1.2
const GUARD_FRAME_DURATION: float = 0.03
const ATTACK_ANIMATION: StringName = &"attack"
const APPROACH_DURATION: float = 0.6
const RETURN_DURATION: float = 0.4

@export var data: CombatantData
@export var faces_left: bool = false

## Called as `(attack: AttackData) -> AttackData.Outcome` when this combatant is hit; lets a controller defend.
var hit_resolver: Callable = Callable()
var _aura_tween: Tween
var _breathing_tween: Tween
var _guard_tween: Tween
var _guarding: bool = false
var _active_visual_animations: int = 0

var current_health: int = 0
var current_stamina: int = 0
var etd: EtdState
var _statuses := CombatStatusState.new()
var energy_regen_per_second: float:
	set(value):
		if not is_finite(value) or value < 0.0:
			push_error("Energy regeneration must be finite and non-negative.")
			return
		energy_regen_per_second = value
var _energy_progress: float = 0.0

@onready var _visual: Node2D = %Visual
@onready var _placeholder: Node2D = %Placeholder
@onready var _sprite_visual: Node2D = %SpriteVisual
@onready var _sprite: Sprite2D = %Sprite
@onready var _body: Polygon2D = %Body
@onready var _weapon: Polygon2D = %Weapon
@onready var _aura: Polygon2D = %Aura
@onready var _shield: Polygon2D = %Shield
@onready var _feedback: CombatFeedback = %Feedback
@onready var _hud: CombatantHud = %Hud


func _ready() -> void:
	assert(data != null, "Combatant '%s' needs a CombatantData resource." % name)
	current_health = data.max_health
	current_stamina = data.max_stamina
	energy_regen_per_second = data.energy_regen_per_second
	_visual.scale.x = -1.0 if faces_left else 1.0
	_body.color = data.body_color
	_weapon.color = data.accent_color
	_setup_sprite()
	_hud.set_combatant_name(data.display_name)
	health_changed.connect(_hud.set_health)
	stamina_changed.connect(_hud.set_stamina)
	_hud.set_health(current_health, data.max_health)
	_hud.set_stamina(current_stamina, data.max_stamina)
	if data.etd_profile != null and data.etd_profile.is_valid():
		etd = EtdState.new(data.etd_profile)
		etd.changed.connect(_hud.set_etd)
		etd.threshold_reached.connect(func() -> void: show_popup("Étourdi !", Color("#ff97cf")))
		etd.publish()
	_hud.pressed.connect(func() -> void: target_requested.emit())
	_start_breathing()


func _setup_sprite() -> void:
	if data.texture == null:
		assert(data.guard_frames.is_empty(), "Combatant '%s' needs an idle texture for its guard." % name)
		assert(data.attack_frames == null, "Combatant '%s' needs an idle texture for its attack animation." % name)
		assert(data.approach_frames.is_empty(), "Combatant '%s' needs an idle texture for its approach animation." % name)
		return
	var bounds: Rect2i = data.texture.get_image().get_used_rect()
	assert(bounds.has_area(), "Combatant '%s' needs a non-empty texture." % name)
	_sprite.texture = data.texture
	var sprite_scale: float = SPRITE_HEIGHT / bounds.size.y
	_sprite.scale = Vector2.ONE * sprite_scale
	for frame in data.guard_frames:
		assert(frame != null and frame.get_size() == data.texture.get_size(),
			"Combatant '%s' needs guard frames matching the idle texture size." % name)
	if data.attack_frames != null:
		assert(data.attack_frames.has_animation(ATTACK_ANIMATION), "Combatant '%s' needs an attack animation." % name)
		var count: int = data.attack_frames.get_frame_count(ATTACK_ANIMATION)
		assert(count > 1 and data.attack_impact_frame > 0 and data.attack_impact_frame < count,
			"Combatant '%s' needs a valid attack impact frame." % name)
		assert(data.attack_frames.get_frame_texture(ATTACK_ANIMATION, 0) == data.texture,
			"Combatant '%s' must use the first attack frame as its idle texture." % name)
		assert(data.attack_frames.get_animation_speed(ATTACK_ANIMATION) > 0.0,
			"Combatant '%s' needs a positive attack animation speed." % name)
		_sprite.region_enabled = false
		_sprite.position = Vector2(-data.texture.get_width() * sprite_scale * 0.5, -bounds.end.y * sprite_scale)
	else:
		_sprite.region_rect = Rect2(bounds)
		_sprite.position = Vector2(-bounds.size.x * sprite_scale * 0.5, -SPRITE_HEIGHT)
	if not data.approach_frames.is_empty():
		assert(data.attack_frames != null, "Combatant '%s' needs an attack animation for its approach animation." % name)
		for frame in data.approach_frames:
			assert(frame != null and frame.get_image().get_used_rect().has_area(),
				"Combatant '%s' needs non-empty approach frames." % name)
	_placeholder.hide()
	_sprite_visual.show()


func _start_breathing() -> void:
	if data.texture == null or not is_alive() or _active_visual_animations > 0:
		return
	_breathing_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breathing_tween.tween_property(_sprite_visual, "scale:y", BREATH_SCALE, BREATH_HALF_DURATION)
	_breathing_tween.tween_property(_sprite_visual, "scale:y", 1.0, BREATH_HALF_DURATION)


func _stop_breathing() -> void:
	if _breathing_tween != null:
		_breathing_tween.kill()
		_breathing_tween = null
	_sprite_visual.scale.y = 1.0


func _begin_visual_animation() -> void:
	_active_visual_animations += 1
	_stop_breathing()


func _end_visual_animation() -> void:
	_active_visual_animations -= 1
	if _active_visual_animations == 0:
		_start_breathing()


func take_damage(amount: int) -> void:
	if amount <= 0 or current_health == 0:
		return
	current_health = maxi(current_health - amount, 0)
	health_changed.emit(current_health, data.max_health)
	if current_health == 0:
		_statuses.clear()
		_hud.set_statuses(_statuses.active_statuses())
		if etd != null:
			etd.clear()
		set_guarding(false)
		_stop_breathing()
		died.emit()


func can_spend_stamina(amount: int) -> bool:
	return amount >= 0 and amount <= current_stamina


func spend_stamina(amount: int) -> bool:
	if amount < 0:
		push_error("Energy costs cannot be negative: %d." % amount)
		return false
	if not can_spend_stamina(amount):
		return false
	if amount == 0:
		return true
	current_stamina -= amount
	print("[Combat] %s : -%d énergie (%d/%d)" % [
		data.display_name, amount, current_stamina, data.max_stamina])
	stamina_changed.emit(current_stamina, data.max_stamina)
	return true


func is_alive() -> bool:
	return current_health > 0


func heal(amount: int) -> void:
	if amount <= 0 or not is_alive():
		return
	current_health = mini(current_health + amount, data.max_health)
	health_changed.emit(current_health, data.max_health)


func revive(health: int, stamina: int) -> void:
	if is_alive():
		return
	current_health = clampi(health, 1, data.max_health)
	current_stamina = clampi(stamina, 0, data.max_stamina)
	if current_stamina == data.max_stamina:
		_energy_progress = 0.0
	health_changed.emit(current_health, data.max_health)
	stamina_changed.emit(current_stamina, data.max_stamina)
	_start_breathing()


func restore_stamina(amount: int) -> void:
	if amount <= 0:
		return
	var previous: int = current_stamina
	current_stamina = mini(current_stamina + amount, data.max_stamina)
	if current_stamina == data.max_stamina:
		_energy_progress = 0.0
	if current_stamina > previous:
		print("[Combat] %s : +%d énergie (%d/%d)" % [
			data.display_name, current_stamina - previous, current_stamina, data.max_stamina])
	stamina_changed.emit(current_stamina, data.max_stamina)


func advance_combat_time(elapsed: float) -> void:
	if not is_alive():
		return
	var had_statuses: bool = _statuses.has_statuses()
	var status_damage: int = _statuses.advance(elapsed)
	if status_damage > 0:
		show_popup("−%d PV · Statut" % status_damage, Color("#ff985e"))
		print("[Combat] %s : -%d PV (statut)" % [data.display_name, status_damage])
		take_damage(status_damage)
		if not is_alive():
			return
	if had_statuses:
		_hud.set_statuses(_statuses.active_statuses())
	if etd != null:
		etd.advance(elapsed)
	if current_stamina < data.max_stamina:
		_energy_progress += elapsed * energy_regen_per_second
		var whole_points: int = floori(_energy_progress + 1e-9)
		if whole_points > 0:
			_energy_progress = maxf(0.0, _energy_progress - whole_points)
			restore_stamina(whole_points)


func remove_status(id: StringName) -> bool:
	if not _statuses.remove(id):
		return false
	_hud.set_statuses(_statuses.active_statuses())
	return true


func get_attack_accuracy(attack: AttackData) -> float:
	return clampf(attack.accuracy - _statuses.accuracy_penalty(), 0.0, 1.0)


func describe_attack_accuracy(attack: AttackData) -> String:
	var effective: float = get_attack_accuracy(attack)
	var text: String = "%s %% de précision" % String.num(effective * 100.0, 2).trim_suffix(".0")
	if not is_equal_approx(effective, attack.accuracy):
		text += " (base : %s %%)" % String.num(attack.accuracy * 100.0, 2).trim_suffix(".0")
	return text


## Attacks the target using the configured animation or the default jump and lunge.
func strike(target: Combatant, attack: AttackData, bonus_damage: int = 0) -> AttackData.Outcome:
	return await strike_group([target], attack, bonus_damage)


## Resolves all targets at the same impact frame; the first guides the approach for melee attacks.
func strike_group(targets: Array[Combatant], attack: AttackData, bonus_damage: int = 0) -> AttackData.Outcome:
	if attack.stationary:
		await play_pulse(Color(0.35, 0.9, 0.9))
		return _resolve_impact(targets, attack, bonus_damage)
	var target: Combatant = targets[0]
	if data.attack_frames != null:
		return await _strike_animated(targets, attack, bonus_damage)
	_begin_visual_animation()
	var direction: float = signf(target.global_position.x - global_position.x)
	var reach: float = absf(target.global_position.x - global_position.x) - STRIKE_STOP_DISTANCE
	var start: Vector2 = _visual.position
	var apex: Vector2 = start + Vector2(direction * reach * 0.5, -JUMP_HEIGHT * attack.power)
	var impact: Vector2 = start + Vector2(direction * reach, 0.0)
	var facing: float = _facing()
	var grown: float = attack.telegraph_scale

	var windup := create_tween()
	windup.tween_property(_visual, "scale", Vector2(facing * grown, 0.8 * grown), 0.1)
	windup.tween_property(_visual, "scale", Vector2(facing * grown, grown), 0.08)
	await windup.finished
	_show_aura(attack.aura_color())
	if attack.telegraph > 0.0:
		await get_tree().create_timer(attack.telegraph).timeout

	var jump := create_tween().set_trans(Tween.TRANS_QUAD)
	jump.tween_property(_visual, "position", apex, 0.2 + 0.1 * attack.power).set_ease(Tween.EASE_OUT)
	jump.parallel().tween_property(_visual, "scale", Vector2(facing, 1.0), 0.2)
	jump.tween_property(_visual, "rotation", direction * 0.5, 0.05)
	jump.tween_property(_visual, "position", impact, 0.12).set_ease(Tween.EASE_IN)
	await jump.finished

	_hide_aura()
	var outcome: AttackData.Outcome = _resolve_impact(targets, attack, bonus_damage)
	await get_tree().create_timer(0.15).timeout

	var back := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	back.tween_property(_visual, "position", start, 0.25)
	back.parallel().tween_property(_visual, "rotation", 0.0, 0.25)
	await back.finished
	_end_visual_animation()
	return outcome


func _strike_animated(targets: Array[Combatant], attack: AttackData, bonus_damage: int) -> AttackData.Outcome:
	_begin_visual_animation()
	var target: Combatant = targets[0]
	var direction: float = signf(target.global_position.x - global_position.x)
	var reach: float = maxf(absf(target.global_position.x - global_position.x) - STRIKE_STOP_DISTANCE, 0.0)
	var start: Vector2 = _visual.position
	var sprite_position: Vector2 = _sprite.position
	var sprite_scale: Vector2 = _sprite.scale
	var approach := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	approach.tween_property(_visual, "position", start + Vector2(direction * reach, 0.0), APPROACH_DURATION)
	if reach > 0.0 and not data.approach_frames.is_empty():
		var first_frame: Texture2D = data.approach_frames[0]
		var bounds: Rect2i = first_frame.get_image().get_used_rect()
		var approach_scale: float = SPRITE_HEIGHT / bounds.size.y
		_sprite.scale = Vector2.ONE * approach_scale
		_sprite.position = Vector2(-first_frame.get_width() * approach_scale * 0.5, -bounds.end.y * approach_scale)
		_set_approach_frame(0.0)
		approach.parallel().tween_method(_set_approach_frame, 0.0, float(data.approach_frames.size()), APPROACH_DURATION).set_trans(Tween.TRANS_LINEAR)
	await approach.finished
	_sprite.texture = data.texture
	_sprite.position = sprite_position
	_sprite.scale = sprite_scale

	var frames: SpriteFrames = data.attack_frames
	var frame_duration: float = 1.0 / frames.get_animation_speed(ATTACK_ANIMATION)
	var outcome: AttackData.Outcome = AttackData.Outcome.HIT
	for hit in attack.combo_hits:
		if not target.is_alive():
			break
		for frame_index in range(1, frames.get_frame_count(ATTACK_ANIMATION)):
			_sprite.texture = frames.get_frame_texture(ATTACK_ANIMATION, frame_index)
			if frame_index == data.attack_impact_frame:
				outcome = _resolve_impact(targets, attack, bonus_damage)
			await get_tree().create_timer(frame_duration * frames.get_frame_duration(ATTACK_ANIMATION, frame_index)).timeout

	_sprite.texture = data.texture
	var back := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	back.tween_property(_visual, "position", start, RETURN_DURATION)
	await back.finished
	_end_visual_animation()
	return outcome


func _set_approach_frame(progress: float) -> void:
	var frame_index: int = mini(int(progress), data.approach_frames.size() - 1)
	_sprite.texture = data.approach_frames[frame_index]


func _resolve_impact(targets: Array[Combatant], attack: AttackData, bonus_damage: int) -> AttackData.Outcome:
	var primary_outcome: AttackData.Outcome = AttackData.Outcome.HIT
	for index in targets.size():
		var target: Combatant = targets[index]
		var direction: float = signf(target.global_position.x - global_position.x)
		var outcome: AttackData.Outcome = target.receive_attack(attack, direction, targets.size(), self, bonus_damage)
		if index == 0:
			primary_outcome = outcome
		if outcome == AttackData.Outcome.PARRIED or outcome == AttackData.Outcome.BLOCKED:
			_flash(Color(1.0, 0.9, 0.5))
		attack_resolved.emit(target, attack, outcome)
	return primary_outcome


## Defends first, then rolls accuracy only if no reaction succeeded.
func receive_attack(attack: AttackData, direction: float, target_count: int = 1,
		attacker: Combatant = null, bonus_damage: int = 0) -> AttackData.Outcome:
	var previous_health: int = current_health
	var dealt_damage: int = 0
	var outcome: AttackData.Outcome = AttackData.Outcome.HIT
	if hit_resolver.is_valid():
		outcome = hit_resolver.call(attack)
	if outcome == AttackData.Outcome.HIT:
		var accuracy: float = attack.accuracy if attacker == null else attacker.get_attack_accuracy(attack)
		if accuracy <= 0.0 or (accuracy < 1.0 and randf() >= accuracy):
			outcome = AttackData.Outcome.MISSED
	match outcome:
		AttackData.Outcome.HIT:
			var multiplier: float = 1.0
			if etd != null and is_alive():
				multiplier = etd.damage_multiplier
				etd.apply_hit(attack, target_count)
			var raw_damage: int = attack.damage_per_target(target_count, multiplier, bonus_damage)
			dealt_damage = mini(previous_health, maxi(raw_damage, 0))
			take_damage(raw_damage)
			play_hit(direction, attack.power)
			if is_alive():
				_apply_hit_statuses(attack)
		AttackData.Outcome.BLOCKED:
			if not data.guard_frames.is_empty():
				set_guarding(true)
				_guard_tween.kill()
				_sprite.texture = data.guard_frames.back()
			show_popup("Bloqué", Color(0.6, 0.8, 1.0))
			_recoil(direction, 0.5, Color(0.6, 0.8, 1.0))
		AttackData.Outcome.DODGED:
			show_popup("Esquive !", Color(0.5, 1.0, 0.6))
			_dodge(direction)
		AttackData.Outcome.PARRIED:
			show_popup("Parade !", Color(1.0, 0.9, 0.3))
			_flash(Color(1.0, 0.95, 0.6))
		AttackData.Outcome.MISSED:
			show_popup("Raté", Color(0.7, 0.7, 0.7))
	print("[Combat] %s : %s (%d dégâts, %d/%d PV)" % [
		data.display_name, AttackData.Outcome.keys()[outcome],
		dealt_damage, current_health, data.max_health])
	return outcome


func _apply_hit_statuses(attack: AttackData) -> void:
	var changed: bool = false
	for status in attack.on_hit_statuses:
		if status != null and data.status_immunities.has(status.id):
			show_popup("Immunisé", Color(0.7, 0.7, 0.7))
			continue
		var stacks: int = _statuses.apply(status)
		if stacks > 0:
			changed = true
			show_popup("%s ×%d" % [status.display_name, stacks], Color("#ff985e"))
			print("[Combat] %s : %s ×%d (%s)" % [data.display_name, status.display_name, stacks, attack.id])
	if changed:
		_hud.set_statuses(_statuses.active_statuses())


func set_guarding(guarding: bool) -> void:
	guarding = guarding and is_alive()
	if data.guard_frames.is_empty():
		_shield.visible = guarding
		return
	if not is_alive() and _guard_tween != null:
		_guard_tween.kill()
		_finish_guard()
		return
	if guarding == _guarding:
		return
	_guarding = guarding
	if _guard_tween != null:
		_guard_tween.kill()
	else:
		_begin_visual_animation()
	var current: int = data.guard_frames.find(_sprite.texture)
	if guarding and current == data.guard_frames.size() - 1:
		return
	_guard_tween = create_tween()
	var step: int = 1 if guarding else -1
	var stop: int = data.guard_frames.size() if guarding else -1
	for index in range(current + step, stop, step):
		var frame: Texture2D = data.guard_frames[index]
		_guard_tween.tween_callback(_sprite.set_texture.bind(frame)).set_delay(GUARD_FRAME_DURATION)
	if not guarding:
		_guard_tween.tween_callback(_finish_guard).set_delay(GUARD_FRAME_DURATION)


func _finish_guard() -> void:
	_guarding = false
	_guard_tween = null
	_sprite.texture = data.texture
	_end_visual_animation()


func show_popup(text: String, color: Color) -> void:
	_feedback.show_popup(text, color)


func show_counter_cue(duration: float) -> void:
	_feedback.show_counter_cue(duration)


func _facing() -> float:
	return -1.0 if faces_left else 1.0


func _show_aura(color: Color) -> void:
	if color.a == 0.0:
		return
	_aura.polygon = _ellipse_points(Vector2(0.0, -58.0), Vector2(50.0, 82.0))
	_aura.color = color
	_aura.modulate.a = 0.35
	_aura.show()
	_aura_tween = create_tween().set_loops()
	_aura_tween.tween_property(_aura, "modulate:a", 0.65, 0.2)
	_aura_tween.tween_property(_aura, "modulate:a", 0.35, 0.2)


func _hide_aura() -> void:
	if _aura_tween != null:
		_aura_tween.kill()
	_aura.hide()


func _ellipse_points(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in AURA_POINTS:
		var unit: Vector2 = Vector2.from_angle(TAU * i / AURA_POINTS)
		points.append(center + unit * radii)
	return points


func _flash(tint: Color) -> void:
	_begin_visual_animation()
	var tween := create_tween()
	tween.tween_property(_visual, "modulate", tint, 0.05)
	tween.tween_property(_visual, "modulate", Color.WHITE, 0.2)
	tween.finished.connect(_end_visual_animation)


func _recoil(direction: float, power: float, tint: Color) -> void:
	_begin_visual_animation()
	var origin: Vector2 = _visual.position
	var tween := create_tween()
	tween.tween_property(_visual, "modulate", tint, 0.05)
	tween.parallel().tween_property(_visual, "position", origin + Vector2(direction * 18.0 * power, 0.0), 0.05)
	tween.tween_property(_visual, "modulate", Color.WHITE, 0.2)
	tween.parallel().tween_property(_visual, "position", origin, 0.2)
	tween.finished.connect(_end_visual_animation)


func _dodge(direction: float) -> void:
	_begin_visual_animation()
	var origin: Vector2 = _visual.position
	var tween := create_tween().set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_visual, "position", origin + Vector2(direction * 55.0, -25.0), 0.12)
	tween.parallel().tween_property(_visual, "modulate:a", 0.4, 0.12)
	tween.tween_property(_visual, "position", origin, 0.25)
	tween.parallel().tween_property(_visual, "modulate:a", 1.0, 0.25)
	tween.finished.connect(_end_visual_animation)


func play_hit(direction: float, power: float = 1.0) -> void:
	_begin_visual_animation()
	var origin: Vector2 = _visual.position
	var tween := create_tween()
	tween.tween_property(_visual, "modulate", Color(1.0, 0.3, 0.3), 0.05)
	tween.parallel().tween_property(_visual, "position", origin + Vector2(direction * 18.0 * power, 0.0), 0.05)
	tween.tween_property(_visual, "modulate", Color.WHITE, 0.2)
	tween.parallel().tween_property(_visual, "position", origin, 0.2)
	if not is_alive():
		tween.tween_property(_visual, "modulate:a", 0.25, 0.3)
	tween.finished.connect(_end_visual_animation)


## Short feedback animation (small hop and tint) for non-attack actions.
func play_pulse(tint: Color) -> void:
	_begin_visual_animation()
	var origin: Vector2 = _visual.position
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(_visual, "modulate", tint, 0.15)
	tween.parallel().tween_property(_visual, "position:y", origin.y - 14.0, 0.15)
	tween.tween_property(_visual, "modulate", Color.WHITE, 0.25)
	tween.parallel().tween_property(_visual, "position:y", origin.y, 0.25)
	await tween.finished
	_end_visual_animation()


func set_atb_progress(progress: float) -> void:
	_hud.set_atb(progress)


func set_targetable(enabled: bool) -> void:
	_hud.set_targetable(enabled)


func set_selected_target(selected: bool) -> void:
	_hud.set_selected_target(selected)
