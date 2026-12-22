class_name ToolState
extends NodeState

"""
Tool state behavior.
This state plays one tool animation, applies the effect of the tool that
STARTED the action, then asks the machine to return to Idle.

Action lock:
player.selected_tool may change at any time (keys 1/2/3 stay responsive), but an
in-flight action keeps the tool/facing/animation it was started with.
"""

## Tool that started the current action. Read by the effect, never by input.
var locked_tool: PlayerConstants.Tool
## Facing at swing start, so steering cannot redirect an in-flight hit.
var locked_facing: PlayerConstants.Facing
## Animation this action started; used to ignore foreign animation_finished.
var locked_animation: StringName = &""
var _has_lock: bool = false

func enter() -> void:
	_has_lock = false
	if actor == null:
		return

	actor.velocity = Vector2.ZERO

	var player := actor as Player
	if player == null:
		return

	# LOCK AT INTENT TIME - everything below this line belongs to this action.
	locked_tool = player.selected_tool
	locked_facing = player.facing
	locked_animation = player.get_animation_name(player.get_selected_tool_key())
	_has_lock = true

	if animated_sprite != null:
		animated_sprite.play(locked_animation)
		print("[ANIMATION] Playing: %s" % locked_animation)


func on_animation_finished() -> void:
	if animated_sprite == null or not _has_lock:
		return

	# Only the animation THIS action started may apply its effect. Any other
	# animation (hurt, emote, cutscene) cancels the swing: no damage, but the
	# state must still end or the player would be locked in Tool forever.
	var finished_own_animation := animated_sprite.animation == locked_animation
	if finished_own_animation:
		_has_lock = false # Consume the swing before dispatching the hit.
		print("[ANIMATION] Finished: %s" % animated_sprite.animation)
		var player := actor as Player
		if player != null:
			_apply_locked_effect(player)
	else:
		print("[ANIMATION] Swing cancelled by '%s' - no effect" % animated_sprite.animation)

	if state_machine != null:
		state_machine.change_state(PlayerConstants.State.IDLE)


func exit() -> void:
	# No "release" needed for correctness (enter() always re-locks), but keeping
	# the flag honest lets get_locked_tool_label() report NONE outside an action.
	_has_lock = false
	locked_animation = &""


func get_locked_tool_label() -> String:
	if not _has_lock:
		return "NONE"
	return PlayerConstants.tool_to_label(locked_tool)


func _apply_locked_effect(player: Player) -> void:
	var direction := PlayerConstants.facing_to_direction(locked_facing)
	match locked_tool:
		PlayerConstants.Tool.CHOPPING:
			if player.tool_hitbox != null:
				player.tool_hitbox.perform_attack(Vector2(direction), 1, locked_tool)
		PlayerConstants.Tool.TILLING:
			# The hoe also breaks rocks; the hitbox only reaches receivers that accept it.
			if player.tool_hitbox != null:
				player.tool_hitbox.perform_attack(Vector2(direction), 1, locked_tool)
			player.farming_tool_used.emit(locked_tool, direction)
		PlayerConstants.Tool.WATERING:
			player.farming_tool_used.emit(locked_tool, direction)


func physics_update(_delta: float) -> void:
	if actor == null:
		return
	actor.velocity = Vector2.ZERO

	# Safety net: if the swing animation is replaced by a LOOPING animation
	# (idle/emote), animation_finished never fires and the player would be
	# stuck in Tool forever. Cancel the swing and hand control back.
	if _has_lock and animated_sprite != null:
		if animated_sprite.animation != locked_animation or not animated_sprite.is_playing():
			print("[ANIMATION] Swing interrupted - cancelling")
			_cancel_swing()


func _cancel_swing() -> void:
	_has_lock = false
	locked_animation = &""
	if state_machine != null:
		state_machine.change_state(PlayerConstants.State.IDLE)
