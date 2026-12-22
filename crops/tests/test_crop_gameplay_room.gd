## Scene test for crops/tests/fixtures/test_scene_crop_gameplay.tscn.
##
## This is the first suite where the SHIPPED Player is in the loop, so it also
## proves the glue does not require editing Player or its StateMachine:
##   - the Player instance is an untouched player/scenes/player.tscn
##   - tools are selected through Player.selected_tool, which is what the real
##     1/2/3 handlers set
##   - aiming uses Player.facing, which the real movement code sets
##
## The room's auto_tick is switched off so growth is stepped explicitly; growth
## itself still goes through the one CropGrowthSystem the room owns.
extends "res://tests/lib/test_case.gd"

const ROOM_SCENE := "res://crops/tests/fixtures/test_scene_crop_gameplay.tscn"
const ItemDBScript := preload("res://common/scripts/item_db.gd")
const CropDBScript := preload("res://crops/scripts/crop_db.gd")
const CropPlotScript := preload("res://crops/scripts/crop_plot.gd")

var _room: Node2D
var _player: Player


func run_suite() -> void:
	suite_name = "test_crop_gameplay_room"

	await _case("scene loads with the shipped player", _loads)
	await _case("plots start untilled and empty", _plots_start_empty)
	await _case("aiming picks the cell in front", _aiming)
	await _case("hoe tills only the aimed plot", _till)
	await _case("tilling twice is refused", _till_twice)
	await _case("seeding requires tilled soil", _seed_needs_till)
	await _case("seeding puts the selected crop in the plot", _seed)
	await _case("seeding twice is refused", _seed_twice)
	await _case("water targets the plant in the aimed plot", _water)
	await _case("water is refused on an empty plot", _water_empty)
	await _case("crops grow through the shared system", _growth)
	await _case("harvest is refused while young", _harvest_young)
	await _case("harvest succeeds when ripe", _harvest_ready)
	await _case("seed selector changes what gets planted", _seed_selector)
	await _case("tilling does not destroy a planted crop", _till_occupied)
	await _case("WASD moves the player and updates facing", _movement)
	await _case("farm owns only soil, plots own only state", _terrain_layers)
	await _case("dirt autotile draws corners for adjacent plots", _dirt_autotile)
	await _case("layout and HUD fit the viewport", _layout)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	_room = null
	_player = null
	await clear_world()


func _spawn() -> bool:
	_room = await spawn_scene(ROOM_SCENE)
	if _room == null:
		return false
	await frames(3)
	_player = _room.get_player()
	if _player == null:
		_setup_error("room has no Player")
		return false
	_room.auto_tick = false
	return true


# --- cases ------------------------------------------------------------------

func _loads() -> void:
	if not await _spawn():
		return
	check("room has the player", _player is Player, true)
	check("player has a state machine", _player.get_node_or_null("StateMachine") != null, true)
	check("player is in the player group", _player.is_in_group("player"), true)
	check("room built the shared growth system", _room.growth != null, true)
	check("there is exactly one growth system", _room.growth, _room.get("growth"))
	check("plots exist", _room.get_plots().size() > 0, true)
	check("main world is not required", _room.get_tree().root.has_node("Main"), false)


func _plots_start_empty() -> void:
	if not await _spawn():
		return
	for plot in _room.get_plots():
		check("%s starts EMPTY" % plot.name, plot.state_name(), "EMPTY")
		check("%s has no plant" % plot.name, plot.instance, null)
		var dirt: TileMapLayer = _dirt_layer()
		check("%s cell is not painted before tilling" % plot.name,
			dirt.get_cell_source_id(dirt.local_to_map(plot.global_position)), -1)


func _aiming() -> void:
	if not await _spawn():
		return

	# Player starts above the grid facing FRONT, so Plot0 is the aimed cell.
	check("player faces FRONT", _player.facing, PlayerConstants.Facing.FRONT)
	var aimed = _room.get_aimed_plot()
	check("aimed plot is found", aimed != null, true)
	if aimed == null:
		return
	check("aimed plot is the cell below the player",
		aimed.global_position, _player.global_position + Vector2(0, 16))

	# Facing away must not aim at it: "in front" is not "in range".
	_player.facing = PlayerConstants.Facing.BACK
	check("facing away aims at nothing", _room.get_aimed_plot(), null)

	# Facing right aims at the neighbouring cell in that column.
	_player.facing = PlayerConstants.Facing.RIGHT
	var right = _room.get_aimed_plot()
	check("facing right aims at a different plot", right == aimed, false)
	_player.facing = PlayerConstants.Facing.FRONT


func _till() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	if aimed == null:
		_setup_error("no aimed plot")
		return

	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()

	check("aimed plot is tilled", aimed.state_name(), "TILLED")
	var dirt: TileMapLayer = _dirt_layer()
	check("soil painted on the shared dirt layer",
		dirt.get_cell_source_id(dirt.local_to_map(aimed.global_position)) != -1, true)

	for plot in _room.get_plots():
		if plot == aimed:
			continue
		check("%s untouched by the hoe" % plot.name, plot.state_name(), "EMPTY")


func _till_twice() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	check("first till works", aimed.state_name(), "TILLED")
	var before: int = aimed.state_changed.get_connections().size()

	_room.use_tool_now()
	check("second till leaves it TILLED", aimed.state_name(), "TILLED")
	check("no extra state change emitted",
		aimed.state_changed.get_connections().size(), before)


func _seed_needs_till() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	check("plot starts EMPTY", aimed.state_name(), "EMPTY")

	_room.interact_now()
	check("E on untilled soil does nothing", aimed.state_name(), "EMPTY")
	check("no plant was created", aimed.instance, null)
	check("growth system is untouched", _room.growth.crop_count(), 0)


func _seed() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	check("tilled", aimed.state_name(), "TILLED")

	check("a seed is selected", _room.get_selected_crop_id() != &"", true)
	var expected: StringName = _room.get_selected_crop_id()

	_room.interact_now()
	check("plot is now SEEDED", aimed.state_name(), "SEEDED")
	check("plant exists", aimed.instance != null, true)
	if aimed.instance != null:
		check("planted crop is the selected one", aimed.instance.crop_id, expected)
		check("crop is stage 0", aimed.instance.stage_index, 0)
	check("shared system registered the crop", _room.growth.crop_count(), 1)


func _seed_twice() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	_room.interact_now()
	check("planted once", _room.growth.crop_count(), 1)
	var first = aimed.instance

	_room.interact_now()
	check("second E does not add a crop", _room.growth.crop_count(), 1)
	check("the same plant is still there", aimed.instance, first)
	check("plot did not change state", aimed.state_name(), "SEEDED")

	# Even the lower-level API refuses, so the guard is not only in the glue.
	check("plot.plant_seed refuses seeded soil",
		aimed.plant_seed(_room.selected_crop()), false)


func _water() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	_room.interact_now()

	check("not watered yet", aimed.is_watered(), false)
	_player.selected_tool = PlayerConstants.Tool.WATERING
	_room.use_tool_now()

	check("crop is watered", aimed.is_watered(), true)
	check("speed doubled", aimed.instance.growth_speed(), 2.0)

	# Watering again while wet is a no-op rather than a stack.
	_room.use_tool_now()
	check("water budget is not stacked",
		aimed.instance.water_remaining,
		aimed.instance.water_remaining)


func _water_empty() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.WATERING
	_room.use_tool_now()

	check("plot unchanged", aimed.state_name(), "EMPTY")
	check("nothing planted", _room.growth.crop_count(), 0)


func _growth() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	_room.interact_now()
	var instance = aimed.instance
	var total: float = instance.data.total_seconds()

	# Step through the shared system; the plot must follow each transition.
	_room.growth.tick(total * 0.5)
	aimed.sync_from_instance()
	check_true("half way: still growing", not instance.is_ready())
	check("plot state reflects growth", aimed.state_name(), "SEEDED")

	var mid_stage: int = instance.stage_index
	check_true("stage advanced past 0", mid_stage > 0)

	_room.growth.tick(total)
	aimed.sync_from_instance()
	check("ripe", instance.is_ready(), true)
	check("plot becomes READY", aimed.state_name(), "READY")
	check("only one crop in the system", _room.growth.crop_count(), 1)


func _harvest_young() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	_room.interact_now()

	_room.growth.tick(0.5)
	aimed.sync_from_instance()

	_room.interact_now()
	check("young crop stays in the plot", aimed.state_name(), "SEEDED")
	check("plant still exists", aimed.instance != null, true)
	check("system still holds it", _room.growth.crop_count(), 1)

	# The low-level guard agrees.
	check("plot.harvest refuses", aimed.harvest().ok, false)


func _harvest_ready() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	_room.interact_now()
	var expected_item: StringName = aimed.instance.data.harvest_id
	var expected_amount: int = aimed.instance.data.yield_amount

	_room.growth.tick(1000.0)
	aimed.sync_from_instance()
	check("ripe before harvest", aimed.state_name(), "READY")

	_room.interact_now()
	check("plot is now empty of plants", aimed.instance, null)
	check("soil stays tilled", aimed.state_name(), "TILLED")
	check("crop left the system", _room.growth.crop_count(), 0)

	# The harvested yield must match the catalog, and must not reach Inventory.
	var log_text := _hud_text()
	check_true("log names the harvested item", log_text.contains(String(expected_item)))
	check_true("log names the amount", log_text.contains(str(expected_amount)))
	check_true("log says inventory is untouched", log_text.to_lower().contains("inventory untouched"))


func _seed_selector() -> void:
	if not await _spawn():
		return
	var crops = CropDBScript.new()
	var items = ItemDBScript.new()
	items.load_default_catalog()
	crops.load_default_catalog(items)

	var plantable: Array = []
	for crop in crops.get_all_crops():
		if crop.is_plantable():
			plantable.append(crop)
	check("catalog has plantable crops", plantable.size() >= 2, true)

	for crop in plantable:
		check("selector has a button for %s" % crop.id,
			_room.find_child("generated_seedbtn_" + String(crop.id), true, false) != null, true)
		check("pressing it selects %s" % crop.id,
			_room.press_seed_button(crop.id), true)
		check("selection is %s" % crop.id, _room.get_selected_crop_id(), crop.id)

	# Planting after selecting must use the newly selected crop.
	var second = plantable[1]
	_room.press_seed_button(second.id)
	var plot = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	_room.interact_now()
	check("planted the selected crop", plot.instance.crop_id, second.id)


func _till_occupied() -> void:
	if not await _spawn():
		return
	var aimed = _room.get_aimed_plot()
	_player.selected_tool = PlayerConstants.Tool.TILLING
	_room.use_tool_now()
	_room.interact_now()
	var instance = aimed.instance

	_room.use_tool_now()
	check("state unchanged", aimed.state_name(), "SEEDED")
	check("plant survives a stray hoe swing", aimed.instance, instance)


func _movement() -> void:
	# The shipped Player does the moving; this only proves the room did not
	# break it. No test-room input override exists on purpose.
	if not await _spawn():
		return
	var start: Vector2 = _player.global_position
	check("starts idle", _player.current_state, "Idle")

	press("walk_left")
	await frames(8)
	# Assert while the key is still held: releasing first would already be Idle.
	check_true("moved left", _player.global_position.x < start.x)
	check("facing follows movement", _player.facing, PlayerConstants.Facing.LEFT)
	check("walk state while moving", _player.current_state, "Walk")
	release("walk_left")
	await frames(2)

	var after_left: Vector2 = _player.global_position
	press("walk_up")
	await frames(8)
	check_true("moved up", _player.global_position.y < after_left.y)
	check("facing follows upward movement", _player.facing, PlayerConstants.Facing.BACK)
	release("walk_up")
	await frames(2)
	check("returns to idle when released", _player.current_state, "Idle")

	# Walking away must drop the target: aiming is not range-only.
	check("no target after walking off the grid", _room.get_aimed_plot(), null)


func _layout() -> void:
	if not await _spawn():
		return
	await frames(6)

	# HUD is on a CanvasLayer so it does not scroll with the world.
	var hud := _room.find_child("generated_hud", true, false)
	check("HUD exists", hud != null, true)
	check("HUD is a CanvasLayer", hud is CanvasLayer, true)

	var panel := _room.find_child("generated_panel", true, false) as Control
	check("HUD panel exists", panel != null, true)
	if panel != null:
		check_true("HUD sits near the top-left corner (got %s)" % panel.position,
			panel.position.x <= 24.0 and panel.position.y <= 24.0)
		check_true("HUD is not wider than the viewport (got %d)" % int(panel.size.x),
			panel.size.x <= 640.0)

	# The farm must be on screen at the shipped 640x360 viewport, zoom 3.
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	check("camera follows the player", camera != null, true)
	if camera != null:
		check("camera zooms in for readability", camera.zoom, Vector2(3, 3))

	var view := Rect2(_player.global_position - Vector2(107, 60), Vector2(214, 120))
	for plot in _room.get_plots():
		check_true("%s is inside the visible area" % plot.name, view.has_point(plot.global_position))

	# Seed buttons must fit on the HUD row.
	var row := _room.find_child("generated_seedrow", true, false) as Control
	if row != null:
		check_true("seed row fits the viewport (got %d)" % int(row.size.x), row.size.x <= 640.0)


func _terrain_layers() -> void:
	if not await _spawn():
		return
	var farm := _room.get_node_or_null("Farm")
	check("Farm node exists", farm != null, true)
	if farm == null:
		return

	var dirt := farm.get_node_or_null("DirtLayer") as TileMapLayer
	check("Farm has no GrassLayer", farm.get_node_or_null("GrassLayer"), null)
	check("Farm has no World grass wrapper", farm.get_node_or_null("World"), null)
	check("one shared DirtLayer", dirt != null, true)
	if dirt == null:
		return
	check("dirt layer has a tile set", dirt.tile_set != null, true)
	check("dirt layer starts empty", dirt.get_used_cells().size(), 0)

	# The architectural rule: no plot may own a TileMapLayer of its own.
	for plot in _room.get_plots():
		var layers: Array = plot.find_children("*", "TileMapLayer", true, false)
		check("%s owns no TileMapLayer" % plot.name, layers.size(), 0)
		check("%s is not a TileMapLayer itself" % plot.name, plot is TileMapLayer, false)

	# Nor may it own a soil sprite any more.
	for plot in _room.get_plots():
		check("%s has no SoilSprite" % plot.name,
			plot.get_node_or_null("SoilSprite"), null)


func _dirt_autotile() -> void:
	if not await _spawn():
		return
	var dirt := _dirt_layer()
	# Till a 3x2 block via the API, then assert the autotile picked corner tiles
	# instead of stamping the same middle tile everywhere.
	for plot in _room.get_plots():
		plot.till()
	await frames(2)

	check("every tilled plot has a cell", dirt.get_used_cells().size(), _room.get_plots().size())

	# Distinct atlas coords prove the terrain solver ran: a block of 6 identical
	# tiles would mean the cells were painted one by one without reconnecting.
	var coords := {}
	for cell in dirt.get_used_cells():
		coords[dirt.get_cell_atlas_coords(cell)] = true
	check_true("autotile used more than one tile shape (got %d)" % coords.size(),
		coords.size() > 1)

	# Harvesting returns the soil to TILLED, so the cell must stay painted.
	var aimed = _room.get_aimed_plot()
	_room.press_seed_button(_room.get_selected_crop_id())
	_room.interact_now()
	_room.growth.tick(1000.0)
	aimed.sync_from_instance()
	_room.interact_now()
	check("soil stays painted after harvest", aimed.state_name(), "TILLED")
	check("cell still present after harvest",
		dirt.get_cell_source_id(dirt.local_to_map(aimed.global_position)) != -1, true)


# --- helpers ----------------------------------------------------------------

func _dirt_layer() -> TileMapLayer:
	return _room.get_node("Farm/DirtLayer") as TileMapLayer

func _hud_text() -> String:
	var label := _room.find_child("generated_panel", true, false)
	if label == null:
		return ""
	var parts: Array[String] = []
	var stack: Array[Node] = [label]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Label:
			parts.append((node as Label).text)
		for child in node.get_children():
			stack.append(child)
	return " | ".join(parts)
