extends SceneTree

var _failures: Array[String] = []
var _sampling: bool = false
var _observed_frames: Array[int] = []
var _observed_approach_frames: Array[int] = []
var _observed_vertical_motion: bool = false
var _unexpected_horizontal_motion: bool = false
var _animation_started_before_arrival: bool = false
var _approach_started_after_attack: bool = false
var _approach_scale_valid: bool = true
var _impact_frame: int = -1
var _impact_count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle: Node = load("res://features/combat/scenes/battle.tscn").instantiate()
	root.add_child(battle)
	battle.set_process(false)
	await process_frame

	var hero: Combatant = battle.get_node("Hero")
	var enemy: Combatant = battle.get_node("Enemy")
	_check(hero.data.attack_frames.get_frame_count(&"attack") == 15, "The attack needs all 15 poses.")
	_check(hero.data.approach_frames.size() == 12, "The approach needs all 12 poses.")
	var attack: AttackData = load("res://features/combat/resources/hero_attack.tres")
	var counter: AttackData = load("res://features/combat/resources/hero_counter.tres")
	await _check_strike(hero, enemy, attack, true)
	await _check_strike(hero, enemy, counter, true)
	var enemy_position: Vector2 = enemy.position
	enemy.position.x = hero.position.x + 70.0
	await _check_strike(hero, enemy, attack, false)
	enemy.position = enemy_position
	enemy.heal(enemy.data.max_health)
	var approach_frames: Array[Texture2D] = hero.data.approach_frames
	hero.data.approach_frames = []
	await _check_strike(hero, enemy, attack, false)
	hero.data.approach_frames = approach_frames
	await _check_guard(battle)
	await _check_enemy_strike(hero, enemy)

	battle.queue_free()
	await process_frame
	if _failures.is_empty():
		print("Hero attack tests passed.")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _check_strike(hero: Combatant, enemy: Combatant, attack: AttackData, expect_approach: bool) -> void:
	enemy.etd.clear()
	var visual: Node2D = hero.get_node("Visual")
	var sprite: Sprite2D = hero.get_node("Visual/SpriteVisual/Sprite")
	var starting_health: int = enemy.current_health
	var starting_position: Vector2 = visual.position
	var starting_sprite_position: Vector2 = sprite.position
	var starting_sprite_scale: Vector2 = sprite.scale
	var expected_reach: float = maxf(absf(enemy.global_position.x - hero.global_position.x) - 90.0, 0.0)
	_observed_frames.clear()
	_observed_approach_frames.clear()
	_observed_vertical_motion = false
	_unexpected_horizontal_motion = false
	_animation_started_before_arrival = false
	_approach_started_after_attack = false
	_approach_scale_valid = true
	_impact_frame = -1
	_impact_count = 0
	var on_health_changed := func(_current: int, _maximum: int) -> void:
		_impact_count += 1
		_impact_frame = _frame_index(hero, sprite.texture)
	enemy.health_changed.connect(on_health_changed)

	_sampling = true
	_sample(hero, sprite, visual, starting_position, expected_reach)
	var outcome: AttackData.Outcome = await hero.strike(enemy, attack)
	_sampling = false
	await process_frame
	enemy.health_changed.disconnect(on_health_changed)

	_check(outcome == AttackData.Outcome.HIT, "The attack should hit.")
	_check(enemy.current_health == starting_health - attack.damage, "Damage should be applied exactly once.")
	_check(_impact_count == 1 and _impact_frame == hero.data.attack_impact_frame,
		"Damage should occur at the configured impact frame.")
	_check(not _observed_vertical_motion, "The hero must not jump while attacking.")
	_check(not _unexpected_horizontal_motion, "The hero must not move away from or through the target.")
	_check(not _animation_started_before_arrival, "The attack animation must start after the approach.")
	_check(visual.position.is_equal_approx(starting_position), "The hero must return to the starting position.")
	_check(sprite.texture == hero.data.texture, "The hero must return to the idle pose.")
	_check(sprite.position.is_equal_approx(starting_sprite_position) and sprite.scale.is_equal_approx(starting_sprite_scale),
		"The sprite's original position and scale must be restored.")
	var expected_approach_frames: Array[int] = []
	if expect_approach:
		for index in hero.data.approach_frames.size():
			expected_approach_frames.append(index)
	_check(_observed_approach_frames == expected_approach_frames,
		"The approach must play the expected frames in order: %s" % [_observed_approach_frames])
	_check(not _approach_started_after_attack, "Approach frames must play before the attack.")
	_check(_approach_scale_valid, "The approach must match the idle height and ground anchor.")
	var expected_frames: Array[int] = []
	for index in hero.data.attack_frames.get_frame_count(&"attack"):
		expected_frames.append(index)
	expected_frames.append(0)
	_check(_observed_frames == expected_frames, "The attack must play all frames in order: %s" % [_observed_frames])


func _check_guard(battle: Battle) -> void:
	var hero: Combatant = battle.hero
	var heavy: AttackData = preload("res://features/combat/resources/goblin_heavy.tres").duplicate()
	heavy.accuracy = 1.0
	var combo_first: AttackData = preload("res://features/combat/resources/goblin_double_first.tres")
	var combo_second: AttackData = preload("res://features/combat/resources/goblin_double_second.tres")
	var sprite: Sprite2D = hero.get_node("Visual/SpriteVisual/Sprite")
	var shield: Polygon2D = hero.get_node("Visual/Shield")
	var observed: Array[int] = []
	battle.defense.set_active(true)
	Input.action_press(DefenseController.ACTION_GUARD)
	for i in 13:
		await process_frame
		var index: int = hero.data.guard_frames.find(sprite.texture)
		if index >= 0 and (observed.is_empty() or observed.back() != index):
			observed.append(index)
	_check(observed == [0, 1, 2, 3, 4], "Guard should draw the lid once in order.")
	_check(not shield.visible and sprite.texture == hero.data.guard_frames.back(),
		"Holding guard should keep the lid raised instead of the polygon.")
	Input.action_release(DefenseController.ACTION_GUARD)
	observed.clear()
	for i in 13:
		await process_frame
		var index: int = hero.data.guard_frames.find(sprite.texture)
		if observed.is_empty() or observed.back() != index:
			observed.append(index)
	_check(observed == [4, 3, 2, 1, 0, -1], "Release should reverse all guard poses: %s" % [observed])
	_check(sprite.texture == hero.data.texture, "Releasing guard should restore idle.")
	Input.action_press(DefenseController.ACTION_GUARD)
	for i in 6:
		await process_frame
	var partial: int = hero.data.guard_frames.find(sprite.texture)
	_check(partial > 0 and partial < 4, "Guard should be partially raised.")
	Input.action_release(DefenseController.ACTION_GUARD)
	for i in 3:
		await process_frame
	_check(hero.data.guard_frames.find(sprite.texture) == partial - 1,
		"Early release should reverse from the current pose.")
	Input.action_press(DefenseController.ACTION_GUARD)
	var outcome: AttackData.Outcome = hero.receive_attack(heavy, -1.0)
	_check(outcome == AttackData.Outcome.BLOCKED and sprite.texture == hero.data.guard_frames.back(),
		"A last-moment block should raise the lid immediately.")
	_check(hero.current_stamina == 30, "Blocking red must spend exactly 30 energy.")
	_check(battle.defense.evaluate(combo_first) == AttackData.Outcome.HIT
		and hero.current_stamina == 30, "Yellow cannot be blocked and must not charge for guard.")
	_check(battle.defense.evaluate(combo_second) == AttackData.Outcome.BLOCKED
		and hero.current_stamina == 20, "Blocking blue must spend exactly 10 energy.")
	var health: int = hero.current_health
	outcome = hero.receive_attack(heavy, -1.0)
	_check(outcome == AttackData.Outcome.HIT and hero.current_stamina == 0
		and hero.current_health == health - heavy.damage,
		"A broken guard must spend only the remaining energy and let the full hit through.")
	battle.defense.set_active(false)
	Input.action_release(DefenseController.ACTION_GUARD)
	await create_timer(0.4).timeout
	_check(sprite.texture == hero.data.texture, "Guard frames must not resume after defense ends.")


func _check_enemy_strike(hero: Combatant, enemy: Combatant) -> void:
	var attack: AttackData = preload("res://features/combat/resources/goblin_heavy.tres").duplicate()
	attack.accuracy = 1.0
	var visual: Node2D = enemy.get_node("Visual")
	var starting_health: int = hero.current_health
	hero.hit_resolver = Callable()
	_observed_vertical_motion = false
	_sampling = true
	_sample_enemy(visual)
	var outcome: AttackData.Outcome = await enemy.strike(hero, attack)
	_sampling = false
	await process_frame
	_check(outcome == AttackData.Outcome.HIT and hero.current_health == starting_health - attack.damage,
		"The enemy attack should still apply damage.")
	_check(_observed_vertical_motion, "The enemy's existing jumping attack should be preserved.")


func _sample_enemy(visual: Node2D) -> void:
	var starting_y: float = visual.position.y
	while _sampling:
		if not is_equal_approx(visual.position.y, starting_y):
			_observed_vertical_motion = true
		await process_frame


func _sample(hero: Combatant, sprite: Sprite2D, visual: Node2D, start: Vector2, reach: float) -> void:
	while _sampling:
		var index: int = _frame_index(hero, sprite.texture)
		if index >= 0 and (_observed_frames.is_empty() or _observed_frames.back() != index):
			_observed_frames.append(index)
		var approach_index: int = hero.data.approach_frames.find(sprite.texture)
		if approach_index >= 0:
			if _observed_approach_frames.is_empty() or _observed_approach_frames.back() != approach_index:
				_observed_approach_frames.append(approach_index)
			if _observed_frames.has(1):
				_approach_started_after_attack = true
			if approach_index == 0:
				var bounds: Rect2i = sprite.texture.get_image().get_used_rect()
				if not is_equal_approx(bounds.size.y * sprite.scale.y, 108.0) \
						or not is_zero_approx(sprite.position.y + bounds.end.y * sprite.scale.y):
					_approach_scale_valid = false
		if not is_equal_approx(visual.position.y, start.y):
			_observed_vertical_motion = true
		if visual.position.x < start.x - 0.1 or visual.position.x > start.x + reach + 0.1:
			_unexpected_horizontal_motion = true
		if index > 0 and absf(visual.position.x - start.x) < reach - 0.1:
			_animation_started_before_arrival = true
		await process_frame


func _frame_index(hero: Combatant, texture: Texture2D) -> int:
	for index in hero.data.attack_frames.get_frame_count(&"attack"):
		if hero.data.attack_frames.get_frame_texture(&"attack", index) == texture:
			return index
	return -1


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
