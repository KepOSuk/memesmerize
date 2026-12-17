extends Control

@onready var status_label: Label = %StatusLabel


func _on_new_game_pressed() -> void:
	status_label.show()


func _on_quit_pressed() -> void:
	get_tree().quit()
