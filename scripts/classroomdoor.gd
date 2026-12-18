extends Node3D

var player_near = false
var is_open = false

# check if the player presses the interactions key.

func _input(event):
	if event.is_action_pressed("interact ") and player_near:
		
		if is_open:
			close_door()
		else:
			open_door()


# Function that allows the player to open the  doors
func open_door():
	$AnimationPlayer.play("open")
	is_open = true

# Function that allows to close the  doors 

func close_door():
	$AnimationPlayer.play_backwards("open")
	is_open = false

#Signals. Function that check if player enter the area around the door 

func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_near = true

#Signals. Function that check if the player leave the area around the door 

func _on_area_3d_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_near = false
