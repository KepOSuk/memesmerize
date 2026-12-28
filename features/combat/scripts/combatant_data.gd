class_name CombatantData
extends Resource

@export var display_name: String = ""
@export_range(1, 999) var max_health: int = 100
@export_range(1, 999) var max_stamina: int = 50
@export_range(0.1, 10.0, 0.05) var atb_fill_seconds: float = 1.0
@export var body_color: Color = Color.WHITE
@export var accent_color: Color = Color.GRAY
@export var texture: Texture2D
## Poses after idle, ending with the held guard. Uses the idle texture's scale and anchor.
@export var guard_frames: Array[Texture2D] = []
@export var approach_frames: Array[Texture2D] = []
@export var attack_frames: SpriteFrames
@export var attack_impact_frame: int = 0
@export var equipment: Array[CombatEquipment] = []
