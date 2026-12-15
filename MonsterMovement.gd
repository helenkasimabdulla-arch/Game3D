extends CharacterBody3D

@export var speed: float = 4.0
@export var sight: int = 10

#Refers to the player tree
@onready var player: Node3D = get_tree().get_first_node_in_group("Player")
@onready var nav = $NavigationAgent3D
func _physics_process(delta: float) -> void:
	if not player:
		return
		
	
		
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y -= 2
	var next_location = nav.get_next_path_position()
	var current_location = global_transform.origin
	var new_velocity = (next_location - current_location).normalized() * speed
	
	velocity = velocity.move_toward(new_velocity, 2.5)
	move_and_slide()
	
func target_position(target):
		nav.target_position = target
		
