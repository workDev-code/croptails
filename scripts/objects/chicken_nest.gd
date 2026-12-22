## A nest that holds collectable eggs.
##
## The nest is intentionally only a place and a capacity. It does not decide when
## a chicken lays; a future production/coop controller calls lay_egg() when its
## clock is ready. Eggs reuse Collectable, Interactable and Player.inventory.
class_name ChickenNest
extends Node2D

## Emitted after an egg pick-up node has been added under the nest.
signal egg_laid(egg: CollectableScript)

const CollectableScript := preload("res://scripts/objects/collectable.gd")
const ItemDataScript := preload("res://scripts/systems/item_data.gd")
const DEFAULT_EGG_SCENE := preload("res://scenes/objects/collectable.tscn")
const DEFAULT_EGG_ITEM := preload("res://resources/items/egg.tres")

@onready var mouse_prompt: Sprite2D = get_node_or_null("MousePrompt") as Sprite2D

## Pick-up scene to instantiate. Defaults to the shared Collectable scene.
@export var egg_scene: PackedScene = DEFAULT_EGG_SCENE
## Item placed in the pick-up. Defaults to the existing egg.tres resource.
@export var egg_item: ItemDataScript = DEFAULT_EGG_ITEM
## How many uncollected eggs the nest can hold.
@export_range(1, 12, 1) var capacity: int = 3
## Radius around the nest centre where eggs are placed.
@export var egg_spread: float = 4.0

var _serial := 0


## Number of eggs still waiting in the nest.
func egg_count() -> int:
	var count := 0
	for child in get_children():
		if child is CollectableScript and not child.is_queued_for_deletion():
			count += 1
	return count


func has_space() -> bool:
	return egg_count() < capacity


## Current eggs, oldest first. Handy for a future collection/status UI.
func get_eggs() -> Array[CollectableScript]:
	var eggs: Array[CollectableScript] = []
	for child in get_children():
		if child is CollectableScript and not child.is_queued_for_deletion():
			eggs.append(child)
	return eggs


## Instantiates one collectable egg under the nest. Returns null when the nest
## is full, the amount is invalid, or the configured item/scene is unusable.
func lay_egg(amount: int = 1) -> CollectableScript:
	if amount <= 0 or not has_space() or egg_scene == null:
		return null
	if egg_item == null or not egg_item.is_valid():
		return null

	var egg := egg_scene.instantiate() as CollectableScript
	if egg == null:
		push_warning("ChickenNest: egg_scene did not instantiate a Collectable")
		return null

	var index := egg_count()
	egg.name = "Egg%d" % (_serial + 1)
	egg.item = egg_item
	egg.amount = mini(amount, 999)
	egg.mouse_pickup_only = true
	egg.position = _egg_offset(index)
	_serial += 1
	add_child(egg)
	egg_laid.emit(egg)
	return egg


func _process(_delta: float) -> void:
	if mouse_prompt == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var reachable := false
	if player != null:
		for egg in get_eggs():
			if egg.can_mouse_collect(player):
				reachable = true
				break
	mouse_prompt.visible = reachable


func _egg_offset(index: int) -> Vector2:
	if capacity <= 1 or egg_spread <= 0.0:
		return Vector2.ZERO
	var angle := TAU * float(index) / float(capacity)
	return Vector2.RIGHT.rotated(angle) * egg_spread
