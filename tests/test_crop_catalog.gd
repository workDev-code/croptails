## Integration tests for the shipped crop content.
##
## Two jobs the unit suite cannot do:
##   1. the .tres files on disk actually parse and register
##   2. each stage really draws pixels out of the shipped sheet, checked by
##      rasterising through Godot rather than trusting a path + a size
##
## The pixel check matters because AtlasTexture happily accepts a region that is
## in-bounds but empty (the gap between two sprites). A size assertion would pass
## and the plot would draw nothing.
extends "res://tests/lib/test_case.gd"

const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const ItemDataScript := preload("res://scripts/systems/item_data.gd")
const CropDBScript := preload("res://scripts/systems/crop_db.gd")
const CropDataScript := preload("res://scripts/systems/crop_data.gd")

const CROP_ROOT := "res://resources/crops"
const CROP_CATALOG_PATH := "res://resources/crops/crop_catalog.tres"
const ITEM_CATALOG_PATH := "res://resources/items/item_catalog.tres"
const SHEET_PATH := "res://assets/game/crops/crops.png"

## Roster the rest of the game refers to.
const EXPECTED_CROPS := [&"wheat", &"eggplant"]

## Crops whose sprites do not exist yet: valid data, but no plot may start.
## Empty today - every catalog crop is playable. Kept as an explicit list so
## adding an art-pending crop later is a one-line change with coverage, not a
## silent gap between "valid" and "plantable".
const CROPS_PENDING_ART := []

var _crops
var _items


func run_suite() -> void:
	suite_name = "test_crop_catalog"
	_crops = CropDBScript.new()
	_items = ItemDBScript.new()

	await _case("catalogs load", _catalogs_load)
	await _case("roster is exactly the expected crops", _roster)
	await _case("every record is valid", _records_valid)
	await _case("seed and harvest items are correctly typed", _links)
	await _case("no crop is silently unplantable", _plantability)
	await _case("one folder = one CropData", _folder_convention)
	await _case("stages draw real pixels from the sheet", _stages_draw_pixels)
	await _case("stage regions are distinct", _stages_distinct)
	await _case("each crop lives on exactly one sheet row", _one_row_per_crop)
	await _case("seed lookup is reversible", _seed_lookup)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()


# --- cases ------------------------------------------------------------------

func _catalogs_load() -> void:
	check("crop catalog exists", ResourceLoader.exists(CROP_CATALOG_PATH), true)

	var item_catalog: Resource = load(ITEM_CATALOG_PATH) if ResourceLoader.exists(ITEM_CATALOG_PATH) else null
	check("item catalog is not null", item_catalog != null, true)
	if item_catalog != null:
		check("items registered", _items.load_catalog(item_catalog), 11)

	var crop_catalog: Resource = load(CROP_CATALOG_PATH) if ResourceLoader.exists(CROP_CATALOG_PATH) else null
	check("crop catalog is not null", crop_catalog != null, true)
	if crop_catalog == null:
		return
	check("catalog lists two crops", crop_catalog.get_entries().size(), 2)
	# Registering WITH the item db is what proves the cross-registry links.
	check("both registered with links checked", _crops.load_catalog(crop_catalog, _items), 2)


func _roster() -> void:
	for id in EXPECTED_CROPS:
		check("registered: %s" % id, _crops.has_crop(id), true)
		var crop: Resource = _crops.get_crop_data(id)
		check("id round-trips: %s" % id, crop.id if crop else &"<missing>", id)

	for crop in _crops.get_all_crops():
		check("catalog id is expected: %s" % crop.id, crop.id in EXPECTED_CROPS, true)


func _records_valid() -> void:
	for crop in _crops.get_all_crops():
		check("self-consistent: %s" % crop.id, crop.get_validation_error(), "")
		check("item links resolve: %s" % crop.id, crop.get_link_error(_items), "")
		check("yield is positive: %s" % crop.id, crop.yield_amount >= 1, true)


func _links() -> void:
	for crop in _crops.get_all_crops():
		var seed: Resource = _items.get_item_data(crop.seed_id)
		check("seed item exists: %s" % crop.id, seed != null, true)
		if seed != null:
			check("seed is SEED category: %s" % crop.id,
				seed.category, ItemDataScript.Category.SEED)

		var harvest: Resource = _items.get_item_data(crop.harvest_id)
		check("harvest item exists: %s" % crop.id, harvest != null, true)
		if harvest != null:
			check("harvest is CROP category: %s" % crop.id,
				harvest.category, ItemDataScript.Category.CROP)


func _plantability() -> void:
	for crop in _crops.get_all_crops():
		if crop.id in CROPS_PENDING_ART:
			check("pending art is not plantable: %s" % crop.id, crop.is_plantable(), false)
			check("pending art still validates: %s" % crop.id, crop.is_valid(), true)
			check("pending art has no stages: %s" % crop.id, crop.stages.size(), 0)
			check("pending art has no timings: %s" % crop.id, crop.stage_seconds.size(), 0)
		else:
			check("plantable: %s" % crop.id, crop.is_plantable(), true)
			check_true("has stages: %s" % crop.id, crop.stages.size() > 1)
			check("timers = stages - 1: %s" % crop.id,
				crop.stage_seconds.size(), crop.stages.size() - 1)


func _folder_convention() -> void:
	var root := DirAccess.open(CROP_ROOT)
	check("crop root opens", root != null, true)
	if root == null:
		return

	for file_name in root.get_files():
		if file_name.ends_with(".tres"):
			check("only the catalog sits in the root: %s" % file_name,
				file_name, "crop_catalog.tres")

	for dir_name in root.get_directories():
		var inner := DirAccess.open("%s/%s" % [CROP_ROOT, dir_name])
		if inner == null:
			continue
		var tres_files: Array[String] = []
		for file_name in inner.get_files():
			if file_name.ends_with(".tres"):
				tres_files.append(file_name)
		check("exactly one .tres in %s/" % dir_name, tres_files.size(), 1)
		if tres_files.size() == 1:
			check("file named after folder: %s" % dir_name,
				tres_files[0], "%s.tres" % dir_name)

	# An empty folder would be invisible to git, so the roster would silently
	# shrink on a fresh clone. Fail instead of letting that happen.
	for id in EXPECTED_CROPS:
		check("folder exists for %s" % id,
			DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("%s/%s" % [CROP_ROOT, id])), true)


func _stages_draw_pixels() -> void:
	# Rasterise through Godot: Texture2D.get_image() exercises the importer and
	# the AtlasTexture region, not just the numbers in the .tres.
	var sheet: Texture2D = load(SHEET_PATH) if ResourceLoader.exists(SHEET_PATH) else null
	check("sprite sheet loads", sheet != null, true)
	if sheet == null:
		return
	check("sheet is the expected 6x2 grid of 16px cells",
		sheet.get_width() == 96 and sheet.get_height() == 32, true)

	for crop in _crops.get_all_crops():
		for i in crop.stages.size():
			var stage: Texture2D = crop.stages[i]
			check("stage is a texture: %s[%d]" % [crop.id, i], stage is Texture2D, true)
			if stage == null:
				continue
			check("stage is an AtlasTexture: %s[%d]" % [crop.id, i], stage is AtlasTexture, true)
			if not (stage is AtlasTexture):
				continue
			check("stage points at the shipped sheet: %s[%d]" % [crop.id, i],
				stage.atlas, sheet)

			var img: Image = stage.get_image()
			check("stage rasterises: %s[%d]" % [crop.id, i], img != null, true)
			if img == null:
				continue
			check("stage has 16x16 pixels: %s[%d]" % [crop.id, i],
				Vector2i(img.get_width(), img.get_height()), Vector2i(16, 16))
			check("stage is not fully transparent: %s[%d]" % [crop.id, i],
				_count_visible(img) > 0, true)


func _stages_distinct() -> void:
	# Same art reused for two stages would make growth invisible. Corrupted or
	# copy-pasted regions are exactly how that happens.
	for crop in _crops.get_all_crops():
		var seen: Dictionary = {}
		for i in crop.stages.size():
			var stage: Texture2D = crop.stages[i]
			if stage == null:
				continue
			var img: Image = stage.get_image()
			if img == null:
				continue
			var key := img.get_data()
			check("stage %d of %s is unique" % [i, crop.id], seen.has(key), false)
			seen[key] = true


func _one_row_per_crop() -> void:
	# The sheet is one crop per row. A stage accidentally pointed at the other
	# row has the right size and real pixels, so a pixel/size check alone cannot
	# catch it - this is the invariant that can.
	var rows_by_crop: Dictionary = {}
	for crop in _crops.get_all_crops():
		var rows: Dictionary = {}
		for stage in crop.stages:
			if stage is AtlasTexture:
				rows[int(stage.region.position.y)] = true
		if rows.is_empty():
			continue
		check("all stages of %s share one row" % crop.id, rows.size(), 1)
		rows_by_crop[crop.id] = rows.keys()[0]

	# Two crops sharing a row means one of them points at the wrong sprites.
	var used_rows: Dictionary = {}
	for crop_id in rows_by_crop:
		var row: int = rows_by_crop[crop_id]
		check("row %d is not already used by another crop (%s)" % [row, crop_id],
			used_rows.has(row), false)
		used_rows[row] = crop_id


func _seed_lookup() -> void:
	for crop in _crops.get_all_crops():
		var found: Resource = _crops.find_by_seed(crop.seed_id)
		check("seed resolves: %s" % crop.id, found != null, true)
		if found != null:
			check("seed resolves to same crop: %s" % crop.id, found.id, crop.id)
	check("unknown seed finds nothing", _crops.find_by_seed(&"nope_seed"), null)


# --- helpers ----------------------------------------------------------------

func _count_visible(img: Image) -> int:
	var visible := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.0:
				visible += 1
	return visible
