## Registry of CropData, looked up by crop id.
##
## Mirrors ItemDB: RefCounted (cannot leak between test cases), explicit catalog
## file, duplicate ids rejected instead of overwritten.
##
## Two validation layers, on purpose:
##   - CropData.get_validation_error()  -> the record alone is coherent
##   - CropData.get_link_error(item_db) -> its ids point at real item records
## register_crop() takes an optional ItemDB so the second layer can run where a
## database is available, without CropData ever importing ItemDB.
class_name CropDB
extends RefCounted

const CropDataScript := preload("res://scripts/systems/crop_data.gd")
const CropCatalogScript := preload("res://scripts/systems/crop_catalog.gd")

const CATALOG_PATH := "res://resources/crops/crop_catalog.tres"

var _crops: Dictionary[StringName, CropDataScript] = {}


## Adds one crop. Returns false and changes nothing when the record is unusable.
##
## `item_db` is optional: pass it to also enforce that seed_id/harvest_id exist
## and have the right category. Without it only the self-contained checks run.
func register_crop(crop: Resource, item_db = null) -> bool:
	if crop == null:
		push_warning("CropDB: refusing to register a null crop")
		return false
	if not (crop is CropDataScript):
		push_warning("CropDB: refusing to register %s, which is not a CropData" % crop)
		return false

	var error: String = crop.get_validation_error()
	if not error.is_empty():
		push_warning("CropDB: refusing to register '%s': %s" % [crop.id, error])
		return false

	if item_db != null:
		var link_error: String = crop.get_link_error(item_db)
		if not link_error.is_empty():
			push_warning("CropDB: refusing to register '%s': %s" % [crop.id, link_error])
			return false

	if _crops.has(crop.id):
		push_warning("CropDB: duplicate id '%s' rejected, keeping the first definition" % crop.id)
		return false

	_crops[crop.id] = crop
	return true


func get_crop_data(id: StringName) -> CropDataScript:
	if id == &"":
		return null
	var crop: CropDataScript = _crops.get(id, null)
	if crop == null:
		push_warning("CropDB: no crop registered for id '%s'" % id)
	return crop


## Resolves the crop a seed item plants. Reverse lookup instead of a parallel
## table so seed_id stays the single source of truth.
func find_by_seed(seed_id: StringName) -> CropDataScript:
	for crop in _crops.values():
		if crop.seed_id == seed_id:
			return crop
	return null


func has_crop(id: StringName) -> bool:
	return _crops.has(id)


func get_all_crops() -> Array[CropDataScript]:
	var result: Array[CropDataScript] = []
	result.assign(_crops.values())
	return result


func size() -> int:
	return _crops.size()


func is_empty() -> bool:
	return _crops.is_empty()


func clear() -> void:
	_crops.clear()


func load_catalog(catalog: Resource, item_db = null) -> int:
	if catalog == null:
		push_warning("CropDB: catalog is null")
		return 0
	if not (catalog is CropCatalogScript):
		push_warning("CropDB: %s is not a crop catalog" % catalog)
		return 0

	var added := 0
	for entry in catalog.get_entries():
		if register_crop(entry, item_db):
			added += 1
	return added


func load_default_catalog(item_db = null) -> int:
	var catalog: Resource = load(CATALOG_PATH)
	if catalog == null:
		push_warning("CropDB: catalog not found at " + CATALOG_PATH)
		return 0
	return load_catalog(catalog, item_db)
