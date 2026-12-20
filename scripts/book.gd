# This script controls the book
extends Area3D


# Runs when something enters the book area
func _on_body_entered(body: Node3D) -> void:
	# Only the player has the function add_item (the monster does not)
	if body.has_method("add_item"):
		body.add_item("Books")   # puts the book in the inventory
		print("book collected")
		queue_free()             # removes the book from the map
