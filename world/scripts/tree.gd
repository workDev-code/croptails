class_name BaseTree
extends StaticBody2D

## Emitted once, the moment the tree turns into a stump.
signal chopped(tree: BaseTree)

## The tree sprite is 16x32 and centred, so the node origin sits in the middle
## of the canopy, 16 px above where the trunk meets the ground. The stump sprite
## is 16x16 with its art bottom 8 px above its own centre, hence its offset.
## Every gameplay query that wants "where does this tree stand" must use
## get_trunk_position() instead of position.
const TRUNK_OFFSET := Vector2(0, 16)
## Only complete tree sprites from basic_grass_biom_things.png are allowed.
## Region is the atlas cut; offset keeps the trunk base aligned with the ground.
const SPRITE_VARIANTS := [
	{"region": Rect2(0, 0, 16, 32), "offset": Vector2.ZERO},
	{"region": Rect2(19, 0, 26, 32), "offset": Vector2(0, 2)},
	{"region": Rect2(51, 0, 26, 32), "offset": Vector2(0, 2)},
]

@export var max_hp: int = 3
@export var tree_name: StringName = "tree"
@export_enum("Small Green", "Big Green", "Big Flowering") var sprite_variant: int = 0

var current_hp: int
var is_stump: bool = false

@onready var tree_sprite: Sprite2D = $TreeSprite
@onready var stump_sprite: Sprite2D = $StumpSprite
@onready var tree_collision: CollisionShape2D = $TreeCollision
@onready var choppable: Choppable = $Choppable


func _ready() -> void:
	add_to_group("tree")
	_apply_sprite_variant()
	current_hp = max_hp
	choppable.chopped.connect(take_damage)
	print("[TREE] %s ready with health %d" % [tree_name, current_hp])


## World position where the trunk meets the ground.
func get_trunk_position() -> Vector2:
	return global_position + TRUNK_OFFSET


## Applies the selected complete sprite without mutating the shared AtlasTexture.
func _apply_sprite_variant() -> void:
	if tree_sprite == null:
		return
	var index := clampi(sprite_variant, 0, SPRITE_VARIANTS.size() - 1)
	var data: Dictionary = SPRITE_VARIANTS[index]
	tree_sprite.offset = data["offset"]
	if index == 0:
		return
	var base_atlas := tree_sprite.texture as AtlasTexture
	if base_atlas == null:
		return
	var variant_atlas := base_atlas.duplicate() as AtlasTexture
	variant_atlas.region = data["region"]
	tree_sprite.texture = variant_atlas


func take_damage(amount: int) -> void:
	if amount <= 0:
		return
	# A stump is not chopable: it would otherwise keep losing "health" forever.
	if is_stump or current_hp <= 0:
		return

	current_hp = maxi(current_hp - amount, 0)
	print("[TREE] %s health: %d/%d" % [tree_name, current_hp, max_hp])

	if current_hp == 0:
		break_tree()


## Turns the standing tree into a stump. The stump is a decorative leftover,
## not an obstacle: its collision is dropped so the player can walk over it.
func break_tree() -> void:
	if is_stump:
		return
	is_stump = true
	choppable.disable()

	tree_sprite.visible = false
	stump_sprite.visible = true
	# No stump collision exists; disabling the tree one is all that is needed.
	tree_collision.set_deferred("disabled", true)

	print("[TREE] %s became a stump" % tree_name)
	chopped.emit(self)
