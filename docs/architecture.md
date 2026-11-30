# Architecture

## Overview

```
Main (scenes/world/main.tscn)
├── Island                 terrain, reused by any world scene
│   └── GameTileMap
│       ├── Water          full-map base layer
│       ├── Grass          land drawn on top of water
│       └── LargeHouse     building instance, includes its own Door
├── Player
│   └── Camera2D           zoom 2, smoothing, limited to the island
└── Tree / Tree2 / Tree3   choppable props
```

Everything is a `Node2D` hierarchy; there is no `TileMap` (deprecated) usage
left, only `TileMapLayer`.

## Player

`Player` is a `CharacterBody2D` driven by a small state machine.

```
Player
├── AnimatedSprite2D       SpriteFrames: idle/walk/chopping/tilling/watering x 4 directions
├── CollisionShape2D       CircleShape2D radius 4 at (0, 3)
└── StateMachine           NodeStateMachine
    ├── Idle               reads movement input, switches to Walk
    ├── Walk               move_and_slide at 90 px/s, switches back to Idle
    └── Tool               one swing: lock input, play animation, apply effect
```

### State machine rules

- States are child nodes registered by name; `NodeStateMachine.change_state()` runs
  `exit()` on the old state and `enter()` on the new one.
- `NodeStateMachine` forwards `physics_update()` and `animation_finished` to the
  active state only.
- `Player.selected_tool` is input state and may change at any time (keys 1/2/3).
  It is **not** authoritative for an action in flight — see `docs/decisions.md`.

## Interactables

`scenes/components/interactable.tscn` is a reusable `Area2D` component. It emits
`player_entered`, `player_exited` and `interacted`, and adds itself to the
`interactable` group. `Player.try_interact()` iterates that group and calls
`interact()` on the first area that overlaps the player.

`Door` uses it: `Door` owns the animation and the collision, the component only
reports proximity and intent.

## Trees

`BaseTree` is a `StaticBody2D` with two sprite children and one collision shape:

```
Tree
├── TreeSprite       16x32, visible while alive
├── StumpSprite      16x16, visible after being chopped down
└── TreeCollision    12x10 at (0, 12), disabled once chopped
```

### Sprite origin convention — read this before touching tree code

The tree sprite is **centred**, so the node origin is the middle of the canopy,
not the ground. The trunk meets the ground 16 px below the origin. Any gameplay
query that needs "where does this tree stand" must call
`BaseTree.get_trunk_position()`; using `global_position` directly causes
off-by-16 px bugs (this cost a whole debugging session — see
`docs/decisions.md`).

The stump sprite is 16x16 but its art bottom also sits at `y+13`, which is why
it carries `offset = (0, 8)`.

## Inventory

`scripts/systems/inventory.gd` is a `RefCounted` id -> count store. It is a plain
data structure with one signal, no scene and no autoload.

```
Inventory (RefCounted)
├── _items: Dictionary[StringName, int]
└── signal changed(id: StringName, total: int)
```

Rules that matter:

- **Item identity is a `StringName`** (`&"wood"`, `&"carrot_seed"`). Content can
  be added without a new enum, and a save file can store the ids verbatim.
- **Owned by the Player, not an autoload.** An autoload survives `scene` changes
  and would leak counts across test cases; every suite builds its own Inventory.
- **`remove()` is all-or-nothing.** A request for more than is stored changes
  nothing and returns `false`, so callers cannot half-spend a stack.
- **Empty stacks are erased**, so `slot_count()` is the number of occupied slots
  and never counts a zero.
- **`changed` carries the new total**, and fires with `total == 0` when the last
  item leaves a slot, so a HUD can bind to one signal instead of diffing.
- **`add()` returns leftover** (always `0` today). There is no capacity limit yet;
  the return value and `set_amount()` exist so a limit and save-loading can land
  later without touching call sites.

Deliberately absent: capacity, stack merging rules, item metadata (name, icon,
category), and categories for "can this be placed". Those belong to the item
database in the next step, and the inventory only stores ids and counts.

## Items

Three small pieces, each with one job.

```
Inventory (RefCounted)     how many of each id the player has
ItemDB    (RefCounted)     id -> ItemData, the lookup table
ItemData  (Resource)       what one kind of item *is*
ItemCatalog (Resource)     the explicit list of ItemData the build ships
```

```
resources/items/
├── item_catalog.tres      loads every item below
├── wood.tres              one ItemData per file
├── stone.tres
└── ...
```

Rules that matter:

- **The id is the only link between the three.** Inventory stores ids and counts;
  ItemDB resolves an id to a definition. ItemDB never holds counts and Inventory
  never holds names or icons.
- **Icons are `AtlasTexture`s into a shared sheet.** The art packs are atlases, so
  cutting every icon into its own PNG would duplicate the same pixels many times.
  The region is measured from the actual pixels, and
  `tests/test_item_catalog.gd` asserts each region lies inside its atlas —
  an out-of-bounds region draws nothing and looks exactly like "forgot the icon".
- **A missing icon is allowed and explicit.** `watering_can` and `stone` have no
  art in any shipped pack. Their records leave `icon = null` and the integration
  test lists them in `ICONS_PENDING`, so "still missing" is a checked fact. When
  art arrives, add the region and remove the id from that list.
- **ItemDB is not an autoload**, for the same reason Inventory is not: a registry
  that outlives scene changes leaks between test cases.
- **Duplicate ids are rejected, not overwritten.** Silently keeping the last
  definition turns a copy-paste mistake in a `.tres` into "the icon is wrong",
  which is far harder to find.
- **Item Category is not `PlayerConstants.Tool`.** The player enum means "which
  swing to animate"; the item category means "what kind of thing is this in a bag".
  `PRODUCT` exists so a "things I grow" filter cannot accidentally match an egg.

### Why `.tres` and not a dictionary

Content lives in `Resource` files so an item can be added or retuned without
touching code, and so a change shows up as a one-line diff instead of a rewritten
array. The cost is that a hand-written `.tres` has two traps, both already handled:

1. A typed `Array[ItemData]` written by hand serialises as
   `Array[ExtResource("script")]`, which Godot rejects at load with "does not
   inherit from GDScript" and silently produces an **empty** array. The catalog
   therefore uses `Array[Resource]` and ItemDB validates the real type when
   registering.
2. A `class_name` only resolves after Godot writes
   `.godot/global_script_class_cache.cfg`. Scripts that must run from a bare
   `godot --script` invocation (the tests, ItemDB's own type) use `preload`
   instead.

## Physics layers

| Bit | Name | Used by |
| --- | --- | --- |
| 1 | Ground | `large_house_tilset` walls and furniture, trees |

`tilesets/game_tile_set.tres` currently has **no** physics layer, so water and
grass do not collide with anything. The player walks over water. This is known
and deferred (see roadmap phase 3).

## Render settings

- Viewport 640x360, window 1280x720, `canvas_items` stretch with integer scaling.
- Default texture filter is nearest, so pixel art stays crisp.
- Camera zoom 2 shows 320x180 world pixels (20 x 11.25 tiles of 16 px).

## Assets

`assets/game/` holds the original art packs. Most of it is not used yet:
chickens, cows, eggs, furniture, fences, paths, bridges. `docs/roadmap.md`
describes where each pack is intended to go.

Two duplicate pairs exist and can be deleted:
`assets/player/player_spritesheet.png` and `player_actions.png` are byte-identical
to `assets/game/characters/basic_charakter_*.png` and are unreferenced.
