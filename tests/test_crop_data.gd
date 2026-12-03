## Unit tests for CropData: the rules that must hold without any file on disk.
##
## Two separate questions are tested separately on purpose:
##   is_valid()     - is the record coherent on its own?
##   is_plantable() - can a plot actually start, i.e. valid AND has sprites?
## An art-pending crop is the case where those answers differ, so it gets its
## own coverage instead of being folded into "valid == plantable".
extends "res://tests/lib/test_case.gd"

const CropDataScript := preload("res://scripts/systems/crop_data.gd")
const ItemDataScript := preload("res://scripts/systems/item_data.gd")
const ItemDBScript := preload("res://scripts/systems/item_db.gd")


func run_suite() -> void:
	suite_name = "test_crop_data"

	await _case("defaults", _defaults)
	await _case("id and name rules", _id_and_name)
	await _case("stages = [] is valid but not plantable", _empty_stages)
	await _case("stages = [] with timings is invalid", _empty_stages_with_timings)
	await _case("stage_seconds must be stages - 1", _timing_length)
	await _case("null stage is rejected", _null_stage)
	await _case("non-positive timings are rejected", _non_positive_timing)
	await _case("yield must be at least 1", _yield)
	await _case("valid crop is plantable", _happy_path)
	await _case("total_seconds sums timings", _total_seconds)
	await _case("link error: missing db", _link_no_db)
	await _case("link error: seed must be SEED", _link_seed_category)
	await _case("link error: harvest must be CROP", _link_harvest_category)
	await _case("link error: missing items", _link_missing)
	await _case("link error: happy path", _link_ok)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()


# --- builders ---------------------------------------------------------------

## A textured stand-in. Real sprites are checked against the shipped sheet in
## test_crop_catalog; here only "is there a texture at all" matters.
func _tex() -> Texture2D:
	return PlaceholderTexture2D.new()


func _make(id := &"wheat", stages := 2) -> Resource:
	var crop: Resource = CropDataScript.new()
	crop.id = id
	crop.display_name = String(id).capitalize()
	crop.seed_id = StringName("%s_seed" % id)
	crop.harvest_id = id
	crop.yield_amount = 1
	var list: Array[Texture2D] = []
	for i in stages:
		list.append(_tex())
	crop.stages = list
	var secs: Array[float] = []
	for i in maxi(stages - 1, 0):
		secs.append(1.0)
	crop.stage_seconds = secs
	return crop


func _make_item(id: StringName, category: int) -> Resource:
	var item: Resource = ItemDataScript.new()
	item.id = id
	item.display_name = String(id).capitalize()
	item.category = category
	return item


# --- cases ------------------------------------------------------------------

func _defaults() -> void:
	var blank: Resource = CropDataScript.new()
	check("id defaults empty", blank.id, &"")
	check("name defaults empty", blank.display_name, "")
	check("seed_id defaults empty", blank.seed_id, &"")
	check("harvest_id defaults empty", blank.harvest_id, &"")
	check("stages defaults empty", blank.stages.size(), 0)
	check("stage_seconds defaults empty", blank.stage_seconds.size(), 0)
	check("yield defaults to 1", blank.yield_amount, 1)
	check("blank record is invalid", blank.is_valid(), false)


func _id_and_name() -> void:
	var no_name := _make(&"wheat")
	no_name.display_name = ""
	check("empty display_name is invalid", no_name.is_valid(), false)

	var padded := _make(&"wheat")
	padded.id = &" wheat"
	check("whitespace id is invalid", padded.is_valid(), false)

	var no_seed := _make(&"wheat")
	no_seed.seed_id = &""
	check("empty seed_id is invalid", no_seed.is_valid(), false)

	var no_harvest := _make(&"wheat")
	no_harvest.harvest_id = &""
	check("empty harvest_id is invalid", no_harvest.is_valid(), false)


func _empty_stages() -> void:
	# The art-pending shape: no sprites, no timings, everything else filled in.
	var crop: Resource = CropDataScript.new()
	crop.id = &"artless_crop"
	crop.display_name = "Artless Crop"
	crop.seed_id = &"artless_crop_seed"
	crop.harvest_id = &"artless_crop"
	check("no stages is valid data", crop.is_valid(), true)
	check("no stages has no art", crop.has_art(), false)
	check("no stages is not plantable", crop.is_plantable(), false)
	check("no stages has no timing error", crop.get_validation_error(), "")


func _empty_stages_with_timings() -> void:
	# Timings without sprites would grow an invisible plant, so that is invalid.
	var crop: Resource = CropDataScript.new()
	crop.id = &"artless_crop"
	crop.display_name = "Artless Crop"
	crop.seed_id = &"artless_crop_seed"
	crop.harvest_id = &"artless_crop"
	var secs: Array[float] = [5.0]
	crop.stage_seconds = secs
	check("timings without stages is invalid", crop.is_valid(), false)
	check_true("error mentions stage_seconds",
		crop.get_validation_error().contains("stage_seconds"))


func _timing_length() -> void:
	# 4 sprites need exactly 3 waits: the last sprite is already ripe.
	var ok := _make(&"wheat", 4)
	check("4 stages / 3 timers is valid", ok.is_valid(), true)
	check("timing count", ok.stage_seconds.size(), 3)

	var too_few := _make(&"wheat", 4)
	var short_list: Array[float] = [1.0, 1.0]
	too_few.stage_seconds = short_list
	check("4 stages / 2 timers is invalid", too_few.is_valid(), false)

	var too_many := _make(&"wheat", 4)
	var long_list: Array[float] = [1.0, 1.0, 1.0, 1.0]
	too_many.stage_seconds = long_list
	check("4 stages / 4 timers is invalid", too_many.is_valid(), false)

	var single := _make(&"wheat", 1)
	check("1 stage / 0 timers is valid", single.is_valid(), true)
	check("1 stage is plantable", single.is_plantable(), true)


func _null_stage() -> void:
	var crop := _make(&"wheat", 2)
	var broken: Array[Texture2D] = [null, _tex()]
	crop.stages = broken
	check("null stage is invalid", crop.is_valid(), false)
	check_true("error mentions stages", crop.get_validation_error().contains("stages[0]"))


func _non_positive_timing() -> void:
	var zero := _make(&"wheat", 2)
	var zero_list: Array[float] = [0.0]
	zero.stage_seconds = zero_list
	check("zero timing is invalid", zero.is_valid(), false)

	var negative := _make(&"wheat", 2)
	var neg_list: Array[float] = [-1.0]
	negative.stage_seconds = neg_list
	check("negative timing is invalid", negative.is_valid(), false)


func _yield() -> void:
	var zero := _make(&"wheat", 2)
	zero.yield_amount = 0
	check("yield 0 is invalid", zero.is_valid(), false)

	var ok := _make(&"wheat", 2)
	ok.yield_amount = 3
	check("yield 3 is valid", ok.is_valid(), true)


func _happy_path() -> void:
	var crop := _make(&"wheat", 4)
	check("valid", crop.is_valid(), true)
	check("has art", crop.has_art(), true)
	check("plantable", crop.is_plantable(), true)
	check("no validation error", crop.get_validation_error(), "")


func _total_seconds() -> void:
	var crop := _make(&"wheat", 4)
	var secs: Array[float] = [2.5, 3.0, 4.5]
	crop.stage_seconds = secs
	check("total is the sum", crop.total_seconds(), 10.0)
	check("empty crop totals zero", CropDataScript.new().total_seconds(), 0.0)


func _link_no_db() -> void:
	var crop := _make(&"wheat", 2)
	check("no db is an error", crop.get_link_error(null), "no item database supplied for 'wheat'")


func _link_seed_category() -> void:
	var db = ItemDBScript.new()
	db.register_item(_make_item(&"wheat_seed", ItemDataScript.Category.CROP))
	db.register_item(_make_item(&"wheat", ItemDataScript.Category.CROP))

	var crop := _make(&"wheat", 2)
	var err: String = crop.get_link_error(db)
	check_true("seed in CROP category is rejected", err.contains("not category SEED"))


func _link_harvest_category() -> void:
	var db = ItemDBScript.new()
	db.register_item(_make_item(&"wheat_seed", ItemDataScript.Category.SEED))
	db.register_item(_make_item(&"wheat", ItemDataScript.Category.SEED))

	var crop := _make(&"wheat", 2)
	var err: String = crop.get_link_error(db)
	check_true("harvest in SEED category is rejected", err.contains("not category CROP"))


func _link_missing() -> void:
	var db = ItemDBScript.new()
	db.register_item(_make_item(&"wheat", ItemDataScript.Category.CROP))

	var crop := _make(&"wheat", 2)
	var err: String = crop.get_link_error(db)
	check_true("missing seed item is reported", err.contains("seed_id 'wheat_seed' has no ItemData"))


func _link_ok() -> void:
	var db = ItemDBScript.new()
	db.register_item(_make_item(&"wheat_seed", ItemDataScript.Category.SEED))
	db.register_item(_make_item(&"wheat", ItemDataScript.Category.CROP))

	var crop := _make(&"wheat", 2)
	check("correctly linked crop has no error", crop.get_link_error(db), "")
