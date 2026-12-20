## Runtime state of one individual chicken.
##
## This is the persistence-friendly data half of the chicken system: identity,
## needs, condition, friendship and personality. It deliberately contains no
## timers or balance formulas. Systems (needs, care, production) read and mutate
## this object and UI can listen to changed().
##
## Kept as RefCounted, one instance per Chicken, not an autoload and not a shared
## Resource. A shared .tres would let one chicken's runtime changes leak into
## every other instance.
class_name ChickenState
extends RefCounted

## Emitted when one logical group of fields changes. The argument is a stable
## property key such as &"needs", &"condition" or &"friendship".
signal changed(property: StringName)

## Basic personality buckets from the WHAT document. Behaviour effects are not
## wired yet; this field makes the per-chicken attribute available to them.
enum Personality {
	CALM,
	CURIOUS,
	ACTIVE,
}

const MIN_NEED := 0.0
const MAX_NEED := 1.0
const MIN_CONDITION := 0.0
const MAX_CONDITION := 1.0
const MIN_FRIENDSHIP := 0
const MAX_FRIENDSHIP := 100

## Stable save id for this chicken. Chicken fills a fallback from its node name
## until saved content provides a real id.
var chicken_id: StringName = &""
## Player-facing name. Empty until named or filled by Chicken from its node.
var display_name: String = ""
var personality: Personality = Personality.CALM

## Overall condition, 0.0 = poor, 1.0 = good. The Needs system will decide how to
## derive it from individual needs; the skeleton only stores it.
var condition: float = MAX_CONDITION

## Friendship with the player, 0..MAX_FRIENDSHIP.
var friendship: int = MIN_FRIENDSHIP

## Need id -> urgency, where 0.0 is fully satisfied and 1.0 is urgent. Kept
## flexible because the exact needs set is a design decision still to settle.
var needs: Dictionary[StringName, float] = {}


## Current urgency for a need; an unset need reads as 0.0.
func get_need(need_id: StringName) -> float:
	return needs.get(need_id, MIN_NEED)


## Sets a need's urgency, clamped to 0..1. Invalid ids and non-finite values are
## ignored. Emits changed only when the stored value really changes.
func set_need(need_id: StringName, value: float) -> void:
	if need_id == &"" or not _is_finite(value):
		return
	var clamped := clampf(value, MIN_NEED, MAX_NEED)
	if needs.has(need_id) and is_equal_approx(needs[need_id], clamped):
		return
	needs[need_id] = clamped
	changed.emit(&"needs")


## Relative change to a need. Creates the need from 0.0 when it does not exist.
func adjust_need(need_id: StringName, delta: float) -> void:
	if need_id == &"" or not _is_finite(delta):
		return
	set_need(need_id, get_need(need_id) + delta)


## Sets the overall condition score, clamped to 0..1.
func set_condition(value: float) -> void:
	if not _is_finite(value):
		return
	var clamped := clampf(value, MIN_CONDITION, MAX_CONDITION)
	if is_equal_approx(condition, clamped):
		return
	condition = clamped
	changed.emit(&"condition")


## Absolute friendship value, clamped to the valid range.
func set_friendship(value: int) -> void:
	var clamped := clampi(value, MIN_FRIENDSHIP, MAX_FRIENDSHIP)
	if friendship == clamped:
		return
	friendship = clamped
	changed.emit(&"friendship")


## Relative friendship change. Care interactions will call this later.
func add_friendship(delta: int) -> void:
	set_friendship(friendship + delta)


## Plain dictionary ready for JSON storage. The needs map is copied, so callers
## may edit the result without mutating this state.
func to_dictionary() -> Dictionary:
	var needs_copy: Dictionary[StringName, float] = {}
	for need_id in needs:
		needs_copy[need_id] = needs[need_id]
	return {
		"chicken_id": String(chicken_id),
		"display_name": display_name,
		"personality": int(personality),
		"condition": condition,
		"friendship": friendship,
		"needs": needs_copy,
	}


## Replaces this object's values from a saved dictionary. Missing fields keep
## their defaults; invalid values are ignored or clamped. String keys are
## accepted so the method works with both to_dictionary() and parsed JSON.
func apply_dictionary(data: Dictionary) -> void:
	if data.has("chicken_id"):
		chicken_id = StringName(str(data["chicken_id"]))
	if data.has("display_name"):
		display_name = str(data["display_name"])
	if data.has("personality"):
		var saved_personality := int(data["personality"])
		if saved_personality >= 0 and saved_personality < Personality.size():
			personality = saved_personality as Personality
	if data.has("condition"):
		var saved_condition := float(data["condition"])
		if _is_finite(saved_condition):
			condition = clampf(saved_condition, MIN_CONDITION, MAX_CONDITION)
	if data.has("friendship"):
		friendship = clampi(int(data["friendship"]), MIN_FRIENDSHIP, MAX_FRIENDSHIP)
	needs.clear()
	var saved_needs: Variant = data.get("needs", {})
	if saved_needs is Dictionary:
		for raw_id in saved_needs:
			var need_id := StringName(str(raw_id))
			var value := float(saved_needs[raw_id])
			if need_id != &"" and _is_finite(value):
				needs[need_id] = clampf(value, MIN_NEED, MAX_NEED)


func _is_finite(value: float) -> bool:
	return not is_nan(value) and not is_inf(value)
