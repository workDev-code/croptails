## Integration test: the shipped .tres content must actually load and register.
##
## The unit suite proves ItemDB's logic with in-memory records. This one proves
## the opposite direction, which unit tests cannot: that every file the game will
## ship with parses, has a non-empty id/name, and points at a texture region that
## exists. A typo in a .tres path or an out-of-bounds AtlasTexture region would
## otherwise only show up as a blank slot in the HUD.
extends "res://tests/lib/test_case.gd"

const ItemDataScript := preload("res://scripts/systems/item_data.gd")
const ItemDBScript := preload("res://scripts/systems/item_db.gd")

const CATALOG_PATH := "res://resources/items/item_catalog.tres"
const ITEM_DIR := "res://resources/items"

## The ids the rest of the game refers to. Kept here so deleting or renaming a
## .tres fails loudly instead of silently breaking a future tool or crop.
const EXPECTED_IDS := [
	&"wood", &"stone", &"fiber",
	&"axe", &"hoe", &"watering_can",
	&"carrot_seed", &"carrot", &"egg",
]

## Ids whose art does not exist in any shipped pack. The record is still valid and
## the UI draws a placeholder; this list makes "still missing" a checked fact
## instead of an unnoticed omission. Deleting one of these icons is a test
## failure on purpose - when the art arrives, add it and drop the id here.
const ICONS_PENDING := []

## Item records are not all in one folder: crop seeds and produce live next to
## their CropData under resources/crops/<crop_id>/, everything else stays in
## resources/items/. The scan below has to walk both or a renamed file looks
## "dropped from the catalog".
const CROP_DIR := "res://resources/crops"

var _db


func run_suite() -> void:
	suite_name = "test_item_catalog"
	_db = ItemDBScript.new()

	await _case("catalog file loads", _catalog_loads)
	await _case("every expected id is registered", _expected_ids)
	await _case("no unexpected ids", _no_unexpected_ids)
	await _case("every record is valid", _records_valid)
	await _case("every icon has a usable region", _icons_usable)
	await _case("files on disk match the catalog", _files_match_catalog)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()


# --- cases -------------------------------------------------------------------

func _catalog_loads() -> void:
	check("catalog exists", ResourceLoader.exists(CATALOG_PATH), true)

	var catalog: Resource = load(CATALOG_PATH) if ResourceLoader.exists(CATALOG_PATH) else null
	check("catalog is not null", catalog != null, true)
	if catalog == null:
		return

	check("catalog is an ItemCatalog", catalog.has_method("get_entries"), true)
	check("catalog lists nine items", catalog.get_entries().size(), 9)

	var added: int = _db.load_catalog(catalog)
	check("all nine registered", added, 9)
	check("no registration warning", _db.size(), 9)


func _expected_ids() -> void:
	for id in EXPECTED_IDS:
		check("registered: %s" % id, _db.has_item(id), true)
		var item = _db.get_item_data(id)
		check("id round-trips: %s" % id, item.id if item else &"<missing>", id)
		check("display name set: %s" % id, item.display_name.is_empty() if item else true, false)


func _no_unexpected_ids() -> void:
	for item in _db.get_all_items():
		check("catalog id is expected: %s" % item.id, item.id in EXPECTED_IDS, true)


func _records_valid() -> void:
	for item in _db.get_all_items():
		check("valid record: %s" % item.id, item.get_validation_error(), "")
		check("known category: %s" % item.id,
			item.category >= 0 and item.category <= ItemDataScript.Category.PRODUCT, true)


func _icons_usable() -> void:
	# An AtlasTexture whose region falls outside its atlas draws nothing, which
	# looks identical to "forgot to set an icon". Check the numbers, not just that
	# a texture object exists.
	for item in _db.get_all_items():
		var icon: Texture2D = item.icon
		if item.id in ICONS_PENDING:
			check("icon intentionally pending: %s" % item.id, icon, null)
			continue
		check("icon set: %s" % item.id, icon != null, true)
		if icon == null:
			continue
		check("icon is an AtlasTexture: %s" % item.id, icon is AtlasTexture, true)
		var region: Rect2 = icon.region
		var atlas_size: Vector2 = icon.atlas.get_size()
		check("region has size: %s" % item.id, region.size.x > 0 and region.size.y > 0, true)
		check("region inside atlas: %s" % item.id,
			region.position.x >= 0 and region.position.y >= 0
			and region.end.x <= atlas_size.x and region.end.y <= atlas_size.y, true)
		check("atlas texture resolves: %s" % item.id, icon.get_width() > 0, true)


func _files_match_catalog() -> void:
	# Catches the other half of a rename: the .tres exists but was dropped from the
	# catalog, so the item silently stops being grantable.
	var on_disk: Array[StringName] = []

	var dir := DirAccess.open(ITEM_DIR)
	check("item directory opens", dir != null, true)
	if dir != null:
		for file_name in dir.get_files():
			if not file_name.ends_with(".tres"):
				continue
			if file_name == "item_catalog.tres":
				continue
			on_disk.append(StringName(file_name.get_basename()))

	var crop_root := DirAccess.open(CROP_DIR)
	check("crop directory opens", crop_root != null, true)
	if crop_root != null:
		for crop_name in crop_root.get_directories():
			var crop_dir := DirAccess.open("%s/%s" % [CROP_DIR, crop_name])
			if crop_dir == null:
				continue
			for file_name in crop_dir.get_files():
				if file_name.ends_with(".tres"):
					on_disk.append(StringName(file_name.get_basename()))

	check("item file count matches expected", on_disk.size(), EXPECTED_IDS.size())
	for id in on_disk:
		check("file is registered: %s.tres" % id, _db.has_item(id), true)
