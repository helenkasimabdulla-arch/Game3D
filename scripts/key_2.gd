# This script is for the second key
extends Node3D

static var key_collected = false

func _on_area_3d_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		key_collected = true
		print("Second key collected")
		queue_free()
