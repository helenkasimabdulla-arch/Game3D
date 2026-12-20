extends Area3D

#Tracks wether  the key has been collected
static var key_collected = false

#Detects when a body enters the key's interaction area
func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		key_collected = true 
		print ("key collected")
		queue_free()
