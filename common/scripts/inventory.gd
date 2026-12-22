## Item storage for the player.
##
## A plain id -> count map. Items are identified by StringName so new content
## needs no code change, and a save file can store the ids verbatim.
##
## Deliberately has no capacity limit yet: the crop loop does not need one, and
## adding one now would force every caller to handle a partial-add result.
## add() already returns the leftover amount so a limit can be introduced later
## without changing call sites.
##
## Kept as a RefCounted owned by whoever needs it, not an autoload, so test cases
## start from an empty inventory without global state leaking between them.
class_name Inventory
extends RefCounted

## Emitted after a successful change. `total` is the new count for `id`, and is
## 0 when the last item of that type was removed.
signal changed(id: StringName, total: int)

var _items: Dictionary[StringName, int] = {}


## Adds `amount` of `id`. Returns how many could not be stored (always 0 while
## there is no capacity limit).
func add(id: StringName, amount: int = 1) -> int:
	if not _is_valid_request(id, amount):
		return 0
	var total: int = _items.get(id, 0) + amount
	_items[id] = total
	changed.emit(id, total)
	return 0


## Current stack size of `id`; 0 when absent.
func count(id: StringName) -> int:
	return _items.get(id, 0)


## True when at least `amount` of `id` is stored.
func has(id: StringName, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	return count(id) >= amount


## Removes `amount` of `id`. All or nothing: if the stack is too small nothing
## changes and the call returns false.
func remove(id: StringName, amount: int = 1) -> bool:
	if not _is_valid_request(id, amount):
		return false
	var current := count(id)
	if current < amount:
		return false

	var remaining := current - amount
	if remaining == 0:
		_items.erase(id)
	else:
		_items[id] = remaining
	changed.emit(id, remaining)
	return true


## Overwrites the stack size of `id`. Intended for loading a save file; use
## add()/remove() for gameplay so the change is always relative and validated.
func set_amount(id: StringName, amount: int) -> void:
	if id == &"":
		return
	if amount <= 0:
		if _items.erase(id):
			changed.emit(id, 0)
		return
	_items[id] = amount
	changed.emit(id, amount)


## Drops everything.
func clear() -> void:
	if _items.is_empty():
		return
	var cleared_ids: Array[StringName] = []
	cleared_ids.assign(_items.keys())
	_items.clear()
	for id in cleared_ids:
		changed.emit(id, 0)


## Number of distinct item types stored.
func slot_count() -> int:
	return _items.size()


func is_empty() -> bool:
	return _items.is_empty()


## Copy of the backing map, safe for the caller to keep or mutate.
func to_dictionary() -> Dictionary[StringName, int]:
	return _items.duplicate()


func _is_valid_request(id: StringName, amount: int) -> bool:
	if id == &"":
		push_warning("Inventory: empty item id ignored")
		return false
	if amount <= 0:
		return false
	return true
