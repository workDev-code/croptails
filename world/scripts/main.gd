## Connects the main world's player controls to its reusable farm.
extends Node2D

## Crop planted when no seed is chosen in the tools panel.
@export var starter_crop_id: StringName = &"wheat"

@onready var _farm: Farm = $YSort/Farmstead/Farm
@onready var _player: Player = $YSort/Player
@onready var _tools_panel: ToolsPanel = $HUD/ToolsPanel


func _ready() -> void:
	_player.farming_tool_used.connect(_on_farming_tool_used)
	_player.interaction_unhandled.connect(_on_interaction_unhandled)
	_tools_panel.bind_player(_player)


func _on_farming_tool_used(tool: PlayerConstants.Tool, direction: Vector2i) -> void:
	var plot := _farm.get_plot_ahead(_player.global_position, direction)
	if tool == PlayerConstants.Tool.TILLING:
		_farm.till(plot)
	elif tool == PlayerConstants.Tool.WATERING:
		_farm.water(plot)


func _on_interaction_unhandled() -> void:
	var direction := PlayerConstants.facing_to_direction(_player.facing)
	var plot := _farm.get_plot_ahead(_player.global_position, direction)
	if plot == null:
		return
	if plot.is_ready():
		var result := _farm.harvest(plot)
		if result.ok:
			print("[FARM] Harvested %d x %s" % [result.amount, result.item_id])
	elif plot.state == CropPlot.State.TILLED:
		var crop_id := _tools_panel.selected_seed()
		if crop_id == &"":
			crop_id = starter_crop_id
		_farm.plant(plot, crop_id)
