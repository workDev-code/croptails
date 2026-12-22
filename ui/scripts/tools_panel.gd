## Tool buttons: the three farming tools as clickable buttons. The selected
## button is highlighted. Clicking a button selects that tool on the player.
##
## Styling lives in ui/resources/game_ui_theme.tres, not in code:
##   - "ToolSlot" / "SeedSlot" (normal) and "ToolSlotSelected" / "SeedSlotSelected"
##     (selected) : the look of each group
## Scripts choose WHICH button is selected (state); the theme decides HOW it looks.
##
## The panel never reads Player state on its own; it asks the player once for
## the current tool and then listens to tool_changed.
class_name ToolsPanel
extends PanelContainer

## Button node names under MarginContainer/HBoxContainer, ordered to match the
## number keys 1 / 2 / 3 and PlayerConstants.Tool.
const BUTTON_PATHS: Array[NodePath] = [
	^"MarginContainer/HBoxContainer/Axe",
	^"MarginContainer/HBoxContainer/Hoe",
	^"MarginContainer/HBoxContainer/WaterCan",
]
## Seed buttons, in order. Each one picks the crop id that is planted.
const SEED_PATHS: Array[NodePath] = [
	^"MarginContainer/HBoxContainer/WheatSeed",
	^"MarginContainer/HBoxContainer/EggplantSeed",
]
const SEED_CROP_IDS: Array[StringName] = [&"wheat", &"eggplant"]

const TOOL_ORDER: Array[PlayerConstants.Tool] = [
	PlayerConstants.Tool.CHOPPING,
	PlayerConstants.Tool.TILLING,
	PlayerConstants.Tool.WATERING,
]

var _buttons: Dictionary = {}  # PlayerConstants.Tool -> Button
var _selected: PlayerConstants.Tool = PlayerConstants.Tool.TILLING
var _seed_buttons: Dictionary = {}  # StringName crop id -> Button
var _selected_seed: StringName = &""
var _player: Player


func _ready() -> void:
	for i in TOOL_ORDER.size():
		var button := get_node_or_null(BUTTON_PATHS[i]) as Button
		if button == null:
			push_error("ToolsPanel: missing button at %s" % BUTTON_PATHS[i])
			continue
		_buttons[TOOL_ORDER[i]] = button
		button.pressed.connect(_on_button_pressed.bind(TOOL_ORDER[i]))
	for i in SEED_CROP_IDS.size():
		var seed_button := get_node_or_null(SEED_PATHS[i]) as Button
		if seed_button == null:
			push_error("ToolsPanel: missing seed button at %s" % SEED_PATHS[i])
			continue
		_seed_buttons[SEED_CROP_IDS[i]] = seed_button
		seed_button.pressed.connect(_on_seed_pressed.bind(SEED_CROP_IDS[i]))
	show_selected(_selected)


## Connects to the player. Safe to call once after the panel is in the tree.
func bind_player(player: Player) -> void:
	if player == null:
		return
	_player = player
	if not player.tool_changed.is_connected(_on_tool_changed):
		player.tool_changed.connect(_on_tool_changed)
	show_selected(player.selected_tool)


func show_selected(tool: PlayerConstants.Tool) -> void:
	_selected = tool
	for key in _buttons:
		_set_selected_look(_buttons[key], &"ToolSlot", key == tool)


## Crop id of the seed the player will plant next; &"" when none is chosen.
func selected_seed() -> StringName:
	return _selected_seed


func seed_button_count() -> int:
	return _seed_buttons.size()


func get_seed_button(crop_id: StringName) -> Button:
	return _seed_buttons.get(crop_id)


func select_seed(crop_id: StringName) -> void:
	_selected_seed = crop_id
	for key in _seed_buttons:
		_set_selected_look(_seed_buttons[key], &"SeedSlot", key == crop_id)


func selected_tool() -> PlayerConstants.Tool:
	return _selected


func button_count() -> int:
	return _buttons.size()


func get_button(tool: PlayerConstants.Tool) -> Button:
	return _buttons.get(tool)


func _on_button_pressed(tool: PlayerConstants.Tool) -> void:
	if _player != null:
		_player.select_tool(tool)
	else:
		show_selected(tool)


## Adds or removes the selected look without touching the slot's own variation
## (ToolSlot / SeedSlot), which the scene sets and the theme owns.
## `group` is ToolSlot or SeedSlot; the caller knows which one it is.
func _set_selected_look(button: Button, group: StringName, is_selected: bool) -> void:
	button.theme_type_variation = StringName(String(group) + "Selected") if is_selected else group


## Shows how many seeds of `crop_id` the player holds. The count label is hidden
## until a count is set, so the panel never shows a made-up number.
func set_seed_count(crop_id: StringName, count: int) -> void:
	var seed_button: Button = _seed_buttons.get(crop_id)
	if seed_button == null:
		return
	var label := seed_button.get_node_or_null("Count") as Label
	if label == null:
		return
	label.text = "x%d" % count
	label.visible = true


func _on_seed_pressed(crop_id: StringName) -> void:
	select_seed(crop_id)


func _on_tool_changed(tool: PlayerConstants.Tool) -> void:
	show_selected(tool)
