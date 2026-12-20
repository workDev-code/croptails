## Scene test for the reusable Farm scene (scenes/farm/farm.tscn).
##
## Proves the extraction contract from the refactor task:
##   1. the scene instantiates on its own;
##   2. GrassLayer/DirtLayer are declared in the scene (editor-visible);
##   3. plots are initialised from scene declarations;
##   4. tilling paints DirtLayer;
##   5-7. plant / water / growth go through Farm's API and the one clock;
##   8. harvest works;
##   9. the debug room instances THIS scene instead of rebuilding a farm;
##  10. there is exactly one farming implementation (no duplicate logic).
extends "res://tests/lib/test_case.gd"

const FARM_SCENE := "res://scenes/farm/farm.tscn"
const ROOM_SCENE := "res://scenes/test/test_scene_crop_gameplay.tscn"
const FarmScript := preload("res://scripts/gameplay/farm.gd")
const CROP_PLOT_SCENE := "res://scenes/objects/crop_plot.tscn"
const CropPlotScript := preload("res://scripts/objects/crop_plot.gd")

## Grass cells baked into farm.tscn from the previously generated layer.
const BAKED_GRASS_CELLS := 336

var _farm: FarmScript

func run_suite() -> void:
	suite_name = "test_farm_scene"

	await _case("farm scene instantiates", _instantiates)
	await _case("grass and dirt layers are scene nodes", _layers)
	await _case("plots are declared and initialised", _plots)
	await _case("tilling paints the dirt layer", _till_paints)
	await _case("planting works through the farm API", _plant)
	await _case("watering works through the farm API", _water)
	await _case("growth system keeps ticking", _growth)
	await _case("harvest works through the farm API", _harvest)
	await _case("test room uses the real farm scene", _room_uses_farm)
	await _case("there is no duplicate farming logic", _single_logic)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()
	_farm = null
	await clear_world()


func _spawn_farm() -> bool:
	var node := await spawn_scene(FARM_SCENE)
	if node == null:
		return false
	_farm = node as FarmScript
	if _farm == null:
		_setup_error("farm.tscn root is not a Farm")
		return false
	_farm.auto_tick = false
	await frames(2)
	return true


# --- cases ------------------------------------------------------------------

func _instantiates() -> void:
	if not await _spawn_farm():
		return
	check("root script is Farm", _farm.get_script(), FarmScript)
	check("farm built a growth clock", _farm.growth != null, true)
	check("farm resolves the item db", _farm.items != null, true)
	check("farm resolves the crop db", _farm.crops != null, true)
	check("farm has no HUD", _farm.find_child("generated_hud", true, false), null)
	check("farm has no player", _farm.get_tree().get_first_node_in_group("player"), null)


func _layers() -> void:
	if not await _spawn_farm():
		return
	var grass := _farm.get_node_or_null("World/GrassLayer") as TileMapLayer
	var dirt := _farm.get_node_or_null("World/DirtLayer") as TileMapLayer
	check("World/GrassLayer exists", grass != null, true)
	check("World/DirtLayer exists", dirt != null, true)
	if grass == null or dirt == null:
		return
	check("grass layer has a tile set", grass.tile_set != null, true)
	check("dirt layer has a tile set", dirt.tile_set != null, true)
	# Terrain is declared in the .tscn, not generated at runtime: the baked cell
	# count must match exactly what the previous generator produced.
	check("grass cells are baked into the scene", grass.get_used_cells().size(), BAKED_GRASS_CELLS)
	check("dirt starts empty", dirt.get_used_cells().size(), 0)
	check("dirt draws above grass", dirt.z_index > grass.z_index, true)
	check("farm exposes the grass layer", _farm.grass_layer, grass)
	check("farm exposes the dirt layer", _farm.dirt_layer, dirt)


func _plots() -> void:
	if not await _spawn_farm():
		return
	var plots := _farm.get_plots()
	check("six plots are declared", plots.size(), 6)
	var parent := _farm.get_node_or_null("Plots")
	check("plots live under Plot node", parent != null, true)
	for plot in plots:
		check("%s is a CropPlot" % plot.name, plot is CropPlotScript, true)
		check("%s starts EMPTY" % plot.name, plot.state_name(), "EMPTY")
		check("%s has no plant" % plot.name, plot.instance, null)
		check("%s has the growth clock" % plot.name, plot.growth, _farm.growth)
		check("%s has a dirt painter" % plot.name, plot.dirt_painter.is_valid(), true)
		check("%s has a crop sprite" % plot.name, plot.get_node_or_null("CropSprite") != null, true)

		# The plotted subtree must come from one shared scene, not be pasted
		# six times: a fix to the plot has to happen in exactly one place.
		check("%s is an instance of crop_plot.tscn" % plot.name,
			plot.scene_file_path, CROP_PLOT_SCENE)
		var expected := {
			"CropSprite": 1,
			"CollisionShape2D": 1,
			"InteractableComponent": 1,
		}
		for child_name in expected:
			var count := 0
			for child in plot.get_children():
				if String(child.name) == child_name:
					count += 1
			check("%s has exactly one %s" % [plot.name, child_name], count, expected[child_name])
		var interactable: Node = plot.get_node_or_null("InteractableComponent")
		if interactable != null:
			var shapes: Array = []
			for child in interactable.get_children():
				if child is CollisionShape2D:
					shapes.append(child)
			check("%s interactable area has one shape" % plot.name, shapes.size(), 1)
			if shapes.size() == 1:
				# The shape is inherited from interactable.tscn; it is only
				# re-centred in crop_plot.tscn, never redeclared there.
				check("%s interactable shape is centred on the plot" % plot.name,
					(shapes[0] as CollisionShape2D).position, Vector2.ZERO)
				check("%s interactable shape has real geometry" % plot.name,
					(shapes[0] as CollisionShape2D).shape != null, true)
		var soil := plot.get_node_or_null("CollisionShape2D") as CollisionShape2D
		check("%s soil collision is 16x16" % plot.name,
			(soil.shape as RectangleShape2D).size, Vector2(16, 16))
	check("Plot0 keeps its accepted position", plots[0].position, Vector2(200, 136))
	check("Plot5 keeps its accepted position", plots[5].position, Vector2(232, 152))


func _till_paints() -> void:
	if not await _spawn_farm():
		return
	var plot = _farm.get_plots()[0]
	var dirt := _farm.dirt_layer
	var cell := dirt.local_to_map(plot.global_position)
	check("before tilling the cell is empty", dirt.get_cell_source_id(cell), -1)

	var tilled_signal := [0]
	_farm.plot_tilled.connect(func(_p): tilled_signal[0] += 1)

	check("till succeeds", _farm.till(plot), true)
	check("plot is TILLED", plot.state_name(), "TILLED")
	check("dirt cell is painted", dirt.get_cell_source_id(cell) != -1, true)
	check("plot_tilled fired once", tilled_signal[0], 1)
	check("tilling twice is refused", _farm.till(plot), false)
	check("no extra signal on refusal", tilled_signal[0], 1)


func _plant() -> void:
	if not await _spawn_farm():
		return
	var plot = _farm.get_plots()[0]
	check("plant refuses untilled soil", _farm.plant(plot, &"wheat"), false)

	var crops: Array = _farm.all_crops()
	check("catalog has crops", crops.size() >= 1, true)
	var planted_signal := [0]
	_farm.crop_planted.connect(func(_p, _id): planted_signal[0] += 1)

	_farm.till(plot)
	check("plant succeeds", _farm.plant(plot, &"wheat"), true)
	check("plot is SEEDED", plot.state_name(), "SEEDED")
	check("plant exists", plot.instance != null, true)
	check("plant id matches", plot.instance.crop_id, &"wheat")
	check("crop_planted fired once", planted_signal[0], 1)
	check("growth clock registered the crop", _farm.growth.crop_count(), 1)


func _water() -> void:
	if not await _spawn_farm():
		return
	var plot = _farm.get_plots()[0]
	check("water refuses an empty plot", _farm.water(plot), false)

	_farm.till(plot)
	_farm.plant(plot, &"wheat")
	var watered_signal := [0]
	_farm.crop_watered.connect(func(_p, _id): watered_signal[0] += 1)

	check("water succeeds", _farm.water(plot), true)
	check("crop is watered", plot.instance.is_watered(), true)
	check("speed is doubled", plot.instance.growth_speed(), 2.0)
	check("crop_watered fired once", watered_signal[0], 1)
	check("watering again while wet is refused", _farm.water(plot), false)


func _growth() -> void:
	if not await _spawn_farm():
		return
	var plot = _farm.get_plots()[0]
	_farm.till(plot)
	_farm.plant(plot, &"wheat")
	var instance = plot.instance
	var total: float = instance.data.total_seconds()

	_farm.tick(total * 0.5)
	await frames(1)
	check_true("half way: still growing", not instance.is_ready())
	check("plot still SEEDED", plot.state_name(), "SEEDED")
	check_true("stage advanced", instance.stage_index > 0)

	_farm.tick(total)
	await frames(1)
	check("crop is ripe", instance.is_ready(), true)
	check("plot is READY", plot.state_name(), "READY")
	check("still exactly one crop", _farm.growth.crop_count(), 1)

	# auto_tick must actually drive the clock when left on.
	_farm.auto_tick = true
	var before: float = instance.stage_elapsed + instance.total_elapsed
	await frames(3)
	check_true("auto_tick advances growth", instance.total_elapsed > before or instance.is_ready())


func _harvest() -> void:
	if not await _spawn_farm():
		return
	var plot = _farm.get_plots()[1]
	_farm.till(plot)
	_farm.plant(plot, &"wheat")
	check("harvest refuses a young crop", _farm.harvest(plot).get("ok", false), false)

	var instance = plot.instance
	var expected_item: StringName = instance.data.harvest_id
	var expected_amount: int = instance.data.yield_amount
	_farm.tick(1000.0)
	await frames(1)
	check("plot is READY", plot.state_name(), "READY")

	var harvested_signal := [0]
	_farm.crop_harvested_plot.connect(func(_p, _id, _n): harvested_signal[0] += 1)

	var result: Dictionary = _farm.harvest(plot)
	check("harvest succeeds", result.get("ok", false), true)
	check("yield item matches catalog", result.get("item_id"), expected_item)
	check("yield amount matches catalog", result.get("amount"), expected_amount)
	check("plot keeps tilled soil", plot.state_name(), "TILLED")
	check("plant removed from plot", plot.instance, null)
	check("crop left the clock", _farm.growth.crop_count(), 0)
	check("crop_harvested_plot fired once", harvested_signal[0], 1)
	check("soil stays painted after harvest",
		_farm.dirt_layer.get_cell_source_id(_farm.dirt_layer.local_to_map(plot.global_position)) != -1, true)


func _room_uses_farm() -> void:
	var room := await spawn_scene(ROOM_SCENE)
	if room == null:
		return
	await frames(3)

	var farm := room.get_node_or_null("Farm")
	check("room has a Farm child", farm != null, true)
	if farm == null:
		return
	check("Farm child is the farm.tscn instance",
		farm.scene_file_path, "res://scenes/farm/farm.tscn")
	check("Farm child uses the Farm script", farm is FarmScript, true)
	# Match by script, not by name prefix: Farm now also owns FarmBorder and
	# FarmSign children.
	var farms := room.find_children("*", "", true, false).filter(func(n): return n is FarmScript)
	check("room has exactly one Farm instance", farms.size(), 1)

	# The room must borrow the farm's clock, not create its own.
	check("room.growth is the farm clock", room.get("growth"), farm.growth)
	check("room plots are the farm plots", room.get_plots(), farm.get_plots())
	check("room has a separate Player sibling", room.get_node_or_null("Player") is Player, true)
	check("no player lives inside the farm", farm.get_node_or_null("Player"), null)
	check("room builds its HUD", room.find_child("generated_hud", true, false) != null, true)


func _single_logic() -> void:
	# Only one place may construct the growth clock: Farm.
	var farm_src := _read("res://scripts/gameplay/farm.gd")
	var room_src := _read("res://scripts/debug/crop_gameplay_room.gd")
	check("farm creates the growth system", farm_src.contains("GrowthSystemScript.new()"), true)
	check("room does not create a growth system",
		room_src.contains("GrowthSystemScript.new()"), false)
	check("room does not preload the growth system",
		room_src.contains("crop_growth_system.gd"), false)

	# Terrain must be declared, not generated: no runtime layer creation or
	# grass painting in either script.
	for pair in [["farm", farm_src], ["room", room_src]]:
		var label: String = pair[0]
		var src: String = pair[1]
		check("%s never builds a TileMapLayer" % label, src.contains("TileMapLayer.new()"), false)
		check("%s never paints grass terrain" % label, src.contains("TERRAIN_GRASS"), false)

	var farm_scene := _read("res://scenes/farm/farm.tscn")
	check("farm.tscn declares the grass layer", farm_scene.contains('name="GrassLayer"'), true)
	check("farm.tscn instances the shared plot scene",
		farm_scene.contains('path="res://scenes/objects/crop_plot.tscn"'), true)
	check("farm.tscn does not paste plot children",
		farm_scene.contains('name="CropSprite"'), false)
	check("farm.tscn does not paste InteractableComponent",
		farm_scene.contains('InteractableComponent"'), false)
	check("farm.tscn bakes grass tile data", farm_scene.contains("tile_map_data = PackedByteArray("), true)
	check("farm.tscn declares the dirt layer", farm_scene.contains('name="DirtLayer"'), true)


# --- helpers ----------------------------------------------------------------

func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		_setup_error("cannot read " + path)
		return ""
	return f.get_as_text()
