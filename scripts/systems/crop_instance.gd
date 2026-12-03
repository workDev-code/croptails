## One planted crop and its growth state.
##
## Pure state + arithmetic: no nodes, no timers, no scene tree. That is what
## makes growth testable without waiting in real time - a test can call
## advance(60.0) and assert exact stage transitions.
##
## CropInstance never reads CropDB or ItemDB. It is handed a CropData and only
## uses the fields that already exist there (stages, stage_seconds,
## yield_amount), so it works for any crop without a list of known ids.
class_name CropInstance
extends RefCounted

const CropDataScript := preload("res://scripts/systems/crop_data.gd")

## Prototype tuning, NOT final balance. Watered crops grow at double rate for a
## fixed budget; both numbers are here so the debug room and tests share one
## source of truth.
const WATER_SPEED_MULTIPLIER := 2.0
const WATER_DURATION_SECONDS := 20.0

## Stage index the crop is showing. `stages.size() - 1` is the ripe sprite, so
## reaching it means "ready" and there is no timer left to run.
var stage_index := 0

## Crop-time spent inside the current stage. Compared against
## `stage_seconds[stage_index]`.
var stage_elapsed := 0.0

## Remaining watered crop-time. Counts down in the same clock the growth uses,
## so at a debug 20x multiplier it also burns 20x faster in real seconds.
var water_remaining := 0.0

## Total crop-time this plant has accumulated, for statistics and debugging.
var total_elapsed := 0.0

var planted := false
var harvested := false

var crop_id: StringName = &""
var data: CropDataScript = null


## Binds this instance to a crop definition. Returns false (and leaves the
## instance unusable) when the data cannot be grown.
func setup(crop_data: CropDataScript) -> bool:
	if crop_data == null:
		return false
	if not crop_data.is_plantable():
		return false
	data = crop_data
	crop_id = crop_data.id
	stage_index = 0
	stage_elapsed = 0.0
	water_remaining = 0.0
	total_elapsed = 0.0
	planted = true
	harvested = false
	return true


# --- queries ----------------------------------------------------------------

func stage_count() -> int:
	return data.stages.size() if data != null else 0


## True once the plant shows the final sprite. Harvest is legal only here.
func is_ready() -> bool:
	if not planted or harvested or data == null:
		return false
	return stage_index >= data.stages.size() - 1


func is_watered() -> bool:
	return water_remaining > 0.0


## 1.0 normally, WATER_SPEED_MULTIPLIER while watered.
func growth_speed() -> float:
	return WATER_SPEED_MULTIPLIER if is_watered() else 1.0


func current_stage_texture() -> Texture2D:
	if data == null or data.stages.is_empty():
		return null
	return data.stages[clampi(stage_index, 0, data.stages.size() - 1)]


## Seconds this stage still needs at the current speed. 0 when ready.
func stage_remaining() -> float:
	if is_ready() or data == null:
		return 0.0
	var left := _stage_duration(stage_index) - stage_elapsed
	return maxf(0.0, left) / growth_speed()


## 0..1 within the current stage, for a per-stage bar.
func progress_in_stage() -> float:
	if is_ready() or data == null:
		return 1.0
	var duration := _stage_duration(stage_index)
	if duration <= 0.0:
		return 1.0
	return clampf(stage_elapsed / duration, 0.0, 1.0)


## 0..1 across the whole crop, for the main progress bar.
func progress_total() -> float:
	if data == null:
		return 0.0
	if is_ready():
		return 1.0
	var total := data.total_seconds()
	if total <= 0.0:
		return 1.0
	var done := 0.0
	for i in stage_index:
		done += data.stage_seconds[i]
	done += clampf(stage_elapsed, 0.0, _stage_duration(stage_index))
	return clampf(done / total, 0.0, 1.0)


## Real seconds until ripe, assuming the current water state is not refreshed.
## Computed by walking the same rules advance() uses, so the number on screen
## and the number of seconds actually waited agree.
func remaining_seconds() -> float:
	if data == null or is_ready():
		return 0.0

	var crop_left := maxf(0.0, _stage_duration(stage_index) - stage_elapsed)
	for i in range(stage_index + 1, data.stages.size() - 1):
		crop_left += data.stage_seconds[i]

	var real := 0.0
	if water_remaining > 0.0 and crop_left > 0.0:
		var boosted := minf(water_remaining, crop_left)
		real += boosted / WATER_SPEED_MULTIPLIER
		crop_left -= boosted
	real += crop_left
	return real


# --- actions ----------------------------------------------------------------

## Refreshes the watered window. Refreshing (not stacking) keeps spam-clicking
## from buying unbounded speed; a subsequent water() while still wet does
## nothing, which is the behaviour a tooltip can honestly describe.
func water(duration := WATER_DURATION_SECONDS) -> bool:
	if not planted or harvested or is_ready():
		return false
	if duration <= 0.0:
		return false
	if water_remaining >= duration:
		return false
	water_remaining = duration
	return true


## Advances growth by `delta` real seconds and reports what happened.
##
## Events: `{type = &"stage", from, to}` on each transition and
## `{type = &"ready"}` once the ripe sprite is reached. Stage boundaries and
## water expiry are handled exactly, so a single advance(56.0) produces the same
## result as 56 calls of advance(1.0).
func advance(delta: float) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	if delta <= 0.0 or not planted or harvested or data == null or is_ready():
		return events

	var real_left := delta
	# The crop can never need more than one iteration per stage plus one per
	# water expiry, but a guard keeps a pathological float from spinning.
	var guard := 0
	while real_left > 0.000001 and not is_ready() and guard < 10000:
		guard += 1

		var speed := growth_speed()
		var stage_left := _stage_duration(stage_index) - stage_elapsed
		if stage_left <= 0.000001:
			_promote(events)
			continue

		var crop_time_left := stage_left
		if is_watered():
			crop_time_left = minf(crop_time_left, water_remaining)

		var real_needed := crop_time_left / speed
		var real_spent := minf(real_left, real_needed)
		if real_spent <= 0.0:
			_promote(events)
			continue

		var crop_spent := real_spent * speed
		stage_elapsed += crop_spent
		total_elapsed += crop_spent
		if is_watered():
			water_remaining = maxf(0.0, water_remaining - crop_spent)
		real_left -= real_spent

		if stage_elapsed >= _stage_duration(stage_index) - 0.000001:
			_promote(events)

	return events


## Harvest gate. Refuses while growing; the caller decides where the yield goes
## (this system deliberately does not touch Inventory).
func harvest() -> Dictionary:
	if not is_ready():
		return {"ok": false, "reason": "not_ready", "crop_id": crop_id}
	harvested = true
	return {
		"ok": true,
		"crop_id": crop_id,
		"item_id": data.harvest_id,
		"amount": data.yield_amount,
	}


# --- internals --------------------------------------------------------------

func _stage_duration(index: int) -> float:
	if data == null:
		return 0.0
	if index < 0 or index >= data.stage_seconds.size():
		return 0.0
	return data.stage_seconds[index]


func _promote(events: Array[Dictionary]) -> void:
	if data == null or data.stages.is_empty():
		return
	var from := stage_index
	var last := data.stages.size() - 1
	stage_index = mini(stage_index + 1, last)
	stage_elapsed = 0.0
	if stage_index != from:
		events.append({"type": &"stage", "crop_id": crop_id, "from": from, "to": stage_index})
	if is_ready():
		events.append({"type": &"ready", "crop_id": crop_id})
