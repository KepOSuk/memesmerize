class_name CombatantData
extends Resource

@export var display_name: String = ""
@export_range(1, 999) var max_health: int = 100
@export_range(1, 999) var max_stamina: int = 50
@export var body_color: Color = Color.WHITE
@export var accent_color: Color = Color.GRAY
