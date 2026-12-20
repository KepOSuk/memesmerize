extends SceneTree

var _failures: Array[String] = []
var _sampling: bool = false
var _observed_frames: Array[int] = []
var _observed_vertical_motion: bool = false
var _unexpected_horizontal_motion: bool = false
var _animation_started_before_arrival: bool = false
var _impact_frame: int = -1
var _impact_count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle: Node = load("res://features/combat/scenes/battle.tscn").instantiate()
	root.add_child(battle)
	await process_frame

	var hero: Combatant = battle.get_node("Hero")
	var enemy: Combatant = battle.get_node("Enemy")
	_check(hero.data.attack_frames.get_frame_count(&"attack") == 15, "The attack needs all 15 poses.")
	var attack: AttackData = load("res://features/combat/resources/hero_attack.tres")
	var counter: AttackData = load("res://features/combat/resources/hero_counter.tres")
	await _check_strike(hero, enemy, attack)
	await _check_strike(hero, enemy, counter)
	var enemy_position: Vector2 = enemy.position
	enemy.position.x = hero.position.x + 70.0
	await _check_strike(hero, enemy, attack)
	enemy.position = enemy_position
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


func _check_strike(hero: Combatant, enemy: Combatant, attack: AttackData) -> void:
	var visual: Node2D = hero.get_node("Visual")
	var sprite: Sprite2D = hero.get_node("Visual/SpriteVisual/Sprite")
	var starting_health: int = enemy.current_health
	var starting_position: Vector2 = visual.position
	var expected_reach: float = maxf(absf(enemy.global_position.x - hero.global_position.x) - 90.0, 0.0)
	_observed_frames.clear()
	_observed_vertical_motion = false
	_unexpected_horizontal_motion = false
	_animation_started_before_arrival = false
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
	var expected_frames: Array[int] = []
	for index in hero.data.attack_frames.get_frame_count(&"attack"):
		expected_frames.append(index)
	expected_frames.append(0)
	_check(_observed_frames == expected_frames, "The attack must play all frames in order: %s" % [_observed_frames])


func _check_enemy_strike(hero: Combatant, enemy: Combatant) -> void:
	var attack: AttackData = load("res://features/combat/resources/goblin_heavy.tres")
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
		if _observed_frames.is_empty() or _observed_frames.back() != index:
			_observed_frames.append(index)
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
