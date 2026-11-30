## Metadata for one kind of item: what it is called, how it looks, what it is for.
##
## This is a *description*, not behaviour. Holding an `axe` item does not make
## the player able to chop; the tool system owns that. The two only share an id.
##
## One .tres per item lives in res://resources/items/. Keeping the data in a
## Resource instead of a const dictionary means a designer can add an item in the
## Inspector, and the file diff stays small and reviewable.
class_name ItemData
extends Resource

## Broad grouping used for sorting and for UI filters later. This is deliberately
## NOT the same axis as PlayerConstants.Tool: that enum is "which swing animation
## to play", which is a property of the player, not of an item in a bag.
enum Category {
	MATERIAL,
	TOOL,
	SEED,
	CROP,
	## Anything an animal gives you (eggs, milk). Kept apart from CROP because a
	## UI filter that means "things I grow" must not match an egg.
	PRODUCT,
}

## Stable identifier shared with Inventory and (later) save files. Never rename
## one of these once it can be written to a save; add a new id instead.
@export var id: StringName = &""

## Shown in the HUD. Kept as plain text for now; a translation key can replace it
## when the game is localised.
@export var display_name: String = ""

## Icon, usually an AtlasTexture cut from a shared sheet. The packs are atlases,
## so cropping each icon into its own PNG would duplicate the same pixels many
## times. Sizes vary (7x10 up to 16x15); the HUD scales to its slot.
## Null is allowed and means "art not made yet": the UI draws a placeholder.
@export var icon: Texture2D

## What kind of thing this is, for sorting and filtering. See Category above.
@export var category: Category = Category.MATERIAL


## Returns an empty string when the record is usable, otherwise the reason it is
## not. ItemDB refuses to register anything this rejects, so a half-filled .tres
## fails at load time rather than rendering as a blank HUD slot.
func get_validation_error() -> String:
	if String(id).strip_edges().is_empty():
		return "id is empty"
	if String(id) != String(id).strip_edges():
		return "id '%s' has leading or trailing whitespace" % id
	if display_name.strip_edges().is_empty():
		return "display_name is empty for '%s'" % id
	return ""


func is_valid() -> bool:
	return get_validation_error().is_empty()
