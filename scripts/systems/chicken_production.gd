## Pure production clock for one chicken.
##
## It only answers "has this chicken waited long enough to lay?". It does not
## know about nests, care, friendship or scenes. A controller checks is_ready(),
## asks a nest to lay, and calls take_egg() only when an egg was actually placed.
##
## DEFAULT_LAY_INTERVAL is a placeholder so the skeleton is executable. Tune it
## in the Production design pass instead of baking formulas into Chicken.
class_name ChickenProduction
extends RefCounted

## Emitted on the tick where the clock first becomes ready.
signal became_ready

const DEFAULT_LAY_INTERVAL := 120.0
const MIN_LAY_INTERVAL := 0.001

var lay_interval: float = DEFAULT_LAY_INTERVAL
var elapsed: float = 0.0


func _init(interval_seconds: float = DEFAULT_LAY_INTERVAL) -> void:
	set_interval(interval_seconds)


## Changes the time needed for one egg. Elapsed time is kept and clamped so a
## shorter interval can make the chicken ready without exceeding the clock.
func set_interval(seconds: float) -> void:
	if not _is_finite(seconds) or seconds <= 0.0:
		lay_interval = DEFAULT_LAY_INTERVAL
	else:
		lay_interval = maxf(seconds, MIN_LAY_INTERVAL)
	elapsed = clampf(elapsed, 0.0, lay_interval)


## Advances the clock. Returns true only on the tick that reaches readiness, so
## callers can react once. The rate argument lets a future care/friendship
## system speed up or slow down production without this class knowing why.
func advance(delta: float, rate: float = 1.0) -> bool:
	if not _is_finite(delta) or not _is_finite(rate) or delta <= 0.0 or rate <= 0.0:
		return false
	if is_ready():
		return false
	elapsed = minf(lay_interval, elapsed + delta * rate)
	if is_ready():
		became_ready.emit()
		return true
	return false


## True once one egg is ready and waiting to be placed.
func is_ready() -> bool:
	return elapsed >= lay_interval


## Consumes the ready egg and restarts the clock. Returns false when not ready.
func take_egg() -> bool:
	if not is_ready():
		return false
	elapsed = 0.0
	return true


## Progress toward the next egg, 0..1.
func progress() -> float:
	return clampf(elapsed / lay_interval, 0.0, 1.0)


## Seconds left until the next egg.
func time_left() -> float:
	return maxf(lay_interval - elapsed, 0.0)


func reset() -> void:
	elapsed = 0.0


func to_dictionary() -> Dictionary:
	return {
		"lay_interval": lay_interval,
		"elapsed": elapsed,
	}


func apply_dictionary(data: Dictionary) -> void:
	if data.has("lay_interval"):
		set_interval(float(data["lay_interval"]))
	if data.has("elapsed"):
		var saved_elapsed := float(data["elapsed"])
		if _is_finite(saved_elapsed):
			elapsed = clampf(saved_elapsed, 0.0, lay_interval)


func _is_finite(value: float) -> bool:
	return not is_nan(value) and not is_inf(value)
