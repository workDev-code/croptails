## Inventory core: storage, validation and the change signal.
##
## Pure data, no scene required, so every case builds its own Inventory and
## nothing leaks between cases.
##
## The script is preloaded instead of referenced through its class_name. A
## class_name only resolves once Godot has scanned the project and written
## `.godot/global_script_class_cache.cfg`, so using it here would make the suite
## fail with "Could not find type Inventory" on a fresh clone or after `.godot/`
## is deleted. preload resolves the file itself and always works.
extends "res://tests/lib/test_case.gd"

const InventoryScript := preload("res://scripts/systems/inventory.gd")

const WOOD := &"wood"
## Arbitrary ids: Inventory stores StringName counts and never looks them up in
## ItemDB, so keeping test ids unrelated to shipped content avoids implying a
## dependency that does not exist.
const APPLE := &"apple"
const SEED := &"apple_seed"

var _inv


func run_suite() -> void:
	suite_name = "test_inventory"

	await _case("starts empty", _starts_empty)
	await _case("add accumulates", _add_accumulates)
	await _case("add returns leftover", _add_leftover)
	await _case("get / count / has", _get_count_has)
	await _case("remove is all or nothing", _remove_all_or_nothing)
	await _case("remove drops empty stacks", _remove_erases)
	await _case("stacks are independent", _independent_stacks)
	await _case("invalid ids and amounts are ignored", _invalid_input)
	await _case("changed signal", _signal_behaviour)
	await _case("set_amount for loading", _set_amount)
	await _case("clear", _clear)
	await _case("to_dictionary is a copy", _dictionary_copy)


func _case(title: String, body: Callable) -> void:
	print("")
	print("== " + title)
	_inv = InventoryScript.new()
	await body.call()
	_inv = null


# --- cases -------------------------------------------------------------------

func _starts_empty() -> void:
	check("slot_count", _inv.slot_count(), 0)
	check_true("is_empty", _inv.is_empty())
	check("count of unknown id", _inv.count(WOOD), 0)
	check_false("has of unknown id", _inv.has(WOOD))


func _add_accumulates() -> void:
	check("first add returns no leftover", _inv.add(WOOD, 3), 0)
	check("count after first add", _inv.count(WOOD), 3)
	_inv.add(WOOD, 2)
	check("count after second add", _inv.count(WOOD), 5)
	check("default amount is 1", _inv.add(WOOD), 0)
	check("count after default add", _inv.count(WOOD), 6)
	check("still one slot", _inv.slot_count(), 1)


func _add_leftover() -> void:
	# No capacity limit yet, so leftover must always be zero. The return value
	# exists so a limit can be added without changing call sites.
	check("leftover is zero", _inv.add(APPLE, 99), 0)
	check("count matches request", _inv.count(APPLE), 99)


func _get_count_has() -> void:
	_inv.add(SEED, 4)
	check("count", _inv.count(SEED), 4)
	check_true("has exact", _inv.has(SEED, 4))
	check_true("has fewer", _inv.has(SEED, 1))
	check_false("has more", _inv.has(SEED, 5))
	check_false("has zero asks nothing", _inv.has(SEED, 0))
	check_false("has negative", _inv.has(SEED, -1))


func _remove_all_or_nothing() -> void:
	_inv.add(WOOD, 5)
	check_true("remove partial", _inv.remove(WOOD, 2))
	check("count after partial remove", _inv.count(WOOD), 3)

	check_false("remove more than stored", _inv.remove(WOOD, 99))
	check("count unchanged after failure", _inv.count(WOOD), 3)

	check_true("remove the rest", _inv.remove(WOOD, 3))
	check("count after full remove", _inv.count(WOOD), 0)


func _remove_erases() -> void:
	_inv.add(WOOD, 2)
	_inv.remove(WOOD, 2)
	check("slot freed", _inv.slot_count(), 0)
	check_true("empty again", _inv.is_empty())
	check_false("cannot remove from empty", _inv.remove(WOOD))


func _independent_stacks() -> void:
	_inv.add(WOOD, 3)
	_inv.add(APPLE, 7)
	_inv.add(SEED, 1)
	check("three slots", _inv.slot_count(), 3)
	check("wood", _inv.count(WOOD), 3)
	check("apple", _inv.count(APPLE), 7)
	check("seed", _inv.count(SEED), 1)

	_inv.remove(WOOD, 3)
	check("wood gone", _inv.count(WOOD), 0)
	check("apple untouched", _inv.count(APPLE), 7)
	check("seed untouched", _inv.count(SEED), 1)


func _invalid_input() -> void:
	_inv.add(WOOD, 2)
	check("zero amount stores nothing", _inv.add(WOOD, 0), 0)
	check("count unchanged by zero add", _inv.count(WOOD), 2)

	# A negative add must not create a stack. add() returns 0 in both the accepted
	# and rejected case, so the observable proof is the slot count, not the value.
	check("negative add reports no leftover", _inv.add(APPLE, -5), 0)
	check("negative add stores nothing", _inv.count(APPLE), 0)
	check("negative add allocates no slot", _inv.slot_count(), 1)

	check_false("zero remove rejected", _inv.remove(WOOD, 0))
	check_false("negative remove rejected", _inv.remove(WOOD, -3))
	check("count still intact", _inv.count(WOOD), 2)

	check("empty id add stores nothing", _inv.add(&"", 5), 0)
	check_false("empty id remove rejected", _inv.remove(&""))
	check("empty id allocates no slot", _inv.slot_count(), 1)
	check("unknown id remove rejected", _inv.remove(&"ghost"), false)


func _signal_behaviour() -> void:
	var events: Array = []
	_inv.changed.connect(func(id: StringName, total: int) -> void:
		events.append([id, total]))

	_inv.add(WOOD, 3)
	check("one event after add", events.size(), 1)
	check("event id", events[0][0], WOOD)
	check("event total", events[0][1], 3)

	_inv.add(WOOD, 2)
	check("second event", events.size(), 2)
	check("second total", events[1][1], 5)

	_inv.remove(WOOD, 5)
	check("third event", events.size(), 3)
	check("removal reports 0", events[2][1], 0)

	# A rejected removal must not emit; a no-op must stay silent.
	_inv.remove(WOOD, 1)
	check("rejected remove emits nothing", events.size(), 3)


func _set_amount() -> void:
	_inv.set_amount(APPLE, 12)
	check("set creates stack", _inv.count(APPLE), 12)
	_inv.set_amount(APPLE, 3)
	check("set overwrites", _inv.count(APPLE), 3)
	_inv.set_amount(APPLE, 0)
	check("set to zero clears", _inv.count(APPLE), 0)
	check("slot freed", _inv.slot_count(), 0)


func _clear() -> void:
	_inv.add(WOOD, 1)
	_inv.add(APPLE, 2)
	check("two slots before clear", _inv.slot_count(), 2)

	# The UI listens to `changed`, so clear() must report every stack it drops
	# rather than leaving stale rows on screen.
	var events: Array = []
	_inv.changed.connect(func(id: StringName, total: int) -> void: events.append([id, total]))
	_inv.clear()
	check("clear emits one event per stack", events.size(), 2)
	check("clear reports wood as 0", _inv.count(WOOD), 0)
	check_true("empty after clear", _inv.is_empty())
	check("count after clear", _inv.count(WOOD), 0)
	_inv.clear()
	check_true("clear on empty is safe", _inv.is_empty())


func _dictionary_copy() -> void:
	_inv.add(WOOD, 4)
	var snapshot: Dictionary = _inv.to_dictionary()
	snapshot[WOOD] = 999
	check("mutating the copy does not affect the inventory", _inv.count(WOOD), 4)
