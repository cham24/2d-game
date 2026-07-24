extends Node

const DEFAULTS := {
	"move_left": KEY_A,
	"move_right": KEY_D,
	"jump": KEY_SPACE,
	"select_grass": KEY_1,
	"select_dirt": KEY_2,
	"select_stone": KEY_3,
	"select_wood": KEY_4,
	"select_leaf": KEY_5,
	"select_water": KEY_6,
}

const ACTION_LABELS := {
	"move_left": "Move Left",
	"move_right": "Move Right",
	"jump": "Jump",
	"select_grass": "Select Grass",
	"select_dirt": "Select Dirt",
	"select_stone": "Select Stone",
	"select_wood": "Select Wood",
	"select_leaf": "Select Leaf",
	"select_water": "Select Water",
}

var bindings := DEFAULTS.duplicate()

func get_keycode(action: String) -> int:
	return bindings.get(action, KEY_NONE)

func set_keycode(action: String, keycode: int) -> void:
	bindings[action] = keycode

func key_label(action: String) -> String:
	var keycode := get_keycode(action)
	if keycode == KEY_NONE:
		return "Unbound"
	return OS.get_keycode_string(keycode)

# Returns the action already using this keycode (other than ignore_action), or "" if none.
func find_conflict(keycode: int, ignore_action: String) -> String:
	for action in bindings:
		if action != ignore_action and bindings[action] == keycode:
			return action
	return ""
