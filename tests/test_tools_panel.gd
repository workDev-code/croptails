## Tools panel: hotbar slots, icons from ItemDB, selection follows the player,
## and the look comes from the shared theme resource.
extends "res://tests/lib/test_case.gd"

const PANEL_SCENE := "res://scenes/ui/tools_panel.tscn"
const THEME_PATH := "res://resources/ui/game_theme.tres"
const MAIN_SCENE := "res://scenes/world/main.tscn"

var _panel: ToolsPanel
var _player: Player


func run_suite() -> void:
	suite_name = "test_tools_panel"

	await _case("three slots, one per tool", _three_slots)
	await _case("slot icons come from ItemDB", _icons_from_db)
	await _case("theme resource loads and defines both variations", _theme_defined)
	await _case("selected slot uses ToolSlotSelected", _selected_variation)
	await _case("key 1 / 2 / 3 moves the highlight", _keys_move_highlight)
	await _case("re-selecting the same tool emits nothing", _no_duplicate_signal)
	await _case("main scene wires the panel to the player", _main_wires_panel)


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


func _three_slots() -> void:
	await _spawn_panel()
	check("slot count", _panel.slot_count(), 3)
	check_true("slot 1 exists", _panel.get_node_or_null("Row/Slot1") != null)
	check_true("slot 3 exists", _panel.get_node_or_null("Row/Slot3") != null)


func _icons_from_db() -> void:
	await _spawn_panel()
	for i in 3:
		var icon := _panel.get_node("Row/Slot%d/Icon" % (i + 1)) as TextureRect
		check_true("slot %d has an icon" % (i + 1), icon.texture != null)


func _theme_defined() -> void:
	var theme := load(THEME_PATH) as Theme
	check_true("theme loads", theme != null)
	if theme == null:
		return
	check_true("ToolSlot variation", theme.get_stylebox("panel", "ToolSlot") is StyleBoxFlat)
	check_true("ToolSlotSelected variation", theme.get_stylebox("panel", "ToolSlotSelected") is StyleBoxFlat)


func _selected_variation() -> void:
	await _spawn_panel()
	var slot := _panel.get_node("Row/Slot2") as PanelContainer
	check("tilling slot selected at start", slot.theme_type_variation, &"ToolSlotSelected")
	check("other slot is normal", (_panel.get_node("Row/Slot1") as PanelContainer).theme_type_variation, &"ToolSlot")


func _keys_move_highlight() -> void:
	await _spawn_panel()
	var slot1 := _panel.get_node("Row/Slot1") as PanelContainer
	var slot3 := _panel.get_node("Row/Slot3") as PanelContainer
	_player._select_tool(PlayerConstants.Tool.CHOPPING)
	await frames(1)
	check("chopping highlighted", slot1.theme_type_variation, &"ToolSlotSelected")
	_player._select_tool(PlayerConstants.Tool.WATERING)
	await frames(1)
	check("watering highlighted", slot3.theme_type_variation, &"ToolSlotSelected")
	check("previous slot cleared", (_panel.get_node("Row/Slot1") as PanelContainer).theme_type_variation, &"ToolSlot")


func _no_duplicate_signal() -> void:
	await _spawn_panel()
	var count := [0]
	_player.tool_changed.connect(func(_t): count[0] += 1)
	_player._select_tool(PlayerConstants.Tool.TILLING)
	check("same tool emits nothing", count[0], 0)
	_player._select_tool(PlayerConstants.Tool.CHOPPING)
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
	player._select_tool(PlayerConstants.Tool.WATERING)
	await frames(1)
	check("main: panel follows player", panel.selected_tool(), PlayerConstants.Tool.WATERING)
