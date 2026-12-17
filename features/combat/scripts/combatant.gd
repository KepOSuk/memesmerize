class_name Combatant
extends Node2D

signal health_changed(current_health: int, max_health: int)
signal stamina_changed(current_stamina: int, max_stamina: int)
signal died

@export var data: CombatantData
@export var faces_left: bool = false

var current_health: int = 0
var current_stamina: int = 0

@onready var _visual: Node2D = %Visual
@onready var _body: Polygon2D = %Body
@onready var _weapon: Polygon2D = %Weapon
@onready var _name_label: Label = %NameLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _stamina_bar: ProgressBar = %StaminaBar


func _ready() -> void:
	assert(data != null, "Combatant '%s' needs a CombatantData resource." % name)
	current_health = data.max_health
	current_stamina = data.max_stamina
	_visual.scale.x = -1.0 if faces_left else 1.0
	_body.color = data.body_color
	_weapon.color = data.accent_color
	_name_label.text = data.display_name
	health_changed.connect(_update_health_bar)
	stamina_changed.connect(_update_stamina_bar)
	_update_health_bar(current_health, data.max_health)
	_update_stamina_bar(current_stamina, data.max_stamina)


func take_damage(amount: int) -> void:
	if amount <= 0 or current_health == 0:
		return
	current_health = maxi(current_health - amount, 0)
	health_changed.emit(current_health, data.max_health)
	if current_health == 0:
		died.emit()


func spend_stamina(amount: int) -> bool:
	if amount <= 0 or amount > current_stamina:
		return false
	current_stamina -= amount
	stamina_changed.emit(current_stamina, data.max_stamina)
	return true


func _update_health_bar(current: int, maximum: int) -> void:
	_health_bar.max_value = maximum
	_health_bar.value = current


func _update_stamina_bar(current: int, maximum: int) -> void:
	_stamina_bar.max_value = maximum
	_stamina_bar.value = current
