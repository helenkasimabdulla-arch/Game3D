extends CharacterBody3D

@export var speed: float = 4.0 #the speed of the monster
@export var sight: float = 10 #how far the monster can look
@export var boost: float = 1 

@onready var idle: bool = false #is the monster doing idle behaviour
@onready var chase: bool = false #is the monster chasing
#Refers to the player tree
@onready var player: Node3D = get_tree().get_first_node_in_group("Player") #imports the player location
#@onready var points: Node3D = get_tree().get_first_node_in_group("patrol_point")
@onready var nav = $NavigationAgent3D #imports the navigation agent from monster
@onready var target: Node3D #unassigned target
@onready var patrol_points: Array[Node] = get_tree().get_nodes_in_group("patrol_point") #imports the group tree of patrol_points as an array


func _physics_process(delta: float) -> void:	
	if not player:
		return #if the player doesnt exist return
	if global_position.distance_to(player.global_position) <= sight:
		target = player
		idle = false
		chase = true	#if the player is within sight it targets the player and turns chase to true and idle to false
	else: 
		chase = false #if player isnt within sight it turns chase off
		if idle == false: #if idle is off it sets it to true then gives a new target waypoint
			idle = true
			target = select_target(patrol_points)
		
		if global_position.distance_to(target.global_position) <= 3: #if the monster is within 3 units of the target it turns idle off
			idle = false
	if chase == true: #if the monster is chaing then it gets a small boost so it can catch the player
		boost = 1.3
	else:
		boost = 1
	#target = select_target(patrol_points)
	#target = player
	#target = points
	if not is_on_floor():
		velocity.y -= 9.8 * delta #makes sure the monster is on the floor
	else:
		velocity.y -= 2
		
	var next_location = nav.get_next_path_position() #gets the location of the next path node
	var current_location = global_transform.origin #gets the current location of the monster
	var new_velocity = (next_location - current_location).normalized() * speed * boost #calculates the velocity in the directions of the next target
	var flat_target: = Vector3(next_location.x, global_position.y, next_location.z) #makes a flat version of next location so the monster doesnt look up and down towards where its moving
	look_at(flat_target) #looks towards the target
	velocity = velocity.move_toward(new_velocity, 2.5) #moves in the direction of the velocity
	move_and_slide() #runs physics
	nav.target_position = target.global_transform.origin #writes a new target to the navigation agent
	
	
	
	

func select_target(patrol_points): #selects a new random target of the patrol points
	return patrol_points.pick_random()
	
