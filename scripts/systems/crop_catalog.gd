## The list of CropData the build ships with.
##
## Same shape and same reasons as ItemCatalog: an explicit list beats scanning
## the directory, so a work-in-progress .tres left in resources/crops/ cannot
## silently become shippable content.
##
## `Array[CropData]` is safe here (unlike Array[ItemData] in ItemCatalog): the
## element type is a script class, so a hand-written .tres must spell it
## `Array[CropData]` and Godot resolves it only after the class cache exists.
## That is exactly why tests preload and read `crops` as an untyped Array
## instead of relying on the typed accessor below at parse time.
class_name CropCatalog
extends Resource

## Element type is enforced in CropDB.register_crop(), not by the engine, so a
## mis-typed entry is reported with a clear message instead of becoming an
## empty array.
@export var crops: Array[Resource] = []


## Defensive copy so CropDB never holds a reference to the catalog's own array.
func get_entries() -> Array[Resource]:
	var copy: Array[Resource] = []
	copy.assign(crops)
	return copy
