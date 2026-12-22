## Runtime owner for the farmstead flock's simple daily care and production.
##
## Stardew-style direct interaction: E on a chicken pets it, F feeds the nearest
## chicken in reach, and left-clicking an egg collects it. There is no status UI
## panel. Chicken nodes keep only identity/movement state; this node ticks the
## pure production clocks and routes care actions through one place.
class_name ChickenManager
extends Node

signal care_applied(chicken: Chicken, action: StringName, result: Dictionary)
signal egg_laid(chicken: Chicken, egg: Collectable)
signal feedback(message: String)

const Rules := preload("res://chicken/scripts/chicken_rules.gd")
const CareScript := preload("res://chicken/scripts/chicken_care_system.gd")
const ProductionSystemScript := preload("res://chicken/scripts/chicken_production_system.gd")

@export var flock_path: NodePath = ^"YSort/Farmstead/ChickenFlock"
@export var nest_path: NodePath = ^"YSort/Farmstead/Nest"
@export var player_path: NodePath = ^"YSort/Player"

var auto_tick: bool = true
var sim_time: float = 0.0
var chickens: Array[Chicken] = []
var nest: ChickenNest = null
var player: Player = null

var care_system: ChickenCareSystem = CareScript.new()
var production_system: ChickenProductionSystem = ProductionSystemScript.new()

var _clock_to_chicken: Dictionary = {}


func _ready() -> void:
	nest = _resolve_path(nest_path) as ChickenNest
	player = _resolve_path(player_path) as Player
	production_system.nest = nest
	if not production_system.egg_laid.is_connected(_on_egg_laid):
		production_system.egg_laid.connect(_on_egg_laid)
	_resolve_chickens()


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if auto_tick:
		tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if event.is_action_pressed("care_feed"):
		feed_nearest_chicken()
		get_viewport().set_input_as_handled()


## Advances the fixed production clocks. Feeding and petting never affect
## production, so there is no care or need simulation to tick here.
func tick(delta: float) -> void:
	if not _is_finite(delta) or delta <= 0.0:
		return
	sim_time += delta
	production_system.tick(delta)


func _resolve_chickens() -> void:
	chickens.clear()
	_clock_to_chicken.clear()
	var flock := _resolve_path(flock_path)
	if flock != null:
		for child in flock.get_children():
			if child is Chicken:
				_add_chicken(child as Chicken)
	if chickens.is_empty():
		# Allow the manager to work in a test scene without the Main path tree.
		for node in get_tree().get_nodes_in_group("chicken"):
			if node is Chicken and not chickens.has(node):
				_add_chicken(node as Chicken)


func _add_chicken(chicken: Chicken) -> void:
	if chicken == null or chickens.has(chicken):
		return
	chickens.append(chicken)
	production_system.attach(chicken.production)
	_clock_to_chicken[chicken.production] = chicken
	if chicken.has_signal("interacted") and not chicken.interacted.is_connected(_on_chicken_interacted):
		chicken.interacted.connect(_on_chicken_interacted.bind(chicken))


## Direct Stardew-style action: pressing E on a chicken pets it.
func _on_chicken_interacted(_who: Node2D, chicken: Chicken) -> void:
	apply_care(chicken, &"pet")


## F feeds the nearest chicken within care reach. Feeding is free and optional.
func feed_nearest_chicken() -> Dictionary:
	if player == null:
		var no_player := _fail("No player connected")
		feedback.emit(no_player["message"])
		return no_player
	var nearest: Chicken = null
	var best := Rules.CARE_REACH
	for chicken in chickens:
		if not is_instance_valid(chicken):
			continue
		var distance := chicken.global_position.distance_to(player.global_position)
		if distance <= best:
			best = distance
			nearest = chicken
	if nearest == null:
		var far := _fail("Move closer to a chicken first")
		feedback.emit(far["message"])
		return far
	return apply_care(nearest, &"feed")


## True when the chicken is close enough to the player for care.
func is_in_reach(chicken: Chicken) -> bool:
	if chicken == null or player == null:
		return false
	return chicken.global_position.distance_to(player.global_position) <= Rules.CARE_REACH


## Applies one care action to chicken. Requires the player to be in reach.
func apply_care(chicken: Chicken, action: StringName) -> Dictionary:
	if chicken == null or not chickens.has(chicken):
		var missing := _fail("No chicken nearby")
		feedback.emit(missing["message"])
		return missing
	if not is_in_reach(chicken):
		var far := _fail("Move closer to %s first" % _name_of(chicken))
		feedback.emit(far["message"])
		return far
	var result := care_system.apply(chicken.state, action)
	chicken.show_care_feedback(str(result["message"]))
	feedback.emit(str(result["message"]))
	if bool(result["ok"]):
		care_applied.emit(chicken, action, result)
	return result


## Clears daily care flags when a future day cycle resets the farm day.
func reset_daily_care() -> void:
	for chicken in chickens:
		if is_instance_valid(chicken):
			care_system.reset_daily_care(chicken.state)


func ready_count() -> int:
	return production_system.ready_count()


func blocked_ready_count() -> int:
	if nest == null or nest.has_space():
		return 0
	return ready_count()


func nest_capacity() -> int:
	return nest.capacity if nest != null else 0


func nest_egg_count() -> int:
	return nest.egg_count() if nest != null else 0


## Exported paths are authored relative to the scene root (Main); the manager
## itself is a child of that root, so try both locations.
func _resolve_path(path: NodePath) -> Node:
	var direct := get_node_or_null(path)
	if direct != null:
		return direct
	var parent := get_parent()
	return parent.get_node_or_null(path) if parent != null else null


func _on_egg_laid(clock: ChickenProduction, egg: Collectable) -> void:
	var chicken := _clock_to_chicken.get(clock) as Chicken
	if chicken != null:
		egg_laid.emit(chicken, egg)


func _fail(message: String) -> Dictionary:
	return {"ok": false, "reason": message, "message": message, "action": &""}


func _name_of(chicken: Chicken) -> String:
	if chicken == null:
		return "Chicken"
	return chicken.state.display_name if not chicken.state.display_name.is_empty() else String(chicken.name)


func _is_finite(value: float) -> bool:
	return not is_nan(value) and not is_inf(value)
