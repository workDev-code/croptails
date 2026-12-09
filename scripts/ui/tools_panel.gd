## Hotbar of the three farming tools. Shows which tool the player holds.
##
## Styling lives in resources/ui/game_theme.tres, not in code:
##   - "ToolSlot" (type variation)          : the normal slot look
##   - "ToolSlotSelected" (type variation)  : applied to the selected slot
## Change the look by editing the theme, not this script.
##
## The panel never reads Player state directly on its own; it asks the player
## once for the current tool and then listens to tool_changed.
class_name ToolsPanel
extends PanelContainer

const SLOT_SIZE := Vector2(28, 28)
const ICON_SIZE := Vector2(16, 16)

## Ordered to match the number keys 1 / 2 / 3 and PlayerConstants.Tool.
const TOOL_ORDER: Array[PlayerConstants.Tool] = [
	PlayerConstants.Tool.CHOPPING,
	PlayerConstants.Tool.TILLING,
	PlayerConstants.Tool.WATERING,
]
## Item ids that supply each slot's icon, in TOOL_ORDER.
const TOOL_ITEM_IDS: Array[StringName] = [&"axe", &"hoe", &"watering_can"]

const ItemDBScript := preload("res://scripts/systems/item_db.gd")

var _slots: Dictionary = {}  # PlayerConstants.Tool -> PanelContainer
var _selected: PlayerConstants.Tool = PlayerConstants.Tool.TILLING
var _db: RefCounted


func _ready() -> void:
	_build()


## Connects to the player. Safe to call once after the panel is in the tree.
func bind_player(player: Player) -> void:
	if player == null:
		return
	if not player.tool_changed.is_connected(_on_tool_changed):
		player.tool_changed.connect(_on_tool_changed)
	show_selected(player.selected_tool)


func show_selected(tool: PlayerConstants.Tool) -> void:
	_selected = tool
	for key in _slots:
		var slot: PanelContainer = _slots[key]
		slot.theme_type_variation = &"ToolSlotSelected" if key == tool else &"ToolSlot"


func selected_tool() -> PlayerConstants.Tool:
	return _selected


func slot_count() -> int:
	return _slots.size()


func _build() -> void:
	var row := HBoxContainer.new()
	row.name = "Row"
	row.add_theme_constant_override("separation", 4)
	add_child(row)

	_db = ItemDBScript.new()
	_db.load_default_catalog()

	for i in TOOL_ORDER.size():
		var tool: PlayerConstants.Tool = TOOL_ORDER[i]
		row.add_child(_make_slot(tool, i))
	show_selected(_selected)


func _make_slot(tool: PlayerConstants.Tool, index: int) -> PanelContainer:
	var slot := PanelContainer.new()
	slot.name = "Slot%d" % (index + 1)
	slot.theme_type_variation = &"ToolSlot"
	slot.custom_minimum_size = SLOT_SIZE

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = ICON_SIZE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _icon_for(TOOL_ITEM_IDS[index])
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(icon)

	var key := Label.new()
	key.name = "Key"
	key.text = str(index + 1)
	key.add_theme_font_size_override("font_size", 7)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(key)

	_slots[tool] = slot
	return slot


func _icon_for(item_id: StringName) -> Texture2D:
	var data = _db.get_item_data(item_id)
	if data == null:
		push_warning("ToolsPanel: no item data for '%s'" % item_id)
		return null
	return data.icon


func _on_tool_changed(tool: PlayerConstants.Tool) -> void:
	show_selected(tool)
