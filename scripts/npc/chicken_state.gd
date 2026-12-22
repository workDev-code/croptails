## Runtime state of one individual chicken.
##
## Persistence-friendly identity and simple daily care flags. Needs, Condition,
## Friendship and Personality were intentionally removed from the Chicken MVP.
## Kept as RefCounted, one instance per Chicken, not an autoload and not a shared
## Resource.
class_name ChickenState
extends RefCounted

## Emitted when one logical field changes: &"fed_today" or &"petted_today".
signal changed(property: StringName)

## Stable save id for this chicken. Chicken fills a fallback from its node name
## until saved content provides a real id.
var chicken_id: StringName = &""
## Player-facing name. Empty until named or filled by Chicken from its node.
var display_name: String = ""
## Simple "Today's care" flags. They do not affect production or happiness.
var fed_today: bool = false
var petted_today: bool = false


func set_fed_today(value: bool) -> void:
	if fed_today == value:
		return
	fed_today = value
	changed.emit(&"fed_today")


func set_petted_today(value: bool) -> void:
	if petted_today == value:
		return
	petted_today = value
	changed.emit(&"petted_today")


## Clears both care flags for a new day. Production is unaffected.
func reset_daily_care() -> void:
	set_fed_today(false)
	set_petted_today(false)


## Plain dictionary ready for JSON storage.
func to_dictionary() -> Dictionary:
	return {
		"chicken_id": String(chicken_id),
		"display_name": display_name,
		"fed_today": fed_today,
		"petted_today": petted_today,
	}


## Replaces this object's values from a saved dictionary. Missing fields keep
## their current values; invalid flag values are ignored.
func apply_dictionary(data: Dictionary) -> void:
	if data.has("chicken_id"):
		chicken_id = StringName(str(data["chicken_id"]))
	if data.has("display_name"):
		display_name = str(data["display_name"])
	if data.has("fed_today") and data["fed_today"] is bool:
		set_fed_today(data["fed_today"])
	if data.has("petted_today") and data["petted_today"] is bool:
		set_petted_today(data["petted_today"])
