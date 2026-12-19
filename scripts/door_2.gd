# This script is for the second locked door
extends Node3D

const KeyScript = preload("res://scripts/key_2.gd")

var player_near = false
var is_open = false

func _input(event):
	if event.is_action_pressed("interact ") and player_near and KeyScript.key_collected:
		if is_open:
			close_door()
		else:
			open_door()

func open_door():
	$AnimationPlayer.play("open")
	is_open = true

func close_door():
	$AnimationPlayer.play_backwards("open")
	is_open = false


func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_near = true

func _on_area_3d_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		player_near = false
