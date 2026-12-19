extends Control


# Runs when the player clicks START GAME
func start_button_pressed() -> void:
	get_tree().change_scene_to_file("res://test.tscn")


# Runs when the player clicks EXIT
func exit_button_pressed() -> void:
	get_tree().quit()
