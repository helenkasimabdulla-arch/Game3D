extends CharacterBody3D

# --- Bevægelse ---
@export var walk_speed: float = 4.0 
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.003

# --- Stamina ---
@export var max_stamina: float = 100.0
@export var stamina_drain: float = 25.0
@export var stamina_regen: float = 10.0
@export var regen_delay: float = 1.0
@export var min_stamina_to_sprint: float = 15.0

var stamina: float = max_stamina
var regen_timer: float = 0.0
var exhausted: bool = false

#Hiding
var hiding: bool = false                            # true while the player is inside a wardrobe
var wardrobe: Node3D = null                         # the wardrobe the player is hiding in
var position_before_hiding: Vector3 = Vector3.ZERO  # where the player stood before hiding

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# --- Minimap ---
@export var minimap_size: float = 30.0     # how much of the map is visible (bigger = more zoomed out)
@export var minimap_height: float = 30.0   # how high above the player the minimap camera is

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var stamina_bar: ProgressBar = $CanvasLayer/ProgressBar
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var minimap_camera: Camera3D = $CanvasLayer/MinimapContainer/SubViewport/MinimapCamera


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Sprint bar
	stamina_bar.max_value = max_stamina
	stamina_bar.value = stamina
	stamina_bar.show_percentage = false
	stamina_bar.visible = true

	# Flashlight (off at the start)
	flashlight.visible = false
	flashlight.light_energy = 3.0
	flashlight.spot_range = 15.0
	flashlight.spot_angle = 35.0
	flashlight.shadow_enabled = true

	# Minimap: an orthographic camera that looks straight down
	minimap_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	minimap_camera.size = minimap_size
	minimap_camera.far = 100.0
	minimap_camera.rotation_degrees = Vector3(-90, 0, 0)
	minimap_camera.set_cull_mask_value(2, false)    # the minimap camera does not see layer 2 (the roof)

	# Bright ambient light, so the minimap is not dark
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.0
	minimap_camera.environment = env


func _process(_delta: float) -> void:
	# The minimap camera follows the player from above
	minimap_camera.position = Vector3(global_position.x, global_position.y + minimap_height, global_position.z)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))

	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Press F to turn the flashlight on or off
	if event.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible

	# Press E to hide in a wardrobe, or press E again to come out
	if event.is_action_pressed("interact "):
		if hiding == true:
			leave_wardrobe()
		else:
			enter_wardrobe()


func _physics_process(delta: float) -> void:
	# The player can't walk while hiding (looking around still works)
	if hiding == true:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	var wants_to_sprint := Input.is_action_pressed("sprint") and input_dir != Vector2.ZERO
	var can_sprint := not exhausted and stamina > 0.0
	var is_sprinting := wants_to_sprint and can_sprint

	if is_sprinting:
		stamina -= stamina_drain * delta
		regen_timer = regen_delay
		if stamina <= 0.0:
			stamina = 0.0
			exhausted = true
	else:
		if regen_timer > 0.0:
			regen_timer -= delta
		else:
			stamina = min(stamina + stamina_regen * delta, max_stamina)
		if exhausted and stamina >= min_stamina_to_sprint:
			exhausted = false

	var speed := sprint_speed if is_sprinting else walk_speed

	if direction:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
	else:
		velocity.x = move_toward(velocity.x, 0, speed)
		velocity.z = move_toward(velocity.z, 0, speed)

	move_and_slide()

	stamina_bar.value = stamina


# Hiding in wardrobes

# Returns the wardrobe the player is standing next to, or null if there is none.
func find_wardrobe_in_reach() -> Node3D:
	var hide_points: Array = get_tree().get_nodes_in_group("hiding_spot")
	for i in range(hide_points.size()):
		var w: Node3D = hide_points[i].get_parent()
		var is_wardrobe: bool = w.name.begins_with("HidingWardrobe")
		var distance: float = global_position.distance_to(w.global_position)
		if is_wardrobe && distance < 2.5:
			return w
	return null

#Runs the script above and checks if there is a wardrobe
func enter_wardrobe() -> void:
	wardrobe = find_wardrobe_in_reach()
	if wardrobe == null:
		return
#Remembers the position of the player before hiding
	position_before_hiding = global_position
	var hide_point: Marker3D = wardrobe.get_node("HidePoint")
	var animation: AnimationPlayer = wardrobe.get_node("AnimationPlayer")

	# Move the player inside the wardrobe, facing out
	global_position = hide_point.global_position + Vector3(0, 1, 0)
	rotation.y = hide_point.global_rotation.y
	$CollisionShape3D.disabled = true    # so the wardrobe walls don't push the player out
	hiding = true

	animation.play("close")    # doors swing shut behind the player


func leave_wardrobe() -> void:
	var animation: AnimationPlayer = wardrobe.get_node("AnimationPlayer")

	# Put the player back where they stood
	global_position = position_before_hiding
	$CollisionShape3D.disabled = false
	hiding = false

	animation.play("close")    # doors swing shut behind the player
	wardrobe = null
