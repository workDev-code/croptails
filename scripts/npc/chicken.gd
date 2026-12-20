## A chicken NPC. Alternates between standing still and wandering in a random
## direction. Two shared animations, "idle" and "walk"; facing only drives flip_h.
##
## Movement is timer-based: PAUSE for a random time, then MOVE in a random
## direction at this chicken's own speed for a random time. A move ends early
## when the chicken bumps into something (wall, tree, rock).
##
## Leash: when the parent is a ChickenArea, the chicken stays inside its bounds.
## Soft leash: outside the bounds it heads for the centre instead of a random
## direction, and a move in progress ends. Hard leash: after each physics step,
## a position still outside is clamped back in. The hard leash should be rare;
## clamp_count records how often it fires.
class_name Chicken
extends CharacterBody2D

const ChickenStateScript := preload("res://scripts/npc/chicken_state.gd")
const ChickenProductionScript := preload("res://scripts/systems/chicken_production.gd")

enum Facing { DOWN, UP, LEFT, RIGHT }
enum Mode { PAUSE, MOVE }

const IDLE := &"idle"
const WALK := &"walk"
## Below this speed the chicken counts as standing still for facing purposes.
const FACING_DEADZONE := 0.1

## Each chicken gets its own speed, drawn once when it is created, in pixels per
## second. The player walks at 90, so these look like a stroll.
const SPEED_RANGE := Vector2(14.0, 26.0)
## Bounds for a chicken's own pause window, in seconds. Each chicken picks its
## own window once at creation so the flock does not breathe in lockstep.
const PAUSE_RANGE := Vector2(0.8, 3.5)
## Random walk duration, as (min, max) seconds.
const MOVE_DURATION := Vector2(0.5, 1.5)
## Simple anti-stacking: when picking a direction, try this many random ones and
## reject any that would bring the chicken within CROWD_RADIUS of a neighbour
## that is currently further away.
const CROWD_RADIUS := 12.0
const CROWD_LOOKAHEAD := 12.0
const DIRECTION_TRIES := 6

var facing: Facing = Facing.DOWN
var mode: Mode = Mode.PAUSE
## Seconds left in the current mode.
var time_left: float = 0.0
## This chicken's own walking speed. Fixed for its whole life.
var speed: float = 0.0
## This chicken's own pause window (min, max seconds), fixed for its whole life.
var pause_duration := Vector2(1.0, 3.0)
var rng := RandomNumberGenerator.new()
## The ChickenArea this chicken belongs to, or null (then it wanders unleashed).
var area: ChickenArea = null
## How many physics steps needed the hard leash.
var clamp_count: int = 0

## Stable id used when saved content needs to find this chicken. Empty means
## fall back to the node name until a save/placement system assigns one.
@export var chicken_id: StringName = &""
## Optional player-facing name. Empty means use the scene node name for now.
@export var chicken_name: String = ""

## Per-chicken identity, needs, condition and friendship. Systems read and
## mutate this object; Chicken itself does not simulate those values yet.
var state: ChickenStateScript = ChickenStateScript.new()
## Per-chicken laying clock. It is attached but not ticked until a production
## controller connects it to a nest.
var production: ChickenProductionScript = ChickenProductionScript.new()

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("chicken")
	state.chicken_id = chicken_id if chicken_id != &"" else StringName(name)
	var trimmed_name := chicken_name.strip_edges()
	state.display_name = trimmed_name if not trimmed_name.is_empty() else String(name)
	rng.randomize()
	speed = rng.randf_range(SPEED_RANGE.x, SPEED_RANGE.y)
	pause_duration = _roll_pause_duration()
	area = get_parent() as ChickenArea
	if area == null:
		push_warning("Chicken '%s' is not under a ChickenArea; it will wander unleashed." % name)
	start_pausing()


func _physics_process(delta: float) -> void:
	time_left -= delta
	match mode:
		Mode.PAUSE:
			if time_left <= 0.0:
				start_moving(pick_direction())
		Mode.MOVE:
			move_and_slide()
			enforce_hard_leash()
			if get_slide_collision_count() > 0 or time_left <= 0.0 or is_leaving_area():
				start_pausing()


## True when the chicken has an area and its position is outside the bounds.
func is_outside_area() -> bool:
	return area != null and not area.contains(position)


## True when a move in `direction` at this chicken's speed for the longest
## possible MOVE would leave the bounds. Checks the far point of the straight
## path; the chicken stops on the first edge it meets, so this is conservative.
func would_leave_area(direction: Vector2) -> bool:
	if area == null or direction.is_zero_approx():
		return false
	var far := position + direction.normalized() * speed * MOVE_DURATION.y
	return not area.contains(far)


## True when the chicken is outside the bounds AND still moving further out.
## A chicken outside that is heading back in keeps its move, so the soft leash
## can actually bring it home.
func is_leaving_area() -> bool:
	if not is_outside_area():
		return false
	return velocity.dot(area.center() - position) < 0.0


## Last-resort clamp. Works in the area's local space, which is this node's parent.
func enforce_hard_leash() -> void:
	if area == null or area.contains(position):
		return
	position = area.clamp_point(position)
	clamp_count += 1


## Stands still for a random time, with zero velocity and the idle animation.
func start_pausing() -> void:
	mode = Mode.PAUSE
	velocity = Vector2.ZERO
	time_left = rng.randf_range(pause_duration.x, pause_duration.y)
	play_animation(IDLE)


## Walks in `direction` (any length; only its direction is used) at this
## chicken's speed.
func start_moving(direction: Vector2) -> void:
	if is_outside_area() or would_leave_area(direction):
		# Leash: head for the centre instead, so the move cannot carry the chicken
		# past the bounds before the hard clamp would catch it.
		direction = area.center() - position
	if direction.is_zero_approx():
		return
	mode = Mode.MOVE
	velocity = direction.normalized() * speed
	time_left = rng.randf_range(MOVE_DURATION.x, MOVE_DURATION.y)
	set_facing_from_velocity(velocity)
	play_animation(WALK)


func _roll_pause_duration() -> Vector2:
	var centre := rng.randf_range(PAUSE_RANGE.x + 0.5, PAUSE_RANGE.y - 0.5)
	var half := rng.randf_range(0.2, 0.8)
	return Vector2(maxf(PAUSE_RANGE.x, centre - half), minf(PAUSE_RANGE.y, centre + half))


func random_direction() -> Vector2:
	return Vector2.RIGHT.rotated(rng.randf() * TAU)


## Random direction with simple rejection: tries a few random directions and
## skips any that would crowd a neighbour or leave the area. Falls back to the
## last candidate, so the chicken always moves ("hạn chế", not "không bao giờ").
func pick_direction() -> Vector2:
	var candidate := random_direction()
	for i in DIRECTION_TRIES:
		candidate = random_direction()
		if not would_crowd(candidate) and not would_leave_area(candidate):
			return candidate
	return candidate


## True when walking the whole possible move in `direction` would newly bring
## this chicken within CROWD_RADIUS of another chicken in the same area.
## Samples along the straight path, not a force field: simple rejection only.
func would_crowd(direction: Vector2) -> bool:
	var parent := get_parent()
	if parent == null:
		return false
	var step := direction.normalized() * CROWD_LOOKAHEAD
	var steps := maxi(1, int(ceil(speed * MOVE_DURATION.y / CROWD_LOOKAHEAD)))
	for sibling in parent.get_children():
		if sibling == self or not (sibling is Chicken):
			continue
		var other := sibling as Chicken
		if position.distance_to(other.position) < CROWD_RADIUS:
			continue  # already close; this move is not what caused it
		for k in range(1, steps + 1):
			if (position + step * k).distance_to(other.position) < CROWD_RADIUS:
				return true
	return false


## Sets facing from a movement vector. Keeps the previous facing for near-zero input.
func set_facing_from_velocity(v: Vector2) -> void:
	if v.length() <= FACING_DEADZONE:
		return
	if absf(v.x) >= absf(v.y):
		facing = Facing.RIGHT if v.x > 0.0 else Facing.LEFT
	else:
		facing = Facing.DOWN if v.y > 0.0 else Facing.UP


## Plays a shared animation and applies the facing as a mirror.
func play_animation(anim: StringName) -> void:
	animated_sprite.flip_h = facing == Facing.LEFT
	if animated_sprite.animation != anim:
		animated_sprite.play(anim)
