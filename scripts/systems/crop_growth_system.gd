## Drives every planted crop from one clock.
##
## Owns the list of CropInstance objects and the pause / time-multiplier / offline
## policy. It never draws anything and never touches Inventory, so the growth
## rules can be unit-tested headless with no scene at all.
##
## Timing model, deliberately explicit:
##   - `delta` passed to tick() is REAL seconds.
##   - time_scale multiplies how much crop-time those real seconds buy. That is
##     the debug "make it fast" knob, and it is capped so a typo cannot hang a
##     frame.
##   - water multiplies growth speed (not the clock), so it also shortens the
##     remaining time shown to the player.
class_name CropGrowthSystem
extends RefCounted

const CropInstanceScript := preload("res://scripts/systems/crop_instance.gd")
const CropDataScript := preload("res://scripts/systems/crop_data.gd")

## Prototype cap. Longer gaps are treated as "the player was away for a while,
## not for a month"; real saves will want to revisit this.
const MAX_OFFLINE_SECONDS := 8.0 * 3600.0

## Upper bound on the debug multiplier. A stray 1e6 would make one frame advance
## the whole crop and skip every stage transition.
const MAX_TIME_SCALE := 1000.0

signal crop_planted(crop_id: StringName)
signal stage_changed(crop_id: StringName, from: int, to: int)
signal crop_ready(crop_id: StringName)
signal crop_harvested(crop_id: StringName, item_id: StringName, amount: int)
signal crops_changed()

var time_scale := 1.0
var paused := false

var _instances: Array = []

# --- queries ----------------------------------------------------------------

func crop_count() -> int:
	return _instances.size()


## Snapshot copy: callers cannot add or remove crops by mutating the result.
func get_instances() -> Array:
	return _instances.duplicate()


func get_instance(index: int):
	if index < 0 or index >= _instances.size():
		return null
	return _instances[index]


func ready_count() -> int:
	var n := 0
	for instance in _instances:
		if instance.is_ready():
			n += 1
	return n


# --- actions ----------------------------------------------------------------

## Plants one crop. Returns the new instance, or null when the data cannot be
## grown (no art) or is malformed. The caller owns the seed cost; this system
## does not touch Inventory.
func plant(crop_data: CropDataScript):
	if crop_data == null:
		return null
	if not crop_data.is_plantable():
		push_warning("CropGrowthSystem: refusing to plant '%s' (not plantable)" % crop_data.id)
		return null

	var instance = CropInstanceScript.new()
	if not instance.setup(crop_data):
		return null
	_instances.append(instance)
	crop_planted.emit(instance.crop_id)
	crops_changed.emit()
	return instance


## Removes a ready crop and returns its yield description. The item is NOT put
## into Inventory - the test room shows it only.
func harvest(index: int) -> Dictionary:
	var instance = get_instance(index)
	if instance == null:
		return {"ok": false, "reason": "no_such_crop"}

	var result: Dictionary = instance.harvest()
	if not result.ok:
		return result

	crop_harvested.emit(result.crop_id, result.item_id, result.amount)
	_instances.remove_at(index)
	crops_changed.emit()
	return result


## Clears every planted crop. Debug-room convenience; not a save/load operation.
func clear() -> void:
	_instances.clear()
	crops_changed.emit()


func set_paused(value: bool) -> void:
	paused = value


func set_time_scale(value: float) -> void:
	time_scale = clampf(value, 0.0, MAX_TIME_SCALE)


## One frame (or one simulated day) of growth. `real_delta` is real seconds.
## Returns every event produced, in order, so a caller can log them.
func tick(real_delta: float) -> Array[Dictionary]:
	if paused or real_delta <= 0.0 or _instances.is_empty():
		return []

	var events: Array[Dictionary] = []
	var scaled := real_delta * time_scale
	for instance in _instances.duplicate():
		var crop_events: Array[Dictionary] = instance.advance(scaled)
		_emit(instance, crop_events, events)
	return events


## Replays elapsed real time as if the game had been left running, capped at
## MAX_OFFLINE_SECONDS so a wrong system clock cannot mature everything at once.
##
## Returns the events plus the two numbers that matter for a report:
## seconds applied after the cap, and whether the cap actually bit.
func simulate_offline(real_seconds: float) -> Dictionary:
	var applied := clampf(real_seconds, 0.0, MAX_OFFLINE_SECONDS)
	var events: Array[Dictionary] = []
	if not paused and applied > 0.0:
		events = tick(applied)
	return {
		"requested_seconds": real_seconds,
		"applied_seconds": applied,
		"capped": real_seconds > MAX_OFFLINE_SECONDS,
		"events": events,
	}


# --- internals --------------------------------------------------------------

func _emit(instance, crop_events: Array[Dictionary], sink: Array[Dictionary]) -> void:
	for event in crop_events:
		sink.append(event)
		match event.type:
			&"stage":
				stage_changed.emit(instance.crop_id, event.from, event.to)
			&"ready":
				crop_ready.emit(instance.crop_id)
	if not crop_events.is_empty():
		crops_changed.emit()
