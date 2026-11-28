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
