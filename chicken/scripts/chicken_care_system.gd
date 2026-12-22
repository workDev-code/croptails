## Simple daily care for one chicken: feed once and pet once per day.
##
## The MVP has no needs, condition, bond points or penalties. Care only sets the
## friendly "Today's care" flags shown on the panel; production is untouched.
class_name ChickenCareSystem
extends RefCounted

const Rules := preload("res://chicken/scripts/chicken_rules.gd")


func apply(state: ChickenState, action: StringName) -> Dictionary:
	if state == null:
		return _fail("No chicken selected")
	if not Rules.CARE_ORDER.has(action):
		return _fail("Unknown care action")
	if action == &"feed":
		if state.fed_today:
			return _fail("%s already fed today" % _name_of(state))
		state.set_fed_today(true)
		return _ok(action, "%s ate some grain" % _name_of(state))
	if state.petted_today:
		return _fail("%s already got a pet today" % _name_of(state))
	state.set_petted_today(true)
	return _ok(action, "%s enjoyed the pet" % _name_of(state))


func reset_daily_care(state: ChickenState) -> void:
	if state != null:
		state.reset_daily_care()


func can_care(state: ChickenState, action: StringName) -> bool:
	if state == null or not Rules.CARE_ORDER.has(action):
		return false
	if action == &"feed":
		return not state.fed_today
	return not state.petted_today


func _ok(action: StringName, message: String) -> Dictionary:
	return {"ok": true, "reason": "", "message": message, "action": action}


func _fail(message: String) -> Dictionary:
	return {"ok": false, "reason": message, "message": message, "action": &""}


func _name_of(state: ChickenState) -> String:
	return state.display_name if not state.display_name.is_empty() else String(state.chicken_id)
