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

enum Facing { DOWN, UP, LEFT, RIGHT }
enum Mode { PAUSE, MOVE }

const IDLE := &"idle"
const WALK := &"walk"
## Below this speed the chicken counts as standing still for facing purposes.
const FACING_DEADZONE := 0.1

## Each chicken gets its own speed, drawn once when it is created, in pixels per
## second. The player walks at 90, so these look like a stroll.
const SPEED_RANGE := Vector2(14.0, 26.0)
## Random durations, as (min, max) seconds.
const PAUSE_DURATION := Vector2(1.0, 3.0)
const MOVE_DURATION := Vector2(0.5, 1.5)

var facing: Facing = Facing.DOWN
var mode: Mode = Mode.PAUSE
## Seconds left in the current mode.
var time_left: float = 0.0
## This chicken's own walking speed. Fixed for its whole life.
var speed: float = 0.0
var rng := RandomNumberGenerator.new()
## The ChickenArea this chicken belongs to, or null (then it wanders unleashed).
var area: ChickenArea = null
## How many physics steps needed the hard leash.
var clamp_count: int = 0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	add_to_group("chicken")
	rng.randomize()
	speed = rng.randf_range(SPEED_RANGE.x, SPEED_RANGE.y)
	area = get_parent() as ChickenArea
	if area == null:
		push_warning("Chicken '%s' is not under a ChickenArea; it will wander unleashed." % name)
	start_pausing()


func _physics_process(delta: float) -> void:
	time_left -= delta
	match mode:
		Mode.PAUSE:
			if time_left <= 0.0:
				start_moving(random_direction())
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
	time_left = rng.randf_range(PAUSE_DURATION.x, PAUSE_DURATION.y)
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


func random_direction() -> Vector2:
	return Vector2.RIGHT.rotated(rng.randf() * TAU)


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
