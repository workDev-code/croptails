## Registry of item definitions, looked up by id.
##
## Inventory answers "how many"; this answers "what is it". They share ids and
## nothing else, so ItemDB must never grow inventory logic and Inventory must
## never grow name/icon data.
##
## RefCounted rather than an autoload: the item *definitions* are constant, but a
## registry that outlives scene changes still leaks into tests. Suites build their
## own registry from the same catalog file, so they cannot influence each other.
##
## The item script is preloaded instead of referenced through its class_name. A
## class_name only resolves after Godot has scanned the project and written
## .godot/global_script_class_cache.cfg, so a direct `godot --script` run on a
## fresh clone would fail to parse this file. preload resolves the path itself.
class_name ItemDB
extends RefCounted

const ItemDataScript := preload("res://scripts/systems/item_data.gd")
const ItemCatalogScript := preload("res://scripts/systems/item_catalog.gd")

const CATALOG_PATH := "res://resources/items/item_catalog.tres"

## id -> ItemData. The declared value type keeps a wrong resource from being
## stored, so a typo in a .tres cannot turn into a runtime error in the HUD.
var _items: Dictionary[StringName, ItemDataScript] = {}


## Adds one definition. Returns false and changes nothing when the entry is
## unusable or when its id is already taken.
##
## Duplicate ids are rejected instead of overwritten on purpose: silently
## preferring whichever file loaded last makes a copy-paste mistake in a .tres
## look like "the icon is wrong", which is a much worse bug to chase.
func register_item(item: Resource) -> bool:
	if item == null:
		push_warning("ItemDB: refusing to register a null item")
		return false
	if not (item is ItemDataScript):
		push_warning("ItemDB: refusing to register %s, which is not an ItemData" % item)
		return false

	var error: String = item.get_validation_error()
	if not error.is_empty():
		push_warning("ItemDB: refusing to register '%s': %s" % [item.id, error])
		return false

	if _items.has(item.id):
		push_warning("ItemDB: duplicate id '%s' rejected, keeping the first definition" % item.id)
		return false

	_items[item.id] = item
	return true


## Definition for `id`, or null when it is not registered. A null here is a
## content bug (something granted an id that has no .tres), so it is warned about
## rather than hidden; the caller still gets null and can draw a placeholder.
func get_item_data(id: StringName) -> ItemDataScript:
	if id == &"":
		return null
	var item: ItemDataScript = _items.get(id, null)
	if item == null:
		push_warning("ItemDB: no item registered for id '%s'" % id)
	return item


func has_item(id: StringName) -> bool:
	return _items.has(id)


## Every registered definition. The array is a copy so callers cannot unregister
## items by clearing the result.
func get_all_items() -> Array[ItemDataScript]:
	var result: Array[ItemDataScript] = []
	result.assign(_items.values())
	return result


func size() -> int:
	return _items.size()


func is_empty() -> bool:
	return _items.is_empty()


## Drops every definition. Only useful for tests and for reloading content.
func clear() -> void:
	_items.clear()


## Registers every entry of a catalog resource. Returns how many were accepted.
##
## The catalog is an explicit list of item files rather than a directory scan:
## scanning would pull in any stray .tres (an editor backup, a work-in-progress
## item) and make the registry depend on file-system order.
func load_catalog(catalog: Resource) -> int:
	if catalog == null:
		push_warning("ItemDB: catalog is null")
		return 0
	if not (catalog is ItemCatalogScript):
		push_warning("ItemDB: %s is not an item catalog" % catalog)
		return 0

	var added := 0
	for entry in catalog.get_entries():
		if register_item(entry):
			added += 1
	return added


## Loads the shipped catalog into this registry. Returns how many items were
## accepted. A missing or malformed catalog warns and leaves the registry empty
## instead of crashing, so a broken content folder is a visible warning at boot
## rather than a hard failure.
func load_default_catalog() -> int:
	var catalog: Resource = load(CATALOG_PATH)
	if catalog == null:
		push_warning("ItemDB: catalog not found at " + CATALOG_PATH)
		return 0
	return load_catalog(catalog)
