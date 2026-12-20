extends CharacterBody3D

# ---------- Settings (can be changed in the Inspector) ----------

# Movement
@export var walk_speed: float = 4.0
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.003

# Stamina
@export var max_stamina: float = 100.0
@export var stamina_drain: float = 25.0   # stamina lost each second while sprinting
@export var stamina_regen: float = 10.0   # stamina gained each second when not sprinting

# Minimap
@export var minimap_size: float = 30.0    # bigger number = more of the map
@export var minimap_height: float = 30.0  # how high above the player the camera is

# Game over
@export var catch_distance: float = 1.5   # the monster catches the player closer than this

# Hiding
@export var door_time: float = 1.0        # seconds to wait while the doors open


# ---------- Variables ----------

var stamina: float = max_stamina
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Hiding
var hiding: bool = false            # true when the player is inside the wardrobe
var busy: bool = false              # true while the doors move
var wardrobe: Node3D = null         # the wardrobe the player hides in
var doors: AnimationPlayer = null   # opens and closes the doors
var position_before_hiding: Vector3 = Vector3.ZERO

# Inventory (the name of an item and how many the player has)
var inventory: Dictionary = {"Books": 0, "Keys": 0}
var inventory_panel: PanelContainer   # the inventory window
var inventory_label: Label            # the text inside the window

# Messages on the screen
var hide_prompt: Label                # "Press E to hide"
var game_over_screen: ColorRect       # the screen that says GAME OVER
var dead: bool = false
var monster: Node3D = null

# Nodes in the player scene
@onready var head: Node3D = $Head
@onready var stamina_bar: ProgressBar = $CanvasLayer/ProgressBar
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var minimap_camera: Camera3D = $CanvasLayer/MinimapContainer/SubViewport/MinimapCamera


# ---------- Start ----------

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Set up the stamina bar
	stamina_bar.max_value = max_stamina
	stamina_bar.show_percentage = false

	# The flashlight is off at the start
	flashlight.visible = false

	# Find the monster by its name
	monster = get_tree().current_scene.find_child("Monster", true, false)

	# The player must work when the game is paused (we need the R key)
	process_mode = Node.PROCESS_MODE_ALWAYS

	setup_minimap()
	setup_inventory()
	setup_hide_prompt()
	setup_game_over_screen()


# ---------- Every frame ----------

func _process(_delta: float) -> void:
	# The minimap camera stays above the player
	minimap_camera.global_position = global_position + Vector3(0, minimap_height, 0)

	update_hide_prompt()


# Shows or hides the text at the bottom of the screen
func update_hide_prompt() -> void:
	if busy:
		hide_prompt.visible = false
	elif hiding:
		hide_prompt.text = "Press E to come out"
		hide_prompt.visible = true
	else:
		hide_prompt.text = "Press E to hide"
		hide_prompt.visible = find_wardrobe_in_reach() != null


# ---------- Keys and mouse ----------

# Returns true when the given key was just pressed
func key_pressed(event: InputEvent, key: int) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.keycode == key


func _unhandled_input(event: InputEvent) -> void:
	# When the player is dead, only R works
	if dead:
		if key_pressed(event, KEY_R):
			restart_game()
		return

	look_around(event)
	check_mouse_capture(event)

	# Tab opens and closes the inventory
	if key_pressed(event, KEY_TAB):
		inventory_panel.visible = not inventory_panel.visible

	# F turns the flashlight on and off
	if event.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible

	# E hides in a wardrobe or comes out (not while the doors move)
	if key_pressed(event, KEY_E) and not busy:
		if hiding:
			leave_wardrobe()
		else:
			enter_wardrobe()


# Turns the player and the head when the mouse moves
func look_around(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		# The head can not turn more than almost straight up or down
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))


# Escape frees the mouse. A click takes the mouse again.
func check_mouse_capture(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ---------- Movement ----------

func _physics_process(delta: float) -> void:
	# No movement when dead or hiding
	if dead or hiding:
		return

	# The monster catches the player
	if monster_is_close():
		game_over()
		return

	# Gravity pulls the player down when in the air
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Jump
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# The direction the player wants to walk
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	# The player sprints when Shift is down, the player moves and there is stamina
	var wants_to_sprint := Input.is_action_pressed("sprint") and input_dir != Vector2.ZERO
	var has_stamina := stamina > 0.0
	var is_sprinting := wants_to_sprint and has_stamina

	update_stamina(is_sprinting, delta)

	# Set the speed
	var speed := walk_speed
	if is_sprinting:
		speed = sprint_speed

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	move_and_slide()


# Sprinting uses stamina. Standing or walking gives stamina back.
func update_stamina(is_sprinting: bool, delta: float) -> void:
	if is_sprinting:
		stamina -= stamina_drain * delta
	else:
		stamina += stamina_regen * delta

	# Stamina stays between 0 and the maximum
	stamina = clamp(stamina, 0.0, max_stamina)
	stamina_bar.value = stamina


# ---------- Minimap ----------

func setup_minimap() -> void:
	# The camera sees the map from above, without perspective
	minimap_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	minimap_camera.size = minimap_size
	minimap_camera.far = 100.0
	minimap_camera.rotation_degrees = Vector3(-90, 0, 0)

	# Layer 2 is the roof. The minimap camera does not see it.
	minimap_camera.set_cull_mask_value(2, false)

	# White light, so the minimap is not dark
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	minimap_camera.environment = env


# ---------- Messages on the screen ----------

# The text at the bottom of the screen
func setup_hide_prompt() -> void:
	hide_prompt = Label.new()
	hide_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hide_prompt.add_theme_font_size_override("font_size", 28)
	hide_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	hide_prompt.add_theme_constant_override("outline_size", 8)
	$CanvasLayer.add_child(hide_prompt)

	# Put it at the bottom of the screen
	hide_prompt.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hide_prompt.offset_top = -140
	hide_prompt.offset_bottom = -90
	hide_prompt.visible = false


# The black screen with the text GAME OVER
func setup_game_over_screen() -> void:
	# A dark box over the whole screen
	game_over_screen = ColorRect.new()
	game_over_screen.color = Color(0, 0, 0, 0.85)
	$CanvasLayer.add_child(game_over_screen)
	game_over_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# The text in the middle
	var text := Label.new()
	text.text = "GAME OVER\nPress R to restart"
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.add_theme_font_size_override("font_size", 48)
	text.add_theme_color_override("font_color", Color(0.8, 0.1, 0.1))
	game_over_screen.add_child(text)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	game_over_screen.visible = false


# ---------- Game over ----------

# Returns true if the monster is close to the player
func monster_is_close() -> bool:
	if monster == null:
		return false
	return global_position.distance_to(monster.global_position) < catch_distance


# Stops the game and shows the game over screen
func game_over() -> void:
	dead = true
	game_over_screen.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true   # the monster stops moving


# Starts the scene again
func restart_game() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


# ---------- Inventory ----------

# Makes the small text in the corner and the inventory window
func setup_inventory() -> void:
	# The text in the top left corner
	var hint := Label.new()
	hint.text = "Press TAB for inventory"
	hint.position = Vector2(20, 20)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 6)
	$CanvasLayer.add_child(hint)

	# The window: a dark box with round corners
	inventory_panel = PanelContainer.new()
	inventory_panel.custom_minimum_size = Vector2(300, 200)
	inventory_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE   # mouse clicks go through the window
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.85)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	inventory_panel.add_theme_stylebox_override("panel", style)

	# Inside the window: a title and the list of items
	var box := VBoxContainer.new()
	var title := Label.new()
	title.text = "Inventory"
	title.add_theme_font_size_override("font_size", 32)
	inventory_label = Label.new()
	inventory_label.add_theme_font_size_override("font_size", 24)
	box.add_child(title)
	box.add_child(inventory_label)
	inventory_panel.add_child(box)

	# Put the window in the middle of the screen. It is closed at the start.
	$CanvasLayer.add_child(inventory_panel)
	inventory_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	inventory_panel.visible = false
	update_inventory()


# A book or a key calls this when the player picks it up
func add_item(item_name: String) -> void:
	# If the item is new, the number starts at 0
	inventory[item_name] = inventory.get(item_name, 0) + 1
	update_inventory()


# Returns true if the player has at least one of the item
func has_item(item_name: String) -> bool:
	return inventory.get(item_name, 0) > 0


# Takes one of the item away (for example a key that opens a door)
func use_item(item_name: String) -> void:
	if has_item(item_name):
		inventory[item_name] -= 1
		update_inventory()


# Writes one line for each item, for example "Books: 2"
func update_inventory() -> void:
	var text := ""
	for item_name in inventory:
		text += item_name + ": " + str(inventory[item_name]) + "\n"
	inventory_label.text = text


# ---------- Hiding in wardrobes ----------

# Returns the wardrobe the player stands next to, or null if there is none.
# A wardrobe is a node that has a child called HidePoint.
func find_wardrobe_in_reach() -> Node3D:
	for spot in get_tree().get_nodes_in_group("hiding_spot"):
		var w: Node3D = null
		if spot.has_node("HidePoint"):
			w = spot
		elif spot.get_parent().has_node("HidePoint"):
			w = spot.get_parent()

		var is_close: bool = global_position.distance_to(spot.global_position) < 3.0
		if w != null and is_close:
			return w
	return null


# Finds the AnimationPlayer that has the animation "open".
# It looks in the node first, then in the parents.
func find_doors(start: Node) -> AnimationPlayer:
	var n: Node = start
	while n != null:
		var ap = n.get_node_or_null("AnimationPlayer")
		if ap != null and ap.has_animation("open"):
			return ap
		n = n.get_parent()
	return null


# Plays the open animation and waits until the doors are open
func open_doors() -> void:
	if doors == null:
		return
	doors.play("open")
	await get_tree().create_timer(door_time).timeout


# Plays the open animation backwards, so the doors close
func close_doors() -> void:
	if doors != null:
		doors.play_backwards("open")


func enter_wardrobe() -> void:
	wardrobe = find_wardrobe_in_reach()
	if wardrobe == null:
		print("No wardrobe in reach")   # helps to find the problem
		return

	busy = true
	hiding = true   # the player stops walking
	position_before_hiding = global_position

	doors = find_doors(wardrobe)
	if doors == null:
		print("No AnimationPlayer with the animation open found")   # helps to find the problem

	# 1. The doors open
	await open_doors()

	# 2. The player moves inside the wardrobe and looks out
	var hide_point: Marker3D = wardrobe.get_node("HidePoint")
	global_position = hide_point.global_position + Vector3(0, 1, 0)
	rotation.y = hide_point.global_rotation.y
	$CollisionShape3D.disabled = true   # the wardrobe walls do not push the player

	# 3. The doors close
	close_doors()
	busy = false


func leave_wardrobe() -> void:
	busy = true

	# 1. The doors open
	await open_doors()

	# 2. The player moves back to where they stood
	global_position = position_before_hiding
	$CollisionShape3D.disabled = false
	hiding = false

	# 3. The doors close
	close_doors()
	doors = null
	wardrobe = null
	busy = false
