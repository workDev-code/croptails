## Reusable farm scene: owns the world layers, the plots and the one growth clock.
##
## Responsibilities (deliberately narrow):
##   - resolve the scene-declared GrassLayer/DirtLayer and Plots nodes;
##   - build ItemDB/CropDB and the single CropGrowthSystem;
##   - hand the growth system and the soil painter to every CropPlot;
##   - tick growth and sync plots;
##   - expose till/plant/water/harvest so a harness (test room, HUD, future
##     interaction layer) never reaches into plot internals.
##
## It does NOT own per-plot state: CropPlot keeps the EMPTY->TILLED->SEEDED->
## READY machine, CropInstance keeps stage/water timers, CropGrowthSystem keeps
## the clock. Farm must never depend on HUD, debug UI or a Player.
##
## Terrain is declared in farm.tscn: GrassLayer already carries the baked
## tile_map_data, DirtLayer starts empty. This script never builds terrain.
class_name Farm
extends Node2D

const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const CropDBScript := preload("res://scripts/systems/crop_db.gd")
const GrowthSystemScript := preload("res://scripts/systems/crop_growth_system.gd")
## Preloaded rather than referenced via class_name so a bare `godot --script`
## run on a fresh clone (no class cache yet) still resolves the type.
const CropPlotScript := preload("res://scripts/objects/crop_plot.gd")

## Dirt terrain id inside game_tile_set.tres terrain_set 0. Grass is baked
## into farm.tscn, so this script only ever needs the dirt id.
const TERRAIN_DIRT := 1

## Fired after a plot actually changed soil/plant state.
signal plot_tilled(plot)
signal crop_planted(plot, crop_id: StringName)
signal crop_watered(plot, crop_id: StringName)
signal crop_harvested_plot(plot, item_id: StringName, amount: int)
## Mirrors of CropGrowthSystem events, for UI/logging consumers.
signal crop_stage_changed(crop_id: StringName, from: int, to: int)
signal crop_ready(crop_id: StringName)
signal crop_harvested(crop_id: StringName, item_id: StringName, amount: int)

## The one growth clock for this farm. Never create a second one.
var growth = null
var items = null
var crops = null

## The single shared layer that draws tilled soil for every plot.
var dirt_layer: TileMapLayer = null
var grass_layer: TileMapLayer = null

## Turned off by tests so growth can be stepped deterministically. Gameplay
## leaves it true; the plot never ticks growth itself either way.
var auto_tick := true

## Per-instance switches so a world scene (Main) can turn the farm's baked
## grass off or move its dirt layer without duplicating Farm's child nodes.
## Defaults keep a standalone farm.tscn unchanged.
@export var grass_layer_enabled := true
@export var dirt_layer_z_index := 1


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	grass_layer = _find_layer("GrassLayer")
	dirt_layer = _find_layer("DirtLayer")
	if grass_layer != null:
		grass_layer.enabled = grass_layer_enabled
	if dirt_layer != null:
		dirt_layer.z_index = dirt_layer_z_index

	items = ItemDBScript.new()
	items.load_default_catalog()
	crops = CropDBScript.new()
	crops.load_default_catalog(items)

	growth = GrowthSystemScript.new()
	growth.stage_changed.connect(_on_stage_changed)
	growth.crop_ready.connect(_on_crop_ready)
	growth.crop_harvested.connect(_on_crop_harvested)

	for plot in get_plots():
		plot.setup(growth)
		plot.set_dirt_painter(_paint_soil)

	# A plot saved as already tilled must show soil on load.
	for plot in get_plots():
		_paint_soil(plot, plot.is_tilled())


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or growth == null:
		return
	if auto_tick:
		growth.tick(delta)
	# Plots follow the growth signals every frame so their state cannot lag.
	for plot in get_plots():
		plot.sync_from_instance()


# --- public API -------------------------------------------------------------

## Every CropPlot under Plots, in scene order.
func get_plots() -> Array:
	var found: Array = []
	var root := get_node_or_null("Plots")
	if root == null:
		root = self
	for child in root.get_children():
		if child is CropPlotScript:
			found.append(child)
	return found


## Look up exactly one cell ahead in the farm's own grid, even when moved.
func get_plot_ahead(world_position: Vector2, direction: Vector2i) -> CropPlot:
	if dirt_layer == null:
		return null
	var aimed := _soil_cell(world_position) + direction
	for plot: CropPlot in get_plots():
		if _soil_cell(plot.global_position) == aimed:
			return plot
	return null


## Hoe the plot. Returns true only when the soil actually changed.
func till(plot) -> bool:
	if plot == null:
		return false
	var changed: bool = plot.till()
	if changed:
		plot_tilled.emit(plot)
	return changed


## Sow `crop_id` into a tilled plot. Returns false for unknown/unplantable crops
## or when the plot refuses (not tilled, already occupied).
func plant(plot, crop_id: StringName) -> bool:
	if plot == null or crops == null:
		return false
	var data = crops.get_crop_data(crop_id)
	if data == null or not data.is_plantable():
		return false
	var planted: bool = plot.plant_seed(data)
	if planted:
		crop_planted.emit(plot, crop_id)
	return planted


## Water the plant in `plot`. Returns false when there is nothing to water.
func water(plot) -> bool:
	if plot == null:
		return false
	var watered: bool = plot.water()
	if watered:
		crop_watered.emit(plot, plot.instance.crop_id)
	return watered


## Harvest a ripe plot. Returns CropPlot's result dictionary; the yield is
## reported, never banked (Inventory integration is out of scope).
func harvest(plot) -> Dictionary:
	if plot == null:
		return {"ok": false, "reason": "no_plot"}
	var result: Dictionary = plot.harvest()
	if result.get("ok", false):
		crop_harvested_plot.emit(plot, result.item_id, result.amount)
	return result


func has_crop(crop_id: StringName) -> bool:
	return crops != null and crops.has_crop(crop_id)


func get_crop_data(crop_id: StringName):
	return crops.get_crop_data(crop_id) if crops != null else null


func all_crops() -> Array:
	return crops.get_all_crops() if crops != null else []


## Step the shared clock explicitly. `auto_tick` must be off (tests do this).
func tick(delta: float) -> void:
	if growth != null:
		growth.tick(delta)


# --- terrain ----------------------------------------------------------------

func _find_layer(layer_name: String) -> TileMapLayer:
	# Target structure is Farm/World/<Layer>; the direct-child form keeps older
	# scenes that placed the layers at the farm root working.
	var layer := get_node_or_null("World/" + layer_name) as TileMapLayer
	if layer == null:
		layer = get_node_or_null(layer_name) as TileMapLayer
	return layer


func _soil_cell(world_position: Vector2) -> Vector2i:
	return dirt_layer.local_to_map(dirt_layer.to_local(world_position))


## Soil painter handed to every plot. Called on every plot state change.
func _paint_soil(plot, is_tilled: bool) -> void:
	if dirt_layer == null:
		return
	var cell: Vector2i = _soil_cell(plot.global_position)
	if is_tilled:
		dirt_layer.set_cells_terrain_connect([cell], 0, TERRAIN_DIRT)
	elif dirt_layer.get_cell_source_id(cell) != -1:
		# Untilled: clear the cell so grass shows through again.
		dirt_layer.erase_cell(cell)
		_reconnect_dirt()


## Removing a cell from a terrain patch leaves a hole; re-running the connect
## over the remaining cells makes the autotile redraw its neighbours' corners.
func _reconnect_dirt() -> void:
	var cells := dirt_layer.get_used_cells()
	if cells.is_empty():
		return
	dirt_layer.set_cells_terrain_connect(cells, 0, TERRAIN_DIRT)


# --- growth signal forwarding ----------------------------------------------

func _on_stage_changed(crop_id: StringName, from: int, to: int) -> void:
	for plot in get_plots():
		if plot.instance != null and plot.instance.crop_id == crop_id:
			plot.sync_from_instance()
	crop_stage_changed.emit(crop_id, from, to)


func _on_crop_ready(crop_id: StringName) -> void:
	crop_ready.emit(crop_id)


func _on_crop_harvested(crop_id: StringName, item_id: StringName, amount: int) -> void:
	crop_harvested.emit(crop_id, item_id, amount)
