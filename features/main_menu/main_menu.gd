extends Control

const BATTLE_SCENE: String = "res://features/combat/scenes/battle.tscn"


func _on_new_game_pressed() -> void:
	get_tree().change_scene_to_file(BATTLE_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()
