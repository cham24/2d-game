extends RefCounted
class_name Recipes

# Add new recipes here - the Crafting page builds its rows from this list
# automatically, no scene changes needed. "result"/costs keys are
# World.TileType values; "result_count" is how many you get per craft.
const LIST := [
	{
		"result": World.TileType.STONE,
		"result_count": 1,
		"costs": {World.TileType.DIRT: 4},
	},
]

static func can_craft(recipe: Dictionary, inventory: Dictionary) -> bool:
	for tile_type in recipe.costs:
		if inventory.get(tile_type, 0) < recipe.costs[tile_type]:
			return false
	return true

static func craft(recipe: Dictionary, inventory: Dictionary) -> bool:
	if not can_craft(recipe, inventory):
		return false
	for tile_type in recipe.costs:
		inventory[tile_type] -= recipe.costs[tile_type]
	inventory[recipe.result] = inventory.get(recipe.result, 0) + recipe.result_count
	return true

static func describe(recipe: Dictionary) -> String:
	var cost_parts: Array[String] = []
	for tile_type in recipe.costs:
		cost_parts.append("%d %s" % [recipe.costs[tile_type], World.TILE_NAMES[tile_type]])
	var result_name: String = World.TILE_NAMES[recipe.result]
	return "%s x%d  (needs %s)" % [result_name, recipe.result_count, ", ".join(cost_parts)]
