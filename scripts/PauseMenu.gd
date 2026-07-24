extends CanvasLayer

@onready var root: Control = $Root
@onready var main_page: Control = $Root/Panel/MainPage
@onready var controls_page: Control = $Root/Panel/ControlsPage
@onready var inventory_page: Control = $Root/Panel/InventoryPage
@onready var crafting_page: Control = $Root/Panel/CraftingPage
@onready var recipe_list: VBoxContainer = $Root/Panel/CraftingPage/RecipeScroll/RecipeList

@onready var status_label: Label = $Root/Panel/ControlsPage/StatusLabel
@onready var key_buttons: Dictionary = {
	"move_left": $Root/Panel/ControlsPage/BindingsGrid/MoveLeftButton,
	"move_right": $Root/Panel/ControlsPage/BindingsGrid/MoveRightButton,
	"jump": $Root/Panel/ControlsPage/BindingsGrid/JumpButton,
	"select_grass": $Root/Panel/ControlsPage/BindingsGrid/SelectGrassButton,
	"select_dirt": $Root/Panel/ControlsPage/BindingsGrid/SelectDirtButton,
	"select_stone": $Root/Panel/ControlsPage/BindingsGrid/SelectStoneButton,
	"select_wood": $Root/Panel/ControlsPage/BindingsGrid/SelectWoodButton,
	"select_leaf": $Root/Panel/ControlsPage/BindingsGrid/SelectLeafButton,
	"select_water": $Root/Panel/ControlsPage/BindingsGrid/SelectWaterButton,
}

@onready var slot_panels: Array[PanelContainer] = [
	$Root/Panel/InventoryPage/SlotsRow/Slot0,
	$Root/Panel/InventoryPage/SlotsRow/Slot1,
	$Root/Panel/InventoryPage/SlotsRow/Slot2,
	$Root/Panel/InventoryPage/SlotsRow/Slot3,
	$Root/Panel/InventoryPage/SlotsRow/Slot4,
	$Root/Panel/InventoryPage/SlotsRow/Slot5,
]
@onready var slot_icons: Array[ColorRect] = [
	$Root/Panel/InventoryPage/SlotsRow/Slot0/Box0/Icon,
	$Root/Panel/InventoryPage/SlotsRow/Slot1/Box1/Icon,
	$Root/Panel/InventoryPage/SlotsRow/Slot2/Box2/Icon,
	$Root/Panel/InventoryPage/SlotsRow/Slot3/Box3/Icon,
	$Root/Panel/InventoryPage/SlotsRow/Slot4/Box4/Icon,
	$Root/Panel/InventoryPage/SlotsRow/Slot5/Box5/Icon,
]
@onready var slot_counts: Array[Label] = [
	$Root/Panel/InventoryPage/SlotsRow/Slot0/Box0/Count,
	$Root/Panel/InventoryPage/SlotsRow/Slot1/Box1/Count,
	$Root/Panel/InventoryPage/SlotsRow/Slot2/Box2/Count,
	$Root/Panel/InventoryPage/SlotsRow/Slot3/Box3/Count,
	$Root/Panel/InventoryPage/SlotsRow/Slot4/Box4/Count,
	$Root/Panel/InventoryPage/SlotsRow/Slot5/Box5/Count,
]

var normal_style := _build_slot_style(Color(0.3, 0.3, 0.35), 2)
var selected_style := _build_slot_style(Color(0.95, 0.85, 0.3), 3)

var player: Node
var listening_action := ""
var recipe_buttons: Array[Button] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false

	for tile_type in slot_icons.size():
		slot_icons[tile_type].color = World.TILE_COLORS[tile_type]
		slot_panels[tile_type].add_theme_stylebox_override("panel", normal_style)

	_refresh_key_labels()
	_build_recipe_rows()

func _build_recipe_rows() -> void:
	for recipe in Recipes.LIST:
		var row := HBoxContainer.new()

		var label := Label.new()
		label.text = Recipes.describe(recipe)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)

		var button := Button.new()
		button.text = "Craft"
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_on_craft_pressed.bind(recipe))
		row.add_child(button)

		recipe_list.add_child(row)
		recipe_buttons.append(button)

func _build_slot_style(border_color: Color, border_width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.15, 0.15, 0.18)
	style.border_color = border_color
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	return style

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if listening_action != "":
		var new_keycode: int = event.physical_keycode
		if new_keycode != KEY_ESCAPE:
			var conflict_action: String = Keybinds.find_conflict(new_keycode, listening_action)
			Keybinds.set_keycode(listening_action, new_keycode)
			if conflict_action != "":
				Keybinds.set_keycode(conflict_action, KEY_NONE)
				status_label.text = "'%s' was already bound to %s — that binding was cleared." % [
					OS.get_keycode_string(new_keycode), Keybinds.ACTION_LABELS[conflict_action]
				]
			else:
				status_label.text = "Click a key to rebind it"
		else:
			status_label.text = "Click a key to rebind it"
		listening_action = ""
		_refresh_key_labels()
		get_viewport().set_input_as_handled()
		return

	if event.physical_keycode == KEY_ESCAPE:
		if root.visible:
			_close()
		else:
			_open(main_page)
		get_viewport().set_input_as_handled()
		return

	if event.physical_keycode == KEY_TAB:
		if root.visible and inventory_page.visible:
			_close()
		else:
			_open(inventory_page)
		get_viewport().set_input_as_handled()

func _open(page: Control) -> void:
	root.visible = true
	_show_page(page)
	get_tree().paused = true
	if page == inventory_page:
		_update_inventory_display()

func _close() -> void:
	root.visible = false
	get_tree().paused = false

func _show_page(page: Control) -> void:
	listening_action = ""
	status_label.text = "Click a key to rebind it"
	main_page.visible = page == main_page
	controls_page.visible = page == controls_page
	inventory_page.visible = page == inventory_page
	crafting_page.visible = page == crafting_page

func _on_resume_pressed() -> void:
	_close()

func _on_controls_pressed() -> void:
	_show_page(controls_page)
	_refresh_key_labels()

func _on_inventory_pressed() -> void:
	_show_page(inventory_page)
	_update_inventory_display()

func _on_crafting_pressed() -> void:
	_show_page(crafting_page)
	_refresh_crafting_buttons()

func _on_back_pressed() -> void:
	_show_page(main_page)

func _on_craft_pressed(recipe: Dictionary) -> void:
	if not player:
		player = get_tree().get_first_node_in_group("player")
	if player and Recipes.craft(recipe, player.inventory):
		_update_inventory_display()
	_refresh_crafting_buttons()

func _refresh_crafting_buttons() -> void:
	if not player:
		player = get_tree().get_first_node_in_group("player")
	if not player:
		return
	for i in Recipes.LIST.size():
		recipe_buttons[i].disabled = not Recipes.can_craft(Recipes.LIST[i], player.inventory)

func _on_key_button_pressed(action: String) -> void:
	listening_action = action
	status_label.text = "Click new key to bind, or Esc to exit"
	key_buttons[action].text = "..."

func _refresh_key_labels() -> void:
	for action in key_buttons:
		key_buttons[action].text = Keybinds.key_label(action)

func _on_slot_gui_input(event: InputEvent, tile_type: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not player:
		player = get_tree().get_first_node_in_group("player")
	if player:
		player.selected_tile = tile_type
	_update_inventory_display()

func _update_inventory_display() -> void:
	if not player:
		player = get_tree().get_first_node_in_group("player")
	if not player:
		return

	var inventory: Dictionary = player.inventory
	var selected: int = player.selected_tile
	for tile_type in slot_counts.size():
		var count: int = inventory.get(tile_type, 0)
		slot_counts[tile_type].text = "x%d" % count
		var style := selected_style if tile_type == selected else normal_style
		slot_panels[tile_type].add_theme_stylebox_override("panel", style)
