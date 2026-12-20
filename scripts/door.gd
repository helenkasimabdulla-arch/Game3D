extends Node3D

#Accesses the key script 
const KeyScript = preload("res://scripts/key.gd")

# References the  AnimationsPlayer node
@onready var animation_player=$AnimationPlayer

#Tracks the door state
var is_open = false 

#Tracks whether the player is nearby
var player_near = false

# Opens the door
func open_door():
	animation_player.play("open")
	is_open = true 
	
# Closes the  doors 
func close_door():
	animation_player.play_backwards("open")
	is_open= false

#Handles player input 
func _input(event):
	#check the interaction conditions
	if event.is_action_pressed("interact ") and player_near and KeyScript.key_collected:
		print ("E pressed near door")
		if is_open:
			close_door()
		else:
			open_door() 

#Detects when the player enter the interaction area
func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D: 
		player_near= true
		print ("Player is near the door")

# Detects when the player leaves the interaction area
func _on_area_3d_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D: 
		player_near= false  
