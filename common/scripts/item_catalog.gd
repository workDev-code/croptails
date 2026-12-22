## The list of item definitions that make up the game's item set.
##
## Kept as its own Resource instead of a directory scan in ItemDB: the set of
## items a build ships with should be explicit and reviewable, and it must not
## change just because a stray .tres was left in the folder.
##
## Entries are plain Resource because a typed Array[ItemData] in a hand-written
## .tres serialises as Array[ExtResource("script")], which Godot rejects at load
## with "does not inherit from GDScript" and silently yields an empty array.
## ItemDB validates the actual type when it registers each entry.
class_name ItemCatalog
extends Resource

@export var items: Array[Resource] = []


## Defensive copy of the entry list handed to ItemDB, so the registry never holds
## a reference to the catalog's own array.
func get_entries() -> Array[Resource]:
	var copy: Array[Resource] = []
	copy.assign(items)
	return copy
