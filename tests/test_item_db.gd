## Item database unit tests.
##
## No file is read here except the two scripts themselves. ItemData instances are
## built in memory so each case is independent of the .tres content, which the
## integration suite covers separately.
##
## Everything is preloaded rather than referenced by class_name: a class_name
## only resolves after Godot writes .godot/global_script_class_cache.cfg, so the
## class_name form would fail on a fresh clone.
extends "res://tests/lib/test_case.gd"

const ItemDataScript := preload("res://scripts/systems/item_data.gd")
const ItemDBScript := preload("res://scripts/systems/item_db.gd")
const CatalogScript := preload("res://scripts/systems/item_catalog.gd")


func run_suite() -> void:
	suite_name = "test_item_db"

	await _case("ItemData defaults and validation", _item_data_validation)
	await _case("register and look up by id", _register_and_lookup)
	await _case("duplicate id is rejected", _duplicate_id)
	await _case("invalid records are rejected", _reject_invalid)
	await _case("null and wrong types are rejected", _reject_wrong_types)
	await _case("unknown id returns null", _unknown_id)
	await _case("get_all_items is a copy", _get_all_is_copy)
	await _case("catalog loading", _catalog_loading)
	await _case("catalog null and wrong type", _catalog_rejected)
	await _case("clear", _clear)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	await body.call()


func _make(id: StringName, name: String, category: int = 0) -> Resource:
	var item: Resource = ItemDataScript.new()
	item.id = id
	item.display_name = name
	item.category = category
	return item


# --- cases -------------------------------------------------------------------

func _item_data_validation() -> void:
	var blank: Resource = ItemDataScript.new()
	check("empty id is invalid", blank.is_valid(), false)
	check("error mentions id", blank.get_validation_error().contains("id"), true)
	check("id defaults to empty", blank.id, &"")
	check("name defaults to empty", blank.display_name, "")
	check("icon defaults to null", blank.icon, null)
	check("category defaults to MATERIAL", blank.category, ItemDataScript.Category.MATERIAL)

	var no_name := _make(&"wood", "")
	check("empty display name is invalid", no_name.is_valid(), false)
	check("error mentions display_name", no_name.get_validation_error().contains("display_name"), true)

	var padded := _make(&" wood ", "Wood")
	check("whitespace in id is invalid", padded.is_valid(), false)

	var product := _make(&"egg", "Egg", ItemDataScript.Category.PRODUCT)
	check("PRODUCT is a distinct category", product.category, ItemDataScript.Category.PRODUCT)
	check("PRODUCT differs from CROP", product.category != ItemDataScript.Category.CROP, true)

	var good := _make(&"wood", "Wood")
	check("a complete record is valid", good.is_valid(), true)
	check("valid record has no error", good.get_validation_error(), "")


func _register_and_lookup() -> void:
	var db = ItemDBScript.new()
	check("starts empty", db.size(), 0)
	check("is_empty at start", db.is_empty(), true)

	var wood := _make(&"wood", "Wood")
	check("register succeeds", db.register_item(wood), true)
	check("size after register", db.size(), 1)
	check("has_item true", db.has_item(&"wood"), true)
	check("has_item false for other id", db.has_item(&"stone"), false)

	check("lookup returns the same resource", db.get_item_data(&"wood") == wood, true)
	check("lookup id", db.get_item_data(&"wood").id, &"wood")
	check("lookup display name", db.get_item_data(&"wood").display_name, "Wood")


func _duplicate_id() -> void:
	var db = ItemDBScript.new()
	var first := _make(&"wood", "Wood")
	var second := _make(&"wood", "Other Wood")

	check("first accepted", db.register_item(first), true)
	check("second rejected", db.register_item(second), false)
	check("still one entry", db.size(), 1)
	check("first definition is kept", db.get_item_data(&"wood").display_name, "Wood")


func _reject_invalid() -> void:
	var db = ItemDBScript.new()

	check("empty id rejected", db.register_item(ItemDataScript.new()), false)
	check("no name rejected", db.register_item(_make(&"ghost", "   ")), false)
	check("padded id rejected", db.register_item(_make(&"  ghost  ", "Ghost")), false)
	check("nothing was registered", db.size(), 0)


func _reject_wrong_types() -> void:
	var db = ItemDBScript.new()
	check("null rejected", db.register_item(null), false)

	var not_item := Resource.new()
	check("plain Resource rejected", db.register_item(not_item), false)

	var catalog := CatalogScript.new()
	check("catalog is not an item", db.register_item(catalog), false)
	check("nothing was registered", db.size(), 0)


func _unknown_id() -> void:
	var db = ItemDBScript.new()
	db.register_item(_make(&"wood", "Wood"))
	check("unknown id gives null", db.get_item_data(&"sand"), null)
	check("empty id gives null", db.get_item_data(&""), null)
	check("unknown id does not add a slot", db.size(), 1)


func _get_all_is_copy() -> void:
	var db = ItemDBScript.new()
	db.register_item(_make(&"wood", "Wood"))
	db.register_item(_make(&"stone", "Stone"))

	var all: Array = db.get_all_items()
	check("two items returned", all.size(), 2)

	all.clear()
	check("clearing the result leaves the registry intact", db.size(), 2)
	check("second read still has two", db.get_all_items().size(), 2)


func _catalog_loading() -> void:
	var catalog: Resource = CatalogScript.new()
	check("new catalog is empty", catalog.get_entries().size(), 0)

	var entries: Array[Resource] = []
	entries.append(_make(&"wood", "Wood"))
	entries.append(_make(&"stone", "Stone"))
	entries.append(_make(&"wood", "Duplicate Wood"))
	entries.append(_make(&"", "Broken"))
	catalog.items = entries

	var db = ItemDBScript.new()
	check("two of four accepted", db.load_catalog(catalog), 2)
	check("registry size matches", db.size(), 2)
	check("duplicate kept the first", db.get_item_data(&"wood").display_name, "Wood")


func _catalog_rejected() -> void:
	var db = ItemDBScript.new()
	check("null catalog accepted nothing", db.load_catalog(null), 0)

	var not_catalog := Resource.new()
	check("plain Resource is not a catalog", db.load_catalog(not_catalog), 0)
	check("registry untouched", db.size(), 0)


func _clear() -> void:
	var db = ItemDBScript.new()
	db.register_item(_make(&"wood", "Wood"))
	db.register_item(_make(&"stone", "Stone"))
	check("two before clear", db.size(), 2)

	db.clear()
	check("empty after clear", db.size(), 0)
	check("is_empty after clear", db.is_empty(), true)
	check("lookup after clear gives null", db.get_item_data(&"wood"), null)

	db.clear()
	check("clearing twice is safe", db.size(), 0)
