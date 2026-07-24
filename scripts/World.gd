extends Node2D
class_name World

const TILE_SIZE := 32
const WORLD_WIDTH := 200
const WORLD_HEIGHT := 100
const SURFACE_BASE := 30
const SURFACE_VARIATION := 6
const DIRT_DEPTH := 5

enum TileType { GRASS, DIRT, STONE, WOOD, LEAF, WATER }

const TILE_COLORS := {
	TileType.GRASS: Color(0.29, 0.62, 0.25),
	TileType.DIRT: Color(0.55, 0.35, 0.16),
	TileType.STONE: Color(0.58, 0.58, 0.58),
	TileType.WOOD: Color(0.36, 0.2, 0.09),
	TileType.LEAF: Color(0.13, 0.4, 0.13),
	TileType.WATER: Color(0.2, 0.5, 0.85, 0.65),
}

const TILE_NAMES := {
	TileType.GRASS: "Grass",
	TileType.DIRT: "Dirt",
	TileType.STONE: "Stone",
	TileType.WOOD: "Wood",
	TileType.LEAF: "Leaf",
	TileType.WATER: "Water",
}

const TREE_CHANCE := 0.12
const TREE_MIN_SPACING := 4
const TREE_TRUNK_MIN := 3
const TREE_TRUNK_MAX := 5
const TREE_SPAWN_EXCLUSION := 5 # keep trees away from the player's spawn column

const WATER_LEVEL := SURFACE_BASE + 25 # caves at or below this depth flood with water

const POND_MIN_RADIUS := 4
const POND_MAX_RADIUS := 7
const POND_MAX_DEPTH := 3
const POND_SPAWN_EXCLUSION := 15 # keep the pond away from the player's spawn column

@onready var tile_map: TileMapLayer = $TileMapLayer
@onready var mining_overlay: Sprite2D = $MiningOverlay

var _surface_noise := FastNoiseLite.new()
var _cave_noise := FastNoiseLite.new()

func _ready() -> void:
	add_to_group("world")
	tile_map.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tile_map.tile_set = _build_tile_set()
	_generate_world()
	_generate_pond()
	_generate_trees()
	_build_mining_overlay()

func _build_mining_overlay() -> void:
	var image := Image.create(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 1))
	mining_overlay.texture = ImageTexture.create_from_image(image)
	mining_overlay.visible = false

func show_mining_progress(coords: Vector2i, progress: float) -> void:
	mining_overlay.visible = true
	mining_overlay.global_position = tile_map.to_global(tile_map.map_to_local(coords))
	mining_overlay.modulate.a = clamp(progress, 0.0, 1.0) * 0.75

func hide_mining_progress() -> void:
	mining_overlay.visible = false

func _build_tile_set() -> TileSet:
	var tile_set := TileSet.new()
	tile_set.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)

	var physics_layer := tile_set.get_physics_layers_count()
	tile_set.add_physics_layer()
	tile_set.set_physics_layer_collision_layer(physics_layer, 1)

	var full_tile_polygon := PackedVector2Array([
		Vector2(-TILE_SIZE / 2.0, -TILE_SIZE / 2.0),
		Vector2(TILE_SIZE / 2.0, -TILE_SIZE / 2.0),
		Vector2(TILE_SIZE / 2.0, TILE_SIZE / 2.0),
		Vector2(-TILE_SIZE / 2.0, TILE_SIZE / 2.0),
	])

	# Each tile type gets its own single-color texture and its own source
	# (source_id == tile_type), rather than sharing one packed atlas. That
	# way there's no adjacent-cell region math that could sample the wrong
	# color for a non-zero tile type.
	for tile_type in TILE_COLORS:
		var image := Image.create(TILE_SIZE, TILE_SIZE, false, Image.FORMAT_RGBA8)
		image.fill(TILE_COLORS[tile_type])

		var atlas_source := TileSetAtlasSource.new()
		atlas_source.texture = ImageTexture.create_from_image(image)
		atlas_source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)

		# Must register the source with the TileSet before creating tiles on
		# it, otherwise the TileData's physics-layer array is never sized and
		# add_collision_polygon() fails silently (no collision gets attached).
		tile_set.add_source(atlas_source, tile_type)
		atlas_source.create_tile(Vector2i.ZERO)

		# Water is the one tile type you can walk/swim through, so it gets no
		# collision shape at all.
		if tile_type != TileType.WATER:
			var tile_data := atlas_source.get_tile_data(Vector2i.ZERO, 0)
			tile_data.add_collision_polygon(physics_layer)
			tile_data.set_collision_polygon_points(physics_layer, 0, full_tile_polygon)

	return tile_set

func _generate_world() -> void:
	_surface_noise.seed = randi()
	_surface_noise.frequency = 0.05
	_cave_noise.seed = randi()
	_cave_noise.frequency = 0.08

	for x in range(WORLD_WIDTH):
		var surface_y := _surface_height(x)
		for y in range(surface_y, WORLD_HEIGHT):
			# Carve caves once we're a few tiles under the surface.
			if y > surface_y + 3 and _cave_noise.get_noise_2d(x, y) > 0.45:
				if y >= WATER_LEVEL:
					tile_map.set_cell(Vector2i(x, y), TileType.WATER, Vector2i.ZERO)
				continue

			var tile_type: int
			if y == surface_y:
				tile_type = TileType.GRASS
			elif y < surface_y + DIRT_DEPTH:
				tile_type = TileType.DIRT
			else:
				tile_type = TileType.STONE

			tile_map.set_cell(Vector2i(x, y), tile_type, Vector2i.ZERO)

func _generate_pond() -> void:
	var spawn_x := WORLD_WIDTH / 2
	var radius := randi_range(POND_MIN_RADIUS, POND_MAX_RADIUS)

	var center_x: int
	if randf() < 0.5:
		center_x = randi_range(radius + 2, spawn_x - POND_SPAWN_EXCLUSION)
	else:
		center_x = randi_range(spawn_x + POND_SPAWN_EXCLUSION, WORLD_WIDTH - radius - 2)

	# The water sits flat at the center column's natural ground level; every
	# other column in the pond gets carved down (or filled up) to meet it.
	var water_level_y := _surface_height(center_x)

	for x in range(center_x - radius, center_x + radius + 1):
		var dx_ratio := float(x - center_x) / float(radius)
		var depth := int(POND_MAX_DEPTH * (1.0 - dx_ratio * dx_ratio))
		depth = max(depth, 1)
		var basin_bottom_y := water_level_y + depth

		var local_surface_y := _surface_height(x)
		for y in range(mini(local_surface_y, water_level_y), water_level_y):
			tile_map.erase_cell(Vector2i(x, y))

		for y in range(water_level_y, basin_bottom_y + 1):
			tile_map.set_cell(Vector2i(x, y), TileType.WATER, Vector2i.ZERO)

func _generate_trees() -> void:
	var spawn_x := WORLD_WIDTH / 2
	var last_tree_x := -TREE_MIN_SPACING

	for x in range(WORLD_WIDTH):
		if x - last_tree_x < TREE_MIN_SPACING:
			continue
		if absi(x - spawn_x) < TREE_SPAWN_EXCLUSION:
			continue
		if randf() > TREE_CHANCE:
			continue

		_plant_tree(x)
		last_tree_x = x

func _plant_tree(x: int) -> void:
	var surface_y := _surface_height(x)
	if not has_tile(Vector2i(x, surface_y)):
		return # cave carved away the surface here; nothing to root the tree on

	var trunk_height := randi_range(TREE_TRUNK_MIN, TREE_TRUNK_MAX)
	var top_y := surface_y - trunk_height

	for y in range(top_y, surface_y):
		tile_map.set_cell(Vector2i(x, y), TileType.WOOD, Vector2i.ZERO)

	var canopy_coords := [
		Vector2i(x, top_y - 1),
		Vector2i(x - 1, top_y), Vector2i(x, top_y), Vector2i(x + 1, top_y),
		Vector2i(x - 1, top_y - 1), Vector2i(x + 1, top_y - 1),
	]
	for coords in canopy_coords:
		tile_map.set_cell(coords, TileType.LEAF, Vector2i.ZERO)

func _surface_height(x: int) -> int:
	return SURFACE_BASE + int(_surface_noise.get_noise_1d(x) * SURFACE_VARIATION)

func get_surface_spawn_position() -> Vector2:
	var x := WORLD_WIDTH / 2
	var surface_y := _surface_height(x)
	return tile_map.to_global(tile_map.map_to_local(Vector2i(x, surface_y - 3)))

func world_to_cell(world_pos: Vector2) -> Vector2i:
	return tile_map.local_to_map(tile_map.to_local(world_pos))

func has_tile(coords: Vector2i) -> bool:
	return tile_map.get_cell_source_id(coords) != -1

func is_water(coords: Vector2i) -> bool:
	return tile_map.get_cell_source_id(coords) == TileType.WATER

func cell_rect(coords: Vector2i) -> Rect2:
	var center := tile_map.to_global(tile_map.map_to_local(coords))
	var half_size := Vector2(TILE_SIZE, TILE_SIZE) / 2.0
	return Rect2(center - half_size, Vector2(TILE_SIZE, TILE_SIZE))

func break_tile(world_pos: Vector2) -> int:
	var coords := world_to_cell(world_pos)
	var tile_type := tile_map.get_cell_source_id(coords)
	if tile_type == -1:
		return -1
	tile_map.erase_cell(coords)
	return tile_type

func place_tile(world_pos: Vector2, tile_type: int) -> bool:
	var coords := world_to_cell(world_pos)
	if tile_map.get_cell_source_id(coords) != -1:
		return false
	tile_map.set_cell(coords, tile_type, Vector2i.ZERO)
	return true
