extends CharacterBody3D

#movement
@export var walk_speed: float = 4.0
@export var sprint_speed: float = 8.0
@export var jump_velocity: float = 4.5
@export var mouse_sensitivity: float = 0.003

#Stamina
@export var max_stamina: float = 100.0
@export var stamina_drain: float = 25.0   # lost per second while sprinting
@export var stamina_regen: float = 10.0   # gained per second while not sprinting

#minimap
@export var minimap_size: float = 30.0    # bigger number = more zoomed out
@export var minimap_height: float = 30.0  # how high above the player the camera is

var stamina: float = max_stamina
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

#Hiding
var hiding: bool = false
var wardrobe: Node3D = null
var position_before_hiding: Vector3 = Vector3.ZERO

#Inventory: the name of an item and how many the player has
var inventory: Dictionary = {"Books": 0, "Keys": 0}
var inventory_panel: PanelContainer   # the small window
var inventory_label: Label            # the text inside the window

@onready var head: Node3D = $Head
@onready var stamina_bar: ProgressBar = $CanvasLayer/ProgressBar
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight
@onready var minimap_camera: Camera3D = $CanvasLayer/MinimapContainer/SubViewport/MinimapCamera


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	stamina_bar.max_value = max_stamina
	stamina_bar.show_percentage = false

	flashlight.visible = false   # the flashlight starts turned off

	setup_minimap()
	setup_inventory()


func setup_minimap() -> void:
	# An orthographic camera that looks straight down
	minimap_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	minimap_camera.size = minimap_size
	minimap_camera.far = 100.0
	minimap_camera.rotation_degrees = Vector3(-90, 0, 0)

	# Layer 2 is the roof, so the minimap camera must not see it
	minimap_camera.set_cull_mask_value(2, false)

	# White ambient light, so the minimap is not dark
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	minimap_camera.environment = env


func _process(_delta: float) -> void:
	# The minimap camera stays above the player
	minimap_camera.global_position = global_position + Vector3(0, minimap_height, 0)


func _unhandled_input(event: InputEvent) -> void:
	# Look around with the mouse
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clamp(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))

	# Escape frees the mouse, a click captures it again
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Tab opens and closes the inventory window
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		inventory_panel.visible = not inventory_panel.visible

	# F turns the flashlight on and off
	if event.is_action_pressed("flashlight"):
		flashlight.visible = not flashlight.visible

	# E hides in a wardrobe, or comes out again
	if event.is_action_pressed("interact"):
		if hiding:
			leave_wardrobe()
		else:
			enter_wardrobe()


func _physics_process(delta: float) -> void:
	# No walking while hidden
	if hiding:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	# Sprint only while moving, and only if there is stamina left
	var is_sprinting := Input.is_action_pressed("sprint") and input_dir != Vector2.ZERO and stamina > 0.0

	if is_sprinting:
		stamina -= stamina_drain * delta
	else:
		stamina += stamina_regen * delta
	stamina = clamp(stamina, 0.0, max_stamina)
	stamina_bar.value = stamina

	var speed := sprint_speed if is_sprinting else walk_speed
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	move_and_slide()


# --- Inventory ---

# Makes the hint in the top left corner and the inventory window
func setup_inventory() -> void:
	# The hint text
	var hint := Label.new()
	hint.text = "Press TAB for inventory"
	hint.position = Vector2(20, 20)
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_outline_color", Color.BLACK)
	hint.add_theme_constant_override("outline_size", 6)
	$CanvasLayer.add_child(hint)

	# The window: a dark box with rounded corners
	inventory_panel = PanelContainer.new()
	inventory_panel.custom_minimum_size = Vector2(300, 200)
	inventory_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE   # clicks go through the window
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

	$CanvasLayer.add_child(inventory_panel)
	inventory_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)   # middle of the screen
	inventory_panel.visible = false   # closed at the start
	update_inventory()


# Called by an item (book or key) when the player picks it up
func add_item(item_name: String) -> void:
	inventory[item_name] = inventory.get(item_name, 0) + 1
	update_inventory()


# Returns true if the player has at least one of the item (used by doors)
func has_item(item_name: String) -> bool:
	return inventory.get(item_name, 0) > 0


# Removes one of the item, for example when a key opens a door
func use_item(item_name: String) -> void:
	if has_item(item_name):
		inventory[item_name] -= 1
		update_inventory()


# Writes one line per item, for example "Books: 2"
func update_inventory() -> void:
	var text := ""
	for item_name in inventory:
		text += item_name + ": " + str(inventory[item_name]) + "\n"
	inventory_label.text = text


# --- Hiding in wardrobes ---

# Returns the wardrobe the player is standing next to, or null
func find_wardrobe_in_reach() -> Node3D:
	for hide_point in get_tree().get_nodes_in_group("hiding_spot"):
		var w: Node3D = hide_point.get_parent()
		var is_wardrobe: bool = w.name.begins_with("HidingWardrobe")
		if is_wardrobe and global_position.distance_to(w.global_position) < 2.5:
			return w
	return null


func enter_wardrobe() -> void:
	wardrobe = find_wardrobe_in_reach()
	if wardrobe == null:
		return

	position_before_hiding = global_position
	var hide_point: Marker3D = wardrobe.get_node("HidePoint")

	# Move the player inside the wardrobe, facing out
	global_position = hide_point.global_position + Vector3(0, 1, 0)
	rotation.y = hide_point.global_rotation.y
	$CollisionShape3D.disabled = true   # so the wardrobe walls do not push the player out
	hiding = true

	wardrobe.get_node("AnimationPlayer").play("close")


func leave_wardrobe() -> void:
	# Put the player back where they stood
	global_position = position_before_hiding
	$CollisionShape3D.disabled = false
	hiding = false

	wardrobe.get_node("AnimationPlayer").play("close")
	wardrobe = null
