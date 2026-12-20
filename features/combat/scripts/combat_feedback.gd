class_name CombatFeedback
extends Node2D
## Transient visual feedback around a combatant: floating texts and the counter-attack cue.

const POPUP_START: Vector2 = Vector2(-60.0, -190.0)
const POPUP_WIDTH: float = 120.0
const RING_CENTER: Vector2 = Vector2(0.0, -55.0)
const RING_RADIUS: float = 40.0
const RING_POINTS: int = 32
const CUE_START_SCALE: float = 3.0


func show_popup(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = POPUP_START
	label.custom_minimum_size.x = POPUP_WIDTH
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	add_child(label)
	var tween := create_tween().set_parallel()
	tween.tween_property(label, "position:y", POPUP_START.y - 40.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


## A ring shrinks onto a fixed target ring; the player must act when they overlap.
func show_counter_cue(duration: float) -> void:
	show_popup("CONTRE !", Color(0.4, 1.0, 1.0))
	var target := _make_ring(Color(1.0, 1.0, 1.0, 0.8))
	var closing := _make_ring(Color(0.3, 1.0, 1.0, 1.0))
	closing.scale = Vector2.ONE * CUE_START_SCALE
	var tween := create_tween()
	tween.tween_property(closing, "scale", Vector2.ONE, duration)
	tween.tween_interval(0.15)
	tween.tween_callback(target.queue_free)
	tween.tween_callback(closing.queue_free)


func _make_ring(color: Color) -> Line2D:
	var ring := Line2D.new()
	ring.position = RING_CENTER
	ring.width = 4.0
	ring.default_color = color
	ring.closed = true
	for i in RING_POINTS:
		ring.add_point(Vector2.from_angle(TAU * i / RING_POINTS) * RING_RADIUS)
	add_child(ring)
	return ring
