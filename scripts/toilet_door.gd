extends Node3D
# Get the Animationsplayer that controls the doors
@onready var animation_player=$AnimationPlayer

#checks if the doors is open or closed.  

var is_open = false 


var player_near = false

# Function  to open the doors. 
func open_door():
	# Play the  animation to open the door
	animation_player.play("door|door|open|Animation Base Layer")
	is_open = true 
	
	#  Function to close the door
func close_door():
	animation_player.play("door|door|close|Animation Base Layer")
	# update the dooe stat to closed
	is_open= false

#check if the player presses the interactions key.
func _input(event):
	if event.is_action_pressed("interact "):
		print("E key works")
	
	#check if the interact button (E) is pressed and the player is near the door area. 
	if event.is_action_pressed("interact ") and player_near:
		print ("E pressed near door")
		
		if is_open:
			close_door()
		else:
			open_door() 


#function that check if thr player enter the area around the door 
func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:   
		player_near= true
		print ("Player is near the door")


# function that check if something leaves the area around the door
func _on_area_3d_body_exited(body: Node3D) -> void:  
	if body is CharacterBody3D: 
		player_near= false  
