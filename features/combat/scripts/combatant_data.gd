class_name CombatantData
extends Resource

@export var id: StringName
@export var display_name: String = ""
@export var tags: Array[StringName] = []
@export_multiline var description: String
@export_range(1, 999) var max_health: int = 100
@export_range(1, 999) var max_stamina: int = 50
@export_range(0.0, 100.0) var energy_regen_per_second: float = 1.0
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
@export var counter_attack: AttackData
@export var enemy_moves: Array[AttackSequence] = []
@export_range(1, 999) var enemy_recover_energy: int = 12
@export var etd_profile: EtdProfile
@export var status_immunities: Array[StringName] = []
