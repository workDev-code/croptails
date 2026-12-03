## Metadata for one kind of crop: what it looks like while it grows, how long
## each stage takes, and which items it consumes and returns.
##
## Like ItemData this is a *description*, not behaviour. Growing a plant belongs
## to CropPlot; this resource only answers "what do I draw at stage N" and "what
## do I get when I harvest".
##
## Convention: one crop is one folder under res://resources/crops/<crop_id>/ and
## that folder holds exactly one CropData file named after the folder.
class_name CropData
extends Resource

## Only for the Category enum values. Preloaded rather than referenced through
## the class_name so a bare `godot --script` run on a fresh clone still parses.
const ItemDataScript := preload("res://scripts/systems/item_data.gd")

## Stable identifier, also the folder name. Shared with save files, so never
## rename one once it can be written to a save.
@export var id: StringName = &""

## Name for tooltips and the shop later.
@export var display_name: String = ""

## Inventory id consumed when the player plants this crop.
@export var seed_id: StringName = &""

## Inventory id granted when the plot is harvested.
@export var harvest_id: StringName = &""

## One sprite per growth stage, in order. The last entry is the ripe plant.
##
## Typed `Array[Texture2D]` rather than `Array[Resource]`: the elements really
## are textures, and Godot stores native-class typed arrays in a .tres without
## the script-class cache problem that affects `Array[SomeScriptClass]`.
##
## Empty is allowed and means "art not made yet". Such a record is still
## `is_valid()` so a designer can land the data first, but `is_plantable()` is
## false so no plot can start with nothing to draw.
@export var stages: Array[Texture2D] = []

## Seconds spent in stage i before moving to stage i + 1, so there is one entry
## fewer than `stages`: the final stage has no timer, it is already ripe.
## Watering scales these down later; CropPlot will own that rule.
@export var stage_seconds: Array[float] = []

## How many units of `harvest_id` one harvest grants.
@export var yield_amount: int = 1


## Data coherence only: ids, numbers, and the shape of the two arrays.
##
## Deliberately does NOT check that seed_id/harvest_id exist as items and have
## the right category - that needs an ItemDB, and this resource must not import
## one. Use get_link_error() for that half.
func get_validation_error() -> String:
	if String(id).strip_edges().is_empty():
		return "id is empty"
	if String(id) != String(id).strip_edges():
		return "id '%s' has leading or trailing whitespace" % id
	if display_name.strip_edges().is_empty():
		return "display_name is empty for '%s'" % id
	if String(seed_id).strip_edges().is_empty():
		return "seed_id is empty for '%s'" % id
	if String(harvest_id).strip_edges().is_empty():
		return "harvest_id is empty for '%s'" % id
	if yield_amount < 1:
		return "yield_amount must be >= 1 for '%s'" % id

	if stages.is_empty():
		# An art-pending crop must not carry a schedule: timings without sprites
		# would grow an invisible plant. Keeping this branch early means the
		# `stages.size() - 1` arithmetic below never runs on an empty array.
		if not stage_seconds.is_empty():
			return "stage_seconds has %d entries but stages is empty for '%s'" % [
				stage_seconds.size(), id
			]
		return ""

	if stage_seconds.size() != stages.size() - 1:
		return "stage_seconds has %d entries but stages has %d (want %d) for '%s'" % [
			stage_seconds.size(), stages.size(), stages.size() - 1, id
		]
	for i in stages.size():
		if stages[i] == null:
			return "stages[%d] is null for '%s'" % [i, id]
	for i in stage_seconds.size():
		if stage_seconds[i] <= 0.0:
			return "stage_seconds[%d] must be > 0 for '%s'" % [i, id]
	return ""


## True when the record is coherent. An art-pending crop counts as valid: the
## data is not wrong, the art simply does not exist yet.
func is_valid() -> bool:
	return get_validation_error().is_empty()


## True only when the crop can actually be planted: valid AND every stage has a
## sprite to draw.
func is_plantable() -> bool:
	return is_valid() and has_art()


func has_art() -> bool:
	return not stages.is_empty()


## Total seconds from planting to ripe, for tooltips and tests.
func total_seconds() -> float:
	var sum := 0.0
	for seconds in stage_seconds:
		sum += seconds
	return sum


## Cross-registry half of validation: `seed_id` must name an ItemData in the
## SEED category and `harvest_id` one in CROP.
##
## `item_db` is intentionally untyped. CropData must not import ItemDB (that
## would couple the two registries), and every ItemDB-shaped object here only
## needs get_item_data(). Returns "" when both links resolve.
func get_link_error(item_db) -> String:
	if item_db == null:
		return "no item database supplied for '%s'" % id

	var seed = item_db.get_item_data(seed_id)
	if seed == null:
		return "seed_id '%s' has no ItemData for '%s'" % [seed_id, id]
	if seed.category != ItemDataScript.Category.SEED:
		return "seed_id '%s' is not category SEED for '%s'" % [seed_id, id]

	var harvest = item_db.get_item_data(harvest_id)
	if harvest == null:
		return "harvest_id '%s' has no ItemData for '%s'" % [harvest_id, id]
	if harvest.category != ItemDataScript.Category.CROP:
		return "harvest_id '%s' is not category CROP for '%s'" % [harvest_id, id]

	return ""
