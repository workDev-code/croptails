## Balance rules for the simplified Stardew-style Chicken MVP.
##
## Pure constants and helpers only: no nodes, timers or saved state. Each
## chicken has a fixed laying cycle; feeding and petting are simple daily care
## flags that never change production.
class_name ChickenRules
extends RefCounted

const CARE_REACH := 30.0
const CARE_ORDER: Array[StringName] = [&"feed", &"pet"]
const CARE_LABELS := {
	&"feed": "Feed",
	&"pet": "Pet",
}
const CARE_KEY_LABELS := {
	&"feed": "F",
	&"pet": "E",
}

## Stable twelve-bird roster. Names follow the approved preview mock; lay
## intervals are real-game fixed cycles per chicken (165-210 s).
const ROSTER: Array[Dictionary] = [
	{"id": &"mo", "name": "Mo", "lay_interval": 170.0, "flip": false},
	{"id": &"pip", "name": "Pip", "lay_interval": 190.0, "flip": false},
	{"id": &"coco", "name": "Coco", "lay_interval": 180.0, "flip": false},
	{"id": &"bean", "name": "Bean", "lay_interval": 210.0, "flip": false},
	{"id": &"dot", "name": "Dot", "lay_interval": 175.0, "flip": false},
	{"id": &"ember", "name": "Ember", "lay_interval": 185.0, "flip": false},
	{"id": &"fig", "name": "Fig", "lay_interval": 165.0, "flip": false},
	{"id": &"gus", "name": "Gus", "lay_interval": 195.0, "flip": false},
	{"id": &"hazel", "name": "Hazel", "lay_interval": 172.0, "flip": false},
	{"id": &"ivy", "name": "Ivy", "lay_interval": 188.0, "flip": false},
	{"id": &"juniper", "name": "Juniper", "lay_interval": 178.0, "flip": false},
	{"id": &"kiwi", "name": "Kiwi", "lay_interval": 182.0, "flip": false},
]


static func format_time(seconds: float) -> String:
	var total := maxi(0, int(ceil(seconds)))
	return "%02d:%02d" % [total / 60, total % 60]


static func roster_index_for_node(node_name: String) -> int:
	if node_name == "Chicken":
		return 0
	if not node_name.begins_with("Chicken"):
		return -1
	var suffix := node_name.substr(7)
	if not suffix.is_valid_int():
		return -1
	var number := int(suffix)
	if number < 2 or number > ROSTER.size():
		return -1
	return number - 1


static func roster_entry(index: int) -> Dictionary:
	if index < 0 or index >= ROSTER.size():
		return {}
	return ROSTER[index]
