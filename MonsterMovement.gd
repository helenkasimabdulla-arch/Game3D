extends CharacterBody3D

@export var speed: float = 4.0
@export var sight: float = 15


var boost: float
var idle: bool = false
var chase: bool = false
#Refers to the player tree
@onready var player: Node3D = get_tree().get_first_node_in_group("Player")
#@onready var points: Node3D = get_tree().get_first_node_in_group("patrol_point")
@onready var nav = $NavigationAgent3D
@onready var target: Node3D
@onready var patrol_points: Array[Node] = get_tree().get_nodes_in_group("patrol_point")
@onready var doors: Array[Node] = get_tree().get_nodes_in_group("doors")


func _physics_process(delta: float) -> void:	
	if not player:
		return
	if global_position.distance_to(player.global_position) <= sight and not player.hiding:
		target = player
		idle = false
		chase = true	
	else: 
		chase = false
		if idle == false:
			idle = true
			target = select_target(patrol_points)
		
		if global_position.distance_to(target.global_position) <= 3:
			idle = false
	if chase == true:
		boost = 1.3
	else:
		boost = 1
	#target = select_target(patrol_points)
	#target = player
	#target = points
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y -= 2
	var next_location = nav.get_next_path_position()
	var current_location = global_transform.origin
	var new_velocity = (next_location - current_location).normalized() * speed * boost
	var look_pos = next_location
	look_pos.y = global_position.y
	look_at(look_pos)
	velocity = velocity.move_toward(new_velocity, 2.5)
	move_and_slide()
	nav.target_position = target.global_transform.origin
	for door in doors:
		if(global_position.distance_to(door.global_position)< 3):
			if(door.is_open == false):
				door.open_door()
		if(global_position.distance_to(door.global_position) < 5 and global_position.distance_to(door.global_position) >= 3):
			if door.is_open:
				door.close_door()
	
func select_target(patrol_points):
	return patrol_points.pick_random()
	
