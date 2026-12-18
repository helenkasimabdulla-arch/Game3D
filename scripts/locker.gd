
extends Node3D
# Get the Animationsplayer that controls the doors
@onready var animation_player=$AnimationPlayer

#checks if the locker door is open or closed. 

var is_open = false 

#check if the player is close enough to the locker dooe. 

var player_near = false

# Function that allows the player to open the lockers doors. 
func open_locker():
	# Play the  animation to open the doors. 
	animation_player.play("open")
	# Update the cabinet state to open
	is_open = true 
	
	# another function this one to close the locker doors 
func close_locker():
	#play the same animation backwards to close the lockers doors. 
	animation_player.play_backwards("open")
	# update the cabintes stat to closed
	is_open= false

#check if the player presses the interactions key.
func _input(event):
	if event.is_action_pressed("interact "):
		print("E key works")
	
	#check if the interact button (E) is pressed and the player is near the locker area. 
	if event.is_action_pressed("interact ") and player_near:
		print ("E pressed near locker")
		
		#if the locker is ospen, close it. 
		if is_open:
			close_locker()
			#if the locker is closed, open it. 
		else:
			open_locker() 


#function that check if something enter the area around the locker 
func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D: 
		player_near= true
		print ("Player is near the cabinet")


# function that check if something leaves the area around the locker
func _on_area_3d_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D: 
		player_near= false  
