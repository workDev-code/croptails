## One tilled plot of soil and whatever is growing in it.
##
## Ownership split, deliberately strict:
##   - CropPlot owns the SOIL: is it tilled, is a seed in it, is it occupied.
##   - CropInstance owns the PLANT: stage, timers, water budget.
##   - CropGrowthSystem owns the CLOCK. This plot has no timer of its own and
##     never calls instance.advance() - everything goes through the shared
##     system, so there is exactly one growth clock in the game.
##
## State machine: EMPTY -> TILLED -> SEEDED -> READY -> (harvest) EMPTY.
## SEEDED covers both "growing" and "ripe"; `is_ready()` reports the latter, so
## a screen can show growth without adding another state.
class_name CropPlot
extends Area2D

enum State { EMPTY, TILLED, SEEDED, READY }

## Tile size used to decide which plot is "the one in front". The farm grid in
## the test scene is aligned to this, so a plot is a target when it sits in the
## cell directly ahead of the player.
const TILE := 16.0
## Tolerance around that cell centre, so being slightly off-grid still works.
const FRONT_TOLERANCE := 9.0
## Fallback for the E-interaction path, which only knows "close enough".
const INTERACT_RADIUS := 26.0

signal state_changed(plot, from: State, to: State)
signal crop_planted(plot, crop_id: StringName)
signal crop_watered(plot, crop_id: StringName)
signal crop_harvested(plot, item_id: StringName, amount: int)

## Set by the scene controller once, before the plot is used.
var growth: CropGrowthSystem = null

var state: State = State.EMPTY
## The plant in this plot. Null only while EMPTY/TILLED.
var instance = null

## Called with (plot, is_tilled) whenever the soil should change. The scene
## controller connects this to its shared DirtLayer. A null painter is allowed
## and means "no visuals" (headless tests), so the state machine still works.
var dirt_painter: Callable = Callable()

var _crop_sprite: Sprite2D
var _interactable: Area2D


func _ready() -> void:
	_crop_sprite = get_node_or_null("CropSprite") as Sprite2D
	_interactable = get_node_or_null("InteractableComponent") as Area2D
	if _interactable != null and not _interactable.interacted.is_connected(_on_interacted):
		_interactable.interacted.connect(_on_interacted)
	_apply_visuals()


## Wires the shared clock and the soil painter. Either may be set later, but
## both must be in place before till() for visuals to appear.
func set_dirt_painter(painter: Callable) -> void:
	dirt_painter = painter
	_apply_visuals()


## Wires the shared clock. Must be called before till().
func setup(growth_system: CropGrowthSystem) -> void:
	growth = growth_system


# --- queries ----------------------------------------------------------------

func is_tilled() -> bool:
	return state != State.EMPTY


func is_occupied() -> bool:
	return state == State.SEEDED or state == State.READY


func is_ready() -> bool:
	return state == State.READY and instance != null and instance.is_ready()


func is_watered() -> bool:
	return instance != null and instance.is_watered()


## Mirrors the state machine for tests and UI.
func state_name() -> String:
	return ["EMPTY", "TILLED", "SEEDED", "READY"][int(state)]


# --- actions ----------------------------------------------------------------

## Hoe. Only grass (EMPTY) can be tilled; tilling an occupied plot is refused so
## a stray swing cannot destroy a crop.
func till() -> bool:
	if state != State.EMPTY:
		return false
	_set_state(State.TILLED)
	_apply_visuals()
	return true


## Seeds the plot. Requires: tilled, empty of plants, real growth system, and a
## plantable CropData. Returns false with no side effects otherwise.
func plant_seed(crop_data: CropData) -> bool:
	if state != State.TILLED:
		return false
	if crop_data == null or not crop_data.is_plantable():
		return false
	if growth == null:
		push_warning("CropPlot: no growth system assigned")
		return false

	var new_instance = growth.plant(crop_data)
	if new_instance == null:
		return false

	instance = new_instance
	_set_state(State.SEEDED)
	crop_planted.emit(self, crop_data.id)
	_apply_visuals()
	return true


## Watering can on a plot with a living, not-yet-ripe crop.
func water() -> bool:
	if instance == null or instance.is_ready():
		return false
	if not instance.water():
		return false
	crop_watered.emit(self, instance.crop_id)
	return true


## Harvest, but only when ripe. The yield is reported, never banked: Inventory
## integration is out of scope here.
func harvest() -> Dictionary:
	if not is_ready():
		return {"ok": false, "reason": "not_ready"}

	var result: Dictionary = growth.harvest(_index_of_instance())
	if not result.ok:
		return result

	instance = null
	_set_state(State.TILLED)   # tilled soil stays tilled after a harvest
	crop_harvested.emit(self, result.item_id, result.amount)
	_apply_visuals()
	return result


## Called every frame by the scene controller with the growth system's events.
## The plot listens instead of polling so its state cannot lag a signal by a
## frame.
func sync_from_instance() -> void:
	if instance == null:
		return
	if state == State.SEEDED and instance.is_ready():
		_set_state(State.READY)
	_apply_visuals()


## True when `player` is standing close enough to act on this plot.
func is_in_reach_of(player: Node2D) -> bool:
	if player == null:
		return false
	return global_position.distance_to(player.global_position) <= INTERACT_RADIUS


## True when this plot is the cell directly ahead of the player.
##
## Compares plot centres rather than raw distance: "in front" must mean the
## aimed cell, not "the nearest thing that happens to be close". A plot behind
## the player is therefore never a target, even when it is nearer than the cell
## in front.
func is_in_front_of(player: Player) -> bool:
	if player == null:
		return false
	var facing := _facing_vector(player.facing)
	var origin := _snap_to_grid(player.global_position)
	var aimed := origin + facing * TILE
	return absf(global_position.x - aimed.x) <= FRONT_TOLERANCE \
		and absf(global_position.y - aimed.y) <= FRONT_TOLERANCE


## Used by the Player's own E handler, which asks the Interactable group and
## calls interact() without knowing anything about plots.
func interact(_player: Node2D) -> void:
	# The controller listens to this signal and decides what E means right now
	# (seed vs harvest), because that depends on the selected seed and tools.
	pass


# --- internals --------------------------------------------------------------

func _on_interacted(_player: Node2D) -> void:
	pass


func _index_of_instance() -> int:
	if growth == null or instance == null:
		return -1
	var all: Array = growth.get_instances()
	for i in all.size():
		if all[i] == instance:
			return i
	return -1


func _set_state(next: State) -> void:
	if next == state:
		return
	var from := state
	state = next
	state_changed.emit(self, from, next)


func _apply_visuals() -> void:
	# Soil is drawn by the farm's shared DirtLayer, not by this node: one layer
	# for every plot is what keeps "add 50 plots" from meaning "50 layers".
	if dirt_painter.is_valid():
		dirt_painter.call(self, is_tilled())

	if _crop_sprite == null:
		return
	if instance == null:
		_crop_sprite.visible = false
		return
	_crop_sprite.visible = true
	_crop_sprite.texture = instance.current_stage_texture()
	# Ripe crops get a small lift so they read as harvestable on the map.
	_crop_sprite.position = Vector2(0, -2 if is_ready() else 0)


## Centres a position on its tile. Plots are placed on the same grid.
static func _snap_to_grid(position: Vector2) -> Vector2:
	return Vector2(
		floorf(position.x / TILE) * TILE + TILE * 0.5,
		floorf(position.y / TILE) * TILE + TILE * 0.5,
	)


static func _facing_vector(facing: PlayerConstants.Facing) -> Vector2:
	match facing:
		PlayerConstants.Facing.FRONT:
			return Vector2.DOWN
		PlayerConstants.Facing.BACK:
			return Vector2.UP
		PlayerConstants.Facing.LEFT:
			return Vector2.LEFT
		PlayerConstants.Facing.RIGHT:
			return Vector2.RIGHT
	return Vector2.DOWN
