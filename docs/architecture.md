# Architecture

## Overview

```
Main (world/scenes/main.tscn)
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
├── StateMachine           NodeStateMachine
│   ├── Idle               reads movement input, switches to Walk
│   ├── Walk               move_and_slide at 90 px/s, switches back to Idle
│   └── Tool               one swing: lock input, play animation, apply effect
└── ToolHitbox             Area2D with an editor-configured CollisionShape2D
```

### State machine rules

- States are child nodes registered by name; `NodeStateMachine.change_state()` runs
  `exit()` on the old state and `enter()` on the new one.
- `NodeStateMachine` forwards `physics_update()` and `animation_finished` to the
  active state only.
- `Player.selected_tool` is input state and may change at any time (keys 1/2/3).
  It is **not** authoritative for an action in flight — see `docs/decisions.md`.

## Interactables

`common/scenes/interactable.tscn` is a reusable `Area2D` component. It emits
`player_entered`, `player_exited` and `interacted`, and by default adds itself
to the `interactable` group. `Player.try_interact()` iterates that group and calls
`interact()` on the first area that overlaps the player.

`Door` uses it: `Door` owns the animation and the collision, the component only
reports proximity and intent.

## Ground pickups

`world/scenes/collectable.tscn` is a stack on the ground. Set its `item` to an
`ItemData` resource (which supplies the ID and sprite) and set `amount` in the
Inspector. The scene reuses `Interactable` and is collected with **E**, not by
walking over it. `Player.receive_item()` adds to that player's Inventory; any
unaccepted amount stays on the ground. The pickup blocks repeat transfers while
updating inventory and removes itself after the full stack is transferred.

The tree scene's `TreeDrop` adapter listens to the one-time `BaseTree.chopped`
signal, not the per-hit `Choppable.chopped` signal. By default it spawns one
wood pickup at the trunk as a sibling of the tree. `BaseTree` and the tool states
do not know about pickups. The existing first-overlapping E target rule is
unchanged. Crop harvesting and pickup persistence are not wired to this MVP.

## Trees

`BaseTree` stays a `StaticBody2D` for movement collision:

```
Tree
├── TreeSprite       16x32, visible while alive
├── StumpSprite      16x16, visible after being chopped down
├── TreeCollision    12x10 at (0, 12), disabled once chopped
└── Choppable        Area2D at (0, 16), with a small trunk CollisionShape2D
```

### Sprite origin convention — read this before touching tree code

The tree sprite is **centred**, so the node origin is the middle of the canopy,
not the ground. The trunk meets the ground 16 px below the origin. `Choppable`
is placed there in the scene; `BaseTree.get_trunk_position()` still exposes the
same location to existing callers.

The stump sprite is 16x16 but its art bottom also sits at `y+13`, which is why
it carries `offset = (0, 8)`.

### Axe hits

On `animation_finished`, `ToolState` hands the locked direction and damage to
`ToolHitbox.perform_attack()`. It rotates its 20x24 rectangle, centered 12 px
forward, and runs an immediate physics shape query against areas only. It picks
the nearest enabled overlapping `Choppable` with its origin in front of the
player (squared distance, then node path for exact ties). The rectangle is the
swing volume: target shapes can overlap its edges from outside.

`Choppable.receive_chop()` emits `chopped(damage)`; `BaseTree` connects that
signal to `take_damage()`. A stump disables its receiver and movement collision.
To add a bush or log, add a `Choppable` Area2D with a shape, put the area on
layer 4, and connect its signal to that object's own damage handler.

| Node | Collision layer | Mask |
| --- | --- | --- |
| Standing tree body | 1: Ground | None |
| Player body | 2: Player | 1: Ground |
| Interactable | 3: Interactable | 2: Player |
| Choppable | 4: Choppable (`8`) | None |
| ToolHitbox | None | 4: Choppable (`8`) |

## Inventory

`common/scripts/inventory.gd` is a `RefCounted` id -> count store. It is a plain
data structure with one signal, no scene and no autoload.

```
Inventory (RefCounted)
├── _items: Dictionary[StringName, int]
└── signal changed(id: StringName, total: int)
```

Rules that matter:

- **Item identity is a `StringName`** (`&"wood"`, `&"wheat_seed"`). Content can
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
common/items/
├── item_catalog.tres      loads every item below
├── wood.tres              one ItemData per file
├── stone.tres
├── wheat.tres             crop produce and seeds are ItemData too
├── wheat_seed.tres
└── ...
```

Rules that matter:

- **The id is the only link between the three.** Inventory stores ids and counts;
  ItemDB resolves an id to a definition. ItemDB never holds counts and Inventory
  never holds names or icons.
- **Icons are `AtlasTexture`s into a shared sheet.** The art packs are atlases, so
  cutting every icon into its own PNG would duplicate the same pixels many times.
  The region is measured from the actual pixels, and
  `common/tests/test_item_catalog.gd` asserts each region lies inside its atlas —
  an out-of-bounds region draws nothing and looks exactly like "forgot the icon".
- **A missing icon is allowed and explicit.** A record may leave `icon = null`;
  the integration test then expects that id in its `ICONS_PENDING` list, so
  "still missing" is a checked fact instead of an unnoticed omission. Every
  shipped item currently has art and the list is empty. When art arrives, add
  the region and remove the id from the list.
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

## Crops

Crops are content: adding one is a folder and a catalog entry, no code change.

```
crops/resources/
├── crop_catalog.tres          loads every crop below
├── wheat/wheat.tres           one folder per crop, one CropData per folder
└── eggplant/eggplant.tres

crops/scripts/
├── crop_data.gd               CropData (Resource)  - what one crop *is*
├── crop_catalog.gd            CropCatalog (Resource)
└── crop_db.gd                 CropDB (RefCounted)  - id -> CropData
```

**The convention: one crop = one folder = one CropData**, file named after the
folder, and nothing else in `crops/resources/` but `crop_catalog.tres`.
`crops/tests/test_crop_catalog.gd` enforces all three. A `git`-invisible empty folder
is also a failure, because the roster would shrink silently on a fresh clone.

`CropData` and `ItemData` are *different types in different folders*: a crop
describes growth, an item describes a bag slot. `crops/resources/` therefore
never holds an `ItemData`, and the seeds and produce that a crop links to live
in `common/items/` like every other item.

### `is_valid()` vs `is_plantable()`

Two questions, deliberately not the same answer:

| | means | art-pending crop |
| --- | --- | --- |
| `is_valid()` | the record is coherent: ids filled in, timings match sprites, yield >= 1 | **true** |
| `is_plantable()` | `is_valid()` **and** every stage has a sprite | **false** |

Both questions are needed even though every shipped crop currently answers
"yes" to both. The distinction exists so an art-pending crop can be registered
- real seed/harvest items, real timings - while a plot still refuses to start on
it. Folding them into one predicate would either hide such a record or crash a
plot. `crops/tests/test_crop_data.gd` pins the split with in-memory records, so the
contract stays tested without shipping a placeholder crop.

`stages = []` is the shape of that state, and it is only allowed when
`stage_seconds` is also empty - timings without sprites would grow something
invisible. The validation checks the empty case *before* doing the
`stages.size() - 1` arithmetic so it never underflows.

### Two validation layers

`CropData` must not import `ItemDB`, so link checking is a separate method:

- `get_validation_error()` — the record on its own. No file or registry needed.
- `get_link_error(item_db)` — `seed_id` resolves to a `SEED` item and
  `harvest_id` to a `CROP` item. Takes the DB as an argument; the parameter is
  untyped so any ItemDB-shaped object works and the two registries stay
  decoupled.

`CropDB.register_crop(crop, item_db = null)` runs the second layer when a
database is passed, which is how the shipped catalog is loaded at boot.

### Data types

- `stages: Array[Texture2D]` — the elements really are textures, and Godot
  serialises a native-class typed array to `Array[Texture2D]([...])` cleanly.
- `crops: Array[Resource]` in `CropCatalog` — a typed `Array[SomeScriptClass]`
  hand-written into a `.tres` depends on the class cache; `CropDB` re-checks the
  element type and reports the real reason instead of yielding an empty array.

### Sprite sheet

`assets/game/crops/crops.png` is one 16x16 sprite per cell, **one crop per row**:
six cells per row = seed-bag icon, four growth stages, loose-harvest icon. Only
the middle four cells are stages; columns 0 and 5 are icons used by the matching
`ItemData` records.

Tests rasterise each stage through Godot (`Texture2D.get_image()`) and assert it
draws visible pixels, that no two stages of a crop are identical, and that all
stages of one crop sit on the same sheet row. Checking the path and the region
size alone would pass for an in-bounds region that happens to be empty, or for a
correctly sized region on the wrong crop's row.

## CropPlot

`crops/scripts/crop_plot.gd` owns the SOIL *state*. Growth stays in
`CropInstance` and the clock stays in `CropGrowthSystem`; the plot never ticks a
crop itself, so the game still has exactly one growth clock.

**The plot subtree is one scene, instanced once per plot.**
`crops/scenes/crop_plot.tscn` declares the whole node:

```
CropPlot (Area2D, CropPlot script)
├── CropSprite             Sprite2D, hidden until planted
├── CollisionShape2D       16x16 soil footprint
└── InteractableComponent  instance of common/scenes/interactable.tscn
```

`farm/scenes/farm.tscn` places six of them under `Plots`, each as
`instance=ExtResource(...)` plus a `position`. No scene lists `CropSprite`,
`CollisionShape2D` or `InteractableComponent` under a plot again: adding a node
to a plot (a picker cursor, a highlight, a new collision layer) is a one-file
change, and every plot gets it. A test in `farm/tests/test_farm_scene.gd` asserts
both the instance path and that `farm.tscn` contains no pasted plot children.

**The plot does not draw its own soil.** It exposes `set_dirt_painter(callable)`
and calls it whenever the soil should change; the farm owns the one
`TileMapLayer` that paints every plot. One layer for all plots, not one layer
per plot: otherwise "add 50 plots" means "50 layers".

```
CropPlot.till() -> state TILLED -> dirt_painter(plot, true)
										  |
										  v
						  Farm/DirtLayer.set_cells_terrain_connect(...)
```

A null painter is legal and means "no visuals" (headless tests), so state logic
is unaffected.

```
EMPTY --till()--> TILLED --plant_seed()--> SEEDED --instance ripe--> READY
					 ^                                               |
					 +----------------- harvest() -------------------+
```

- `SEEDED` covers growing *and* ripe; `is_ready()` distinguishes them, so a UI
  does not need a fifth state.
- Harvest returns the soil to `TILLED`, not `EMPTY`: re-hoeing after every crop
  would be busywork.
- `till()` refuses any non-`EMPTY` plot, so a stray swing cannot destroy a crop.
- `plant_seed()` requires `TILLED` + a plantable `CropData` + a growth system,
  and refuses a second seed on the same plot.
- State changes emit `state_changed(plot, from, to)`; visuals are applied
  inside the mutating call, not on the next frame.

### Aiming

`is_in_front_of(player)` compares plot centres against the cell directly ahead
of the player (tile 16px, snapped grid), rather than distance. "In front" must
mean the aimed cell: a nearer plot behind the player is *not* a target, and a
test asserts that facing away aims at nothing.

## Farm scene

`farm/scenes/farm.tscn` is the reusable farm world; `farm/scripts/farm.gd`
is its coordinator. The same scene is instanced by the main world
and by the gameplay test room, so there is one farming implementation, not two.

```
Farm (Node2D, farm.gd)
├── DirtLayer    TileMapLayer, empty until a plot is tilled
├── Plots (Node2D)
│   ├── Plot0    instance of crops/scenes/crop_plot.tscn
│   └── ... Plot5 same scene, different position
├── FarmBorder   Line2D
└── FarmSign     Label
```

- **Farm owns soil only.** `DirtLayer` carries its `tile_set` and starts empty;
  tilled cells are painted above the island floor and cleared again when
  untilled. Natural grass belongs to `Island/GameTileMap/Grass`, never to Farm,
  so there is no grass layer to overlap the island. Nothing is generated at
  runtime.
- **`FarmController` is not a separate node.** The task's target tree had a
  `FarmController (Node)` child; the controller responsibilities live directly
  on the `Farm` root script instead, which keeps one node instead of an empty
  pass-through. Behaviour is identical.
- **One plot definition.** Every plot is an instance of
  `crops/scenes/crop_plot.tscn` (`Area2D` + `CropSprite` + `CollisionShape2D`
  16x16 + `InteractableComponent` with a radius-12 area), so a fix to a plot
  happens in exactly one file.

### Farm responsibilities

- Own the single `CropGrowthSystem`, the `ItemDB` and the `CropDB`.
- Give every `CropPlot` the clock (`setup(growth)`) and the shared soil painter.
- Tick the clock (`auto_tick`) and keep plots in sync with it.
- Paint/erase the one `DirtLayer` cell per plot on every state change.
- Expose `till / plant / water / harvest / tick` so callers never reach into a
  plot's internals. Every action is also announced via signals
  (`plot_tilled`, `crop_planted`, `crop_watered`, `crop_harvested_plot`,
  `crop_stage_changed`, `crop_ready`, `crop_harvested`).

### What stays out of Farm

`CropPlot` still owns the per-plot soil state machine, `CropInstance` still owns
stage/water timers, `CropGrowthSystem` still owns the clock, and `CropData` /
`CropDB` still own crop content. Farm never imports HUD, debug UI or `Player`,
and it never creates a `TileMapLayer` — terrain is declared, not built.

### Main world integration

`world/scenes/main.tscn` is a thin composition root: `Island` owns natural
terrain (`Water`, `Grass`, `Paths`, `Decor`), while `Farmstead` owns built and
farm elements including `Farm`, `Fences`, `LargeHouse`, `Nest`, `ChickenCoop`
and `ChickenFlock`. Farm's six plots align with the island's 16px grass grid;
`Farm` contains no grass layer, and its `DirtLayer` paints only tilled cells
above `Island/Grass` and below actors. Farm converts world positions to
DirtLayer-local cells for both soil painting and aiming. `Fences` uses
`world/tilesets/map_fences_tileset.tres` with a Ground physics layer: every fence
tile carries collision while the empty gate gaps remain passable.

The Main controller listens for the player's completed hoe and watering-can
swings and aims using the facing locked at swing start. `E` checks regular
overlapping interactions first (e.g. doors and drops), then aims at the farm
cell in front of the player. Plot components opt out of overlap selection so
nearby plots cannot intercept that input. The controller calls Farm's same
public API; it sows a configurable starter crop (wheat) and reports harvest
without modifying Inventory.

## Crop gameplay test room

`crops/tests/fixtures/test_scene_crop_gameplay.tscn` is the first scene where the shipped
`player/scenes/player.tscn` interacts with crops in a standalone room. The debug glue in
`crops/tests/fixtures/crop_gameplay_room.gd` still applies hoe and watering effects
on `use_tool` directly and exposes test hooks. Unlike Main, it does not wait
for the swing animation before applying them.

- Tool choice is read from `Player.selected_tool`, which is exactly what the
  real `1`/`2`/`3` handlers set; the room adds no input layer.
- Facing comes from `Player.facing`, set by the real movement code.
- The growth clock and soil layer live in `farm/scenes/farm.tscn` (`Farm`),
  which the room instances as a child. The room only reaches the farm through
  its API (`till`, `plant`, `water`, `harvest`, `tick`); it owns no
  `CropGrowthSystem` and no `TileMapLayer`.
- `Farm` resolves only `DirtLayer` (empty until tilled); it has no grass layer.
  Natural grass remains on `Island/GameTileMap/Grass` in the main world.
  Autotile rules come from `world/tilesets/game_tile_set.tres`: Grass is terrain 0
  for the island, Dirt is terrain 1 for tilled farm cells.
- `E` is state-driven: ripe → harvest, tilled → sow, empty → hint, growing →
  wait.

## Crop growth

Two pieces, split so the rules can be tested without a scene or a clock:

```
CropInstance (RefCounted)       one plant: stage, elapsed, water budget
CropGrowthSystem (RefCounted)   the clock: many plants, pause, time scale, offline
```

`CropData` still describes *what a crop looks like and costs*; these two only
decide *how far along it is*. Neither touches Inventory, the player or the scene
tree.

### Time model

- `CropInstance.advance(seconds)` takes **real** seconds and converts them to
  crop-time using `growth_speed()` (1.0 dry, 2.0 watered).
- `CropGrowthSystem.tick(real_delta)` multiplies by `time_scale` first, so the
  debug "make it fast" knob scales crop-time, not wall time.
- Overshoot across a stage boundary is **carried into the next stage**, which is
  what makes `advance(56)` and 560 × `advance(0.1)` produce the same result.
  `crops/tests/test_crop_growth.gd` asserts that equivalence.
- `remaining_seconds()` replays the same rules in advance, so the number on
  screen equals the seconds actually waited. Asserted at several prefixes,
  watered and dry.

### Water

Prototype values live on `CropInstance`: `WATER_SPEED_MULTIPLIER = 2.0`,
`WATER_DURATION_SECONDS = 20.0`. Watering refreshes a crop-time budget rather
than stacking, so repeated clicks cannot buy unbounded speed, and the budget
burns at the same rate as growth — at a 20x debug multiplier it also lasts 20x
fewer real seconds.

### Offline

`simulate_offline(real_seconds)` clamps to `MAX_OFFLINE_SECONDS = 8h` and reports
`requested`, `applied`, and whether the cap bit, so a wrong system clock cannot
mature the whole farm at once. It is a policy, not save/load: no persistence
exists yet and the app does not yet capture a timestamp on exit.

### Growth test room

`crops/tests/fixtures/test_scene_crop_growth.tscn` renders one card per planted crop with
sprite, stage, progress bar, speed, water status and remaining time, plus plant /
water / harvest / pause / time-scale / offline controls generated from `CropDB`.

Two implementation details the scene test pins down:

- `_process` advances growth **and** refreshes the two text lines in place. The
  cards are only rebuilt when the *set* of crops changes; rebuilding on every
  stage change freed nodes a click handler or a test was still holding.
- `auto_tick` lets a test own the clock (`room.auto_tick = false`), so assertions
  are deterministic instead of racing the frame timer.

## Crop test room

`crops/tests/fixtures/test_scene_crop.tscn` (+ `crops/tests/fixtures/crop_test_room.gd`) is a
standalone visual browser for the crop data layer, built because a data model
that has only ever been asserted on is not the same as one that has been *seen*.

- Loads `CropCatalog` and `CropDB` itself; never the main world scene.
- Builds the whole room from data, so adding a crop to the catalog makes it
  appear without editing the scene. The scene file holds only the background,
  the scroll container and an empty `Content` VBox.
- Shows, per crop: every stage sprite at 4x nearest-neighbour, the seed and
  harvest icons from `ItemData`, id/timings/yield, and the validation verdict.
- A crop with no sprites renders as `NOT PLANTABLE` with an explanation instead
  of an empty row - the visual counterpart of `is_plantable()` being false. No
  shipped crop is in that state today.
- No planting, watering, growth, harvest or inventory. It is a viewer.

`crops/tests/test_crop_room.gd` is the machine half. It instantiates the real scene
and asserts the screen matches the catalogs: every crop card drawn, every stage
`TextureRect` pointing at the data's own `Texture2D` and rasterising visible
pixels, icons matching `ItemData.icon`, and the layout fitting the 640x360
viewport.

The layout assertions exist because two real defects were invisible to a
texture-only test:

1. One long unwrapped `Label` sets the VBox's minimum width, so the whole room
   grows past 640px and the right-hand column is clipped with no scrollbar.
2. A wrapped `Label` inside an `HBoxContainer` has minimum width 0, gets
   squeezed to ~1px and wraps one character per line, making a single card
   ~800px tall.

Hence `_label()` (no wrapping, safe in a row) and `_wrapped_label()` (wrapping,
only for a full row of a VBox) are separate helpers rather than one function
that "just works" everywhere.

## Physics layers

| Bit | Name | Used by |
| --- | --- | --- |
| 1 | Ground | `large_house_tilset` walls and furniture, trees |

`world/tilesets/game_tile_set.tres` currently has **no** physics layer, so water and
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
