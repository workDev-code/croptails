## Connects per-chicken production clocks to one nest.
##
## A chicken only resets its clock after ChickenNest.lay_egg() succeeds. When
## the nest is full, ready clocks stay at their cap so no progress is lost.
class_name ChickenProductionSystem
extends RefCounted

const Rules := preload("res://scripts/systems/chicken_rules.gd")

signal egg_laid(clock: ChickenProduction, egg: Collectable)

var nest: ChickenNest = null
var _clocks: Array[ChickenProduction] = []
## Total eggs successfully placed in the nest by this system.
var total_laid: int = 0


func _init(target_nest: ChickenNest = null) -> void:
	nest = target_nest


func attach(clock: ChickenProduction) -> void:
	if clock != null and not _clocks.has(clock):
		_clocks.append(clock)


func detach(clock: ChickenProduction) -> void:
	_clocks.erase(clock)


func clocks() -> Array[ChickenProduction]:
	return _clocks.duplicate()


## Ticks every clock with the same real elapsed time and immediately tries to
## place ready eggs in roster order. Condition and Friendship do not modify
## production. Returns the number of eggs laid during this tick.
func tick(delta: float) -> int:
	if not _is_finite(delta) or delta <= 0.0:
		return 0
	for clock in _clocks:
		clock.advance(delta)
	return place_ready()


## Places eggs for clocks already at ready, without advancing time.
func place_ready() -> int:
	var laid := 0
	if nest == null:
		return 0
	for clock in _clocks:
		if not nest.has_space():
			break
		if not clock.is_ready():
			continue
		var egg := nest.lay_egg()
		if egg == null:
			continue
		if clock.take_egg():
			laid += 1
			total_laid += 1
			egg_laid.emit(clock, egg)
	return laid


func ready_count() -> int:
	var count := 0
	for clock in _clocks:
		if clock.is_ready():
			count += 1
	return count


## True when the nest is full and at least one hen is waiting to lay.
func is_holding_ready() -> bool:
	return nest != null and not nest.has_space() and ready_count() > 0


func _is_finite(value: float) -> bool:
	return not is_nan(value) and not is_inf(value)
