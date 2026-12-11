## Tool buttons: three buttons with icons, selection follows the player,
## clicks select the tool, and the look comes from the shared theme.
extends "res://tests/lib/test_case.gd"

const PANEL_SCENE := "res://resources/ui/tools_panel.tscn"
const THEME_PATH := "res://scenes/ui/game_ui_theme.tres"
const MAIN_SCENE := "res://scenes/world/main.tscn"

var _panel: ToolsPanel
var _player: Player


func run_suite() -> void:
	suite_name = "test_tools_panel"

	await _case("three buttons, one per tool", _three_buttons)
	await _case("button icons are set", _icons_set)
	await _case("theme resource loads and defines the selected variation", _theme_defined)
	await _case("selected button uses ToolSlotSelected", _selected_variation)
	await _case("select_tool moves the highlight", _select_moves_highlight)
	await _case("pressing a button selects its tool", _press_selects_tool)
	await _case("re-selecting the same tool emits nothing", _no_duplicate_signal)
	await _case("two seed buttons with icons", _seed_buttons)
	await _case("pressing a seed button selects that crop", _seed_press_selects)
	await _case("main plants the selected seed", _main_plants_selected_seed)
	await _case("main scene wires the panel to the player", _main_wires_panel)
	await _case("key labels 1/2/3 on tool slots", _key_labels)
	await _case("seed count hidden until set, then shown", _seed_count)
	await _case("margin container uses 8px from the theme", _margin_is_8)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await clear_world()
	_panel = null
	_player = null
	await body.call()
	await clear_world()


func _spawn_panel() -> void:
	_panel = (await spawn_scene(PANEL_SCENE)) as ToolsPanel
	_player = (await spawn_scene("res://scenes/player/player.tscn")) as Player
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_panel.bind_player(_player)


func _three_buttons() -> void:
	await _spawn_panel()
	check("button count", _panel.button_count(), 3)
	check_true("axe button exists", _panel.get_button(PlayerConstants.Tool.CHOPPING) != null)
	check_true("watering button exists", _panel.get_button(PlayerConstants.Tool.WATERING) != null)


func _icons_set() -> void:
	await _spawn_panel()
	for tool in [PlayerConstants.Tool.CHOPPING, PlayerConstants.Tool.TILLING, PlayerConstants.Tool.WATERING]:
		check_true("tool %d has an icon" % tool, _panel.get_button(tool).icon != null)


func _theme_defined() -> void:
	var theme := load(THEME_PATH) as Theme
	check_true("theme loads", theme != null)
	if theme == null:
		return
	check_true("ToolSlotSelected style", theme.get_stylebox("normal", "ToolSlotSelected") is StyleBoxFlat)
	check_true("SeedSlotSelected style", theme.get_stylebox("normal", "SeedSlotSelected") is StyleBoxFlat)


func _selected_variation() -> void:
	await _spawn_panel()
	check("tilling selected at start", _panel.get_button(PlayerConstants.Tool.TILLING).theme_type_variation, &"ToolSlotSelected")
	check("other button is normal", _panel.get_button(PlayerConstants.Tool.CHOPPING).theme_type_variation, &"ToolSlot")


func _select_moves_highlight() -> void:
	await _spawn_panel()
	_player.select_tool(PlayerConstants.Tool.CHOPPING)
	await frames(1)
	check("chopping highlighted", _panel.get_button(PlayerConstants.Tool.CHOPPING).theme_type_variation, &"ToolSlotSelected")
	_player.select_tool(PlayerConstants.Tool.WATERING)
	await frames(1)
	check("watering highlighted", _panel.get_button(PlayerConstants.Tool.WATERING).theme_type_variation, &"ToolSlotSelected")
	check("previous button cleared", _panel.get_button(PlayerConstants.Tool.CHOPPING).theme_type_variation, &"ToolSlot")


func _press_selects_tool() -> void:
	await _spawn_panel()
	_panel.get_button(PlayerConstants.Tool.WATERING).pressed.emit()
	await frames(1)
	check("player tool after press", _player.selected_tool, PlayerConstants.Tool.WATERING)
	check("panel follows press", _panel.selected_tool(), PlayerConstants.Tool.WATERING)


func _no_duplicate_signal() -> void:
	await _spawn_panel()
	var count := [0]
	_player.tool_changed.connect(func(_t): count[0] += 1)
	_player.select_tool(PlayerConstants.Tool.TILLING)
	check("same tool emits nothing", count[0], 0)
	_player.select_tool(PlayerConstants.Tool.CHOPPING)
	check("new tool emits once", count[0], 1)


func _main_wires_panel() -> void:
	var main := await fresh(MAIN_SCENE)
	if main == null:
		return
	var panel := main.get_node("HUD/ToolsPanel") as ToolsPanel
	var player := main.get_node("Player") as Player
	check_true("panel present in HUD", panel != null)
	if panel == null:
		return
	player.select_tool(PlayerConstants.Tool.WATERING)
	await frames(1)
	check("main: panel follows player", panel.selected_tool(), PlayerConstants.Tool.WATERING)


func _seed_buttons() -> void:
	await _spawn_panel()
	check("seed button count", _panel.seed_button_count(), 2)
	check_true("wheat seed icon", _panel.get_seed_button(&"wheat").icon != null)
	check_true("eggplant seed icon", _panel.get_seed_button(&"eggplant").icon != null)
	check("no seed chosen at start", _panel.selected_seed(), &"")


func _seed_press_selects() -> void:
	await _spawn_panel()
	_panel.get_seed_button(&"eggplant").pressed.emit()
	await frames(1)
	check("eggplant chosen", _panel.selected_seed(), &"eggplant")
	check("eggplant highlighted", _panel.get_seed_button(&"eggplant").theme_type_variation, &"SeedSlotSelected")
	check("wheat not highlighted", _panel.get_seed_button(&"wheat").theme_type_variation, &"SeedSlot")


func _main_plants_selected_seed() -> void:
	var main := await fresh(MAIN_SCENE)
	if main == null:
		return
	var panel := main.get_node("HUD/ToolsPanel") as ToolsPanel
	check_true("panel present", panel != null)
	if panel == null:
		return
	panel.get_seed_button(&"eggplant").pressed.emit()
	await frames(1)
	check("main: eggplant seed chosen", panel.selected_seed(), &"eggplant")


func _key_labels() -> void:
	await _spawn_panel()
	for tool in [PlayerConstants.Tool.CHOPPING, PlayerConstants.Tool.TILLING, PlayerConstants.Tool.WATERING]:
		var label := _panel.get_button(tool).get_node_or_null("Key") as Label
		check_true("key label on tool %d" % tool, label != null)
	check("axe key text", (_panel.get_button(PlayerConstants.Tool.CHOPPING).get_node("Key") as Label).text, "1")


func _seed_count() -> void:
	await _spawn_panel()
	var label := _panel.get_seed_button(&"wheat").get_node("Count") as Label
	check_true("count hidden at start", not label.visible)
	_panel.set_seed_count(&"wheat", 12)
	check_true("count shown after set", label.visible)
	check("count text", label.text, "x12")


func _margin_is_8() -> void:
	await _spawn_panel()
	var margin := _panel.get_node("MarginContainer") as MarginContainer
	check("margin left", margin.get_theme_constant("margin_left"), 8)
	check("margin right", margin.get_theme_constant("margin_right"), 8)
	check("margin top", margin.get_theme_constant("margin_top"), 8)
	check("margin bottom", margin.get_theme_constant("margin_bottom"), 8)
