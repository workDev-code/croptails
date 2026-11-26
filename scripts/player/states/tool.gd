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

## Reach of a tool swing, measured from the player to the tree TRUNK.
## 24 px ~= 1.5 tiles: close enough to read as "touching the tree".
const TOOL_REACH: float = 24.0
## Max lateral offset from the swing direction. A quarter tile keeps the swing
## aimed in front of the player instead of sweeping a wide arc sideways.
const TOOL_SIDE_TOLERANCE: float = 10.0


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
	match locked_tool:
		PlayerConstants.Tool.CHOPPING:
			_try_chop_tree(player)
		_:
			# TILLING / WATERING: no world effect implemented yet.
			pass


func _try_chop_tree(player: Player) -> void:
	var facing_vector := Vector2.ZERO
	match locked_facing:
		PlayerConstants.Facing.FRONT:
			facing_vector = Vector2.DOWN
		PlayerConstants.Facing.BACK:
			facing_vector = Vector2.UP
		PlayerConstants.Facing.LEFT:
			facing_vector = Vector2.LEFT
		PlayerConstants.Facing.RIGHT:
			facing_vector = Vector2.RIGHT

	var closest_tree: BaseTree = null
	var closest_distance := INF
	for node in player.get_tree().get_nodes_in_group("tree"):
		var tree := node as BaseTree
		if tree == null or tree.is_queued_for_deletion():
			continue
		# Stumps stay in the group so they can still block movement, but they
		# are no longer a chopping target.
		if tree.is_stump:
			continue

		# Measure to the trunk, not the sprite origin. The origin sits in the
		# middle of the canopy 16 px above the ground, so distance from it would
		# make a player standing at the trunk read as "beside the tree".
		var offset: Vector2 = tree.get_trunk_position() - player.global_position
		var forward_distance: float = offset.dot(facing_vector)
		var side_distance: float = absf(offset.cross(facing_vector))
		if forward_distance < 0.0 or forward_distance > TOOL_REACH or side_distance > TOOL_SIDE_TOLERANCE:
			continue
		if forward_distance < closest_distance:
			closest_distance = forward_distance
			closest_tree = tree

	if closest_tree != null:
		print("[AXE] Hit %s" % closest_tree.tree_name)
		closest_tree.take_damage(1)
	else:
		print("[AXE] No tree in front")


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
