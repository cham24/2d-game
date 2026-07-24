extends CharacterBody2D

const SPEED := 220.0
const JUMP_VELOCITY := -274.3 # peak height = 1.2 tiles, derived from GRAVITY below
const GRAVITY := 980.0
const REACH := 160.0
const MINE_TIME := 0.8
const WATER_SPEED_MULTIPLIER := 0.5

@onready var sprite: Sprite2D = $Sprite
@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var world: Node2D
var selected_tile := 1 # World.TileType.DIRT
var inventory := {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0} # GRASS, DIRT, STONE, WOOD, LEAF, WATER

var mining_coords := Vector2i.ZERO
var mining_active := false
var mining_progress := 0.0

func _ready() -> void:
	add_to_group("player")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = ImageTexture.create_from_image(_build_player_image())

	world = get_tree().get_first_node_in_group("world")
	if world:
		global_position = world.get_surface_spawn_position()

func _build_player_image() -> Image:
	var image := Image.create(24, 44, false, Image.FORMAT_RGBA8)
	var skin := Color(0.94, 0.78, 0.6)
	var shirt := Color(0.2, 0.45, 0.85)
	var pants := Color(0.15, 0.15, 0.35)
	var shoes := Color(0.1, 0.1, 0.1)

	image.fill_rect(Rect2i(4, 0, 16, 12), skin)    # head
	image.fill_rect(Rect2i(0, 12, 2, 16), skin)    # left arm
	image.fill_rect(Rect2i(22, 12, 2, 16), skin)   # right arm
	image.fill_rect(Rect2i(2, 12, 20, 16), shirt)  # torso
	image.fill_rect(Rect2i(2, 28, 9, 12), pants)   # left leg
	image.fill_rect(Rect2i(13, 28, 9, 12), pants)  # right leg
	image.fill_rect(Rect2i(2, 40, 9, 4), shoes)    # left shoe
	image.fill_rect(Rect2i(13, 40, 9, 4), shoes)   # right shoe

	return image

func _physics_process(delta: float) -> void:
	var speed_multiplier := 1.0
	if world and world.is_water(world.world_to_cell(global_position)):
		speed_multiplier = WATER_SPEED_MULTIPLIER

	velocity.y += GRAVITY * delta * speed_multiplier

	var direction := 0.0
	if Input.is_physical_key_pressed(Keybinds.get_keycode("move_left")):
		direction -= 1.0
	if Input.is_physical_key_pressed(Keybinds.get_keycode("move_right")):
		direction += 1.0
	velocity.x = direction * SPEED * speed_multiplier

	move_and_slide()

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	var keycode: int = event.physical_keycode
	if keycode == Keybinds.get_keycode("jump"):
		if is_on_floor():
			velocity.y = JUMP_VELOCITY
	elif keycode == Keybinds.get_keycode("select_grass"):
		selected_tile = 0
	elif keycode == Keybinds.get_keycode("select_dirt"):
		selected_tile = 1
	elif keycode == Keybinds.get_keycode("select_stone"):
		selected_tile = 2
	elif keycode == Keybinds.get_keycode("select_wood"):
		selected_tile = 3
	elif keycode == Keybinds.get_keycode("select_leaf"):
		selected_tile = 4
	elif keycode == Keybinds.get_keycode("select_water"):
		selected_tile = 5

func _unhandled_input(event: InputEvent) -> void:
	if not world or not (event is InputEventMouseButton and event.pressed):
		return

	if event.button_index == MOUSE_BUTTON_RIGHT:
		var mouse_pos := get_global_mouse_position()
		if global_position.distance_to(mouse_pos) > REACH:
			return

		var target: Vector2i = world.world_to_cell(mouse_pos)
		var target_rect: Rect2 = world.cell_rect(target)
		if _get_body_rect().intersects(target_rect):
			return

		if inventory.get(selected_tile, 0) > 0 and world.place_tile(mouse_pos, selected_tile):
			inventory[selected_tile] -= 1

func _get_body_rect() -> Rect2:
	var body_size: Vector2 = (collision_shape.shape as RectangleShape2D).size
	return Rect2(global_position - body_size / 2.0, body_size)

func _process(delta: float) -> void:
	_update_mining(delta)

func _update_mining(delta: float) -> void:
	if not world:
		return

	var mouse_pos := get_global_mouse_position()
	var in_reach := global_position.distance_to(mouse_pos) <= REACH
	var target: Vector2i = world.world_to_cell(mouse_pos)
	var holding := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var target_valid: bool = holding and in_reach and world.has_tile(target)

	if not target_valid:
		_cancel_mining()
		return

	if not mining_active or target != mining_coords:
		mining_active = true
		mining_coords = target
		mining_progress = 0.0

	mining_progress += delta
	world.show_mining_progress(mining_coords, mining_progress / MINE_TIME)

	if mining_progress >= MINE_TIME:
		var mined_tile: int = world.break_tile(mouse_pos)
		if mined_tile != -1:
			inventory[mined_tile] = inventory.get(mined_tile, 0) + 1
		_cancel_mining()

func _cancel_mining() -> void:
	if mining_active:
		mining_active = false
		mining_progress = 0.0
		world.hide_mining_progress()
