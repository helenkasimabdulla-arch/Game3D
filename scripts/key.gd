# This script is for the key
extends Area3D

static var key_collected = false


# Runs when something enters the key area
func _on_body_entered(body: Node3D) -> void:
	# Only the player has the function add_item (the monster does not)
	if body.has_method("add_item"):
		key_collected = true
		body.add_item("Keys")   # puts the key in the inventory
		print("key collected")
		queue_free()            # removes the key from the map
