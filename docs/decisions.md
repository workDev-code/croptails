# Decisions

Short records of choices that were not obvious, with the evidence behind them.
Newest last.

---

## D1. A tool action locks the tool it started with

**Problem.** `ToolState` read `player.selected_tool` twice: once in `enter()` to
choose the animation, and again in `on_animation_finished()` to decide whether to
deal damage. Because keys 1/2/3 stayed responsive, a player could switch tools
mid-swing. Measured consequences:

- Start a hoe swing, switch to axe mid-swing, and the tree lost HP.
- Start an axe swing, switch to hoe mid-swing, and the hit was silently lost.

The guard inside the damage function re-read the same variable that the caller
had just checked, so it could never reject anything.

**Decision.** The action snapshots its inputs at intent time. `ToolState` keeps
`locked_tool`, `locked_facing` and `locked_animation`, set in `enter()`, and the
effect reads only those. `Player.selected_tool` is untouched and stays freely
changeable.

**Rejected alternatives.**

- A `Player.active_tool` field alongside `selected_tool`. It would have been a
  third source of truth, needed a sentinel value the `Tool` enum does not have,
  and had to be cleared on every exit path.
- Clearing the lock in `on_animation_finished()`. There are four ways an action
  ends (finished, cancelled, interrupted, state changed from outside); only one
  of them reaches that function.

**Also added.** `on_animation_finished()` ignores animations the action did not
start, but still returns to Idle. An early version returned early instead, which
trapped the player in Tool state forever when a resource or emote animation
finished during a swing. `physics_update()` additionally cancels a swing whose
animation was replaced by a looping one, because that never emits
`animation_finished`.

**Verified by.** `tests/test_chopping.gd` (20 cases), including both switch
directions, foreign animation, looping animation and input spam.

---

## D2. Collision and chop reach are anchored to the trunk, not the sprite origin

**Problem.** The tree sprite is 16x32 and centred, so its origin sits in the
middle of the canopy, 16 px above the ground. A 12x12 collision at `y+2` covered
only the middle of the sprite, leaving the canopy and the trunk base passable:

| Player y vs tree origin | Result |
| --- | --- |
| -20, -16 | walked through |
| -8, -4, 0, +4 | blocked |
| +8, +12, +16, +20 | walked through |

The chop code measured distance from the sprite origin too, so a player standing
at the trunk was 16 px "beside" the tree — beyond the 14 px side tolerance. Trees
were effectively unchoppable from the natural standing position.

**Decision.** Keep the sprite origin where it is and define the convention
explicitly: `BaseTree.TRUNK_OFFSET` plus `get_trunk_position()`. The collision
moved to `y+12` and shrank to 12x10 so it matches the visible trunk. The original
chop code measured reach from `get_trunk_position()`. The component-based version
uses a `Choppable` shape placed at that same trunk anchor, and the axe query uses
an editor-configured rectangle 24 px forward and 10 px to either side.

**Rejected alternative.** Moving the origin to the trunk base via
`Sprite2D.offset`. It is arguably cleaner for a top-down game, but it would shift
every tree already placed in every scene by 16 px.

**Verified by.** `tests/test_stump.gd` "standing tree still blocks" (control) and
"player walked over the stump".

---

## D3. A chopped tree becomes a stump instead of disappearing

**Problem.** `break_tree()` called `queue_free()`, so the tree vanished on the
frame it died — no visual confirmation, and the spot read as if a tree had never
been there.

**Decision.** Two sprites and one flag. `break_tree()` hides `TreeSprite`, shows
`StumpSprite`, disables the collision and emits `chopped`. The node stays alive
permanently, so it can be saved, referenced or harvested later. `take_damage()` is
a no-op once `is_stump` is set.

**The stump is not an obstacle.** An earlier iteration added a second collision
shape for the stump; it was removed on request so the player can walk over the
spot. `StumpSprite` therefore only carries a `+8` y-offset so its art bottom lines
up with the tree's at `y+13`.

**Rejected alternative.** An `AnimatedSprite2D` with fall frames. No falling-tree
frames exist in the art, and the log sprite already does the job.

**Verified by.** `tests/test_stump.gd` (17 cases) and `tests/test_world.gd`.

---

## D4. Tests are custom, not GUT

**Context.** 41 verification cases had been written ad hoc and lived in `/tmp`.
They were lost when `/tmp` was cleared, which is exactly the failure mode the
suite now exists to prevent.

**Decision.** A ~200 line `SceneTree` harness instead of the GUT addon. The cases
are linear state-machine checks against real scenes; they do not need mocking,
scene discovery or a GUI.

**Requirements the harness enforces.** Suites must be order-independent (each
case builds and tears down its own world, releases held input and awaits a frame),
assertions must be explicit, and the process exit code must reflect the result.

**KNOWN FAIL.** A documented open bug is first-class so it neither turns the run
red nor gets forgotten. When the assertion starts passing the harness reports
KNOWN FIXED, prompting promotion to `check()`.

**Verified by.** Planted failure yields exit 1; missing Godot yields exit 2; three
consecutive runs of each suite report identical counts.

---

## D5. Open bug B1 — closing a door on the player

**Status: KNOWN FAIL.** Recorded in `tests/test_world.gd`.

The door re-enables its collision immediately after the closing animation. If the
player stands in the doorway, they end up inside the `StaticBody2D` and cannot be
pushed out (measured: player moved 0.00 px, final distance to the door 9 px).
Rapid `E` presses also toggle `is_open` and `collision.disabled` out of step while
an animation is running.

Intended fix (roadmap phase 3): drive the door with an explicit state enum
(`CLOSED / OPENING / OPEN / CLOSING`), ignore input while transitioning, and
refuse to close — or eject the player — when they occupy the doorway.

---

## D6. Technical debt accepted for now

| Debt | Why deferred | Trigger to fix |
| --- | --- | --- |
| `tool.gd` finds chop targets and knows `BaseTree` | Only one target type exists; an interface for one implementation is ceremony | When tilling or watering needs a second target |
| `game_tile_set.tres` has no physics layer | Making water solid changes level design across the map | Phase 3 |
| Tree art is a bush, not a tree | No tree sprite exists in the packs | When art is available |
| 32 of 41 asset files unused | They belong to planned systems (crops, animals) | As phases land |
| Tools 2 (hoe) and 3 (watering can) animate with no effect | Blocked on the crop system | Phase 1 |

---

## D7. Inventory is a plain RefCounted, keyed by StringName

**Status: done.** `scripts/systems/inventory.gd`, covered by `tests/test_inventory.gd`.

**Decision.** Items are identified by `StringName` and stored in a
`Dictionary[StringName, int]` inside a `RefCounted`, owned by whoever needs it.

**Why not an autoload.** Autoload state outlives scene changes, so a count added
in one test case would leak into the next and a passing suite would depend on run
order. Phase 0's harness rule is that suites are order-independent; an autoload
inventory would break that by construction. The Player will own the instance, and
a test can build a fresh one in one line.

**Why not an enum of item ids.** Every new crop would need a code change plus a
recompile of anything that switches on the enum. Ids as `StringName` let content
be data and still compare cheaply.

**Why not an array of slot objects.** The crop loop needs counts, not grid
positions. Slots, stacking rules and drag-and-drop are a UI concern; they can be
derived from the map when the inventory screen exists.

**What it deliberately does not do.** No capacity limit, so `add()` cannot fail
and returns leftover `0`. No item metadata — names, icons and categories belong to
the item database (step 1.2), keeping this class small enough to stay obviously
correct. `set_amount()` exists only so a save file can be loaded without a burst
of `changed` signals.

**Verified by.** 65 assertions in `tests/test_inventory.gd`: accumulation, default
amount, all-or-nothing removal, empty-stack cleanup, stack independence, rejected
input (`0`, negative, empty id), signal payloads including the `0` on last-item
removal, `set_amount`, `clear()` emitting once per dropped stack, and
`to_dictionary()` returning a copy.

---

## D8. Item metadata is a Resource, resolved by a lookup table

**Status: done.** `scripts/systems/item_data.gd`, `item_db.gd`, `item_catalog.gd`,
`resources/items/*.tres`; covered by `tests/test_item_db.gd` and
`tests/test_item_catalog.gd`.

**Decision.** `Inventory` keeps counts. A separate `ItemDB` maps id -> `ItemData`
(`Resource`), and each item is one `.tres` file listed by an `ItemCatalog`.

**Why a second structure instead of putting name/icon on the inventory entry.**
Inventory answers "how many"; the database answers "what is this". Pushing names
and icons into the count map would make every save file carry duplicate metadata
and force a change to proven, committed code whenever an item is retuned.
`Inventory` was left untouched on purpose.

**Why `AtlasTexture` instead of `icon` + `icon_region`.** Godot's `AtlasTexture`
*is* a `Texture2D`, so the HUD takes one texture and knows nothing about regions.
Keeping a parallel `icon_region` on `ItemData` would make every display site repeat
the same crop logic.

**Why the catalog is an explicit list, not a directory scan.** The set of items a
build ships with should be reviewable and stable. A scan would pick up stray
`.tres` files and depend on file-system order.

**Rejected: propagating `class_name` types across scripts.** `ItemDB` declares
`Dictionary[StringName, ItemDataScript]` using `preload` rather than `ItemData`. A
`class_name` reference fails to parse when the class cache has not been built yet,
which is exactly the state of a fresh clone before `--import`. The tests and
`ItemDB` must run from `godot --script`, so `preload` is the only safe form.
Verified by deleting `.godot/` and rerunning.

**Rejected: a typed `Array[ItemData]` in the catalog `.tres`.** Godot serialises a
hand-written typed array of a script class as `Array[ExtResource("script")]`, which
it rejects with "Attempted to assign an object into a TypedArray, that does not
inherit from GDScript" and then silently leaves the array empty. The catalog uses
`Array[Resource]`; ItemDB checks the concrete type on registration.

**Known content gaps: two items have no art.** `characters/tools.png` is 6 tools
x 6 colour variants (axe, mallet, pickaxe, shovel, hoe, scythe) - there is no
watering can. `basic_tools_and_meterials.png` is logs, planks and bundles - there
is no rock. `watering_can.tres` and `stone.tres` therefore ship with `icon = null`
and are listed in the integration test's `ICONS_PENDING`.

Both decisions came from a render check, not from reading coordinates: the first
pass pointed `watering_can` and `stone` at cells that were really the wood log, so
the HUD showed three identical logs. A wrong icon is worse than a missing one - it
looks like a bug in the UI rather than a known gap - so the record stays valid,
the icon stays null, and the test asserts that it is still null. When art arrives,
set the region and remove the id from `ICONS_PENDING`.

**Verified by.** 52 unit assertions in `test_item_db.gd` (validation, duplicate
rejection, wrong-type rejection, copy-on-read, catalog loading) and 108 integration
assertions in `test_item_catalog.gd` (catalog parses, nine ids register, every
present icon region is non-empty and inside its atlas, absent icons are exactly the
two documented ones, files on disk match the catalog).

---

## D9. Tools panel look: one theme, shared palette, fixed 167x44 size

**Status: done (v2).** `resources/ui/tools_panel.tscn`, `scenes/ui/game_ui_theme.tres`,
`scripts/ui/tools_panel.gd`; covered by `tests/test_tools_panel.gd` (40 assertions).
v2 adds key labels, a seed count label, a themed divider and an 8 px margin. The
earlier 162x36 size was replaced because 8 px margins on the 151 px content need 167x44.

**Decision.** Every colour, border, font and spacing value lives in
`game_ui_theme.tres`. Tool slots and seed slots use the same palette and the same
yellow selected border (`ToolSlotSelected` / `SeedSlotSelected`). The panel is
exactly 167x44, the size its content needs with 8 px margins.

**Why the size is fixed by the content, not by the scene.** The first version
reached 184x48 because the HBox minimum (164) plus container margin plus the
StyleBox content margin added up past the slot space. The fix moved the content
margin to 0 and let the frame come from the texture margin only. Total minimum is
now 158x32, which fits in 162x36.

**Why the selected state changes the variation, not the style of the slot.** The
script switches `theme_type_variation` between `ToolSlot` and `ToolSlotSelected`.
An earlier version set `ToolButtonSelected` on the chosen button and cleared the
variation on the others. That wiped the slot look from every non-selected button,
so the slot fill disappeared. The script now passes the group explicitly, so state
and style stay separate.

**Why no Button theme overrides in the scene.** Spacing was first placed as
`theme_override_constants` on each container, which breaks the rule that the theme
is the only place for style. Those overrides were removed; the values now sit under
`MarginContainer/constants` and `HBoxContainer/constants`.

**Why the seed font is copied into the project.** The pixel font was only in the
Downloads folder. It now sits in `assets/ui/pixel_font_sproutlands.ttf`, a new asset
under the pack's non-commercial licence (see `read_me.txt`). The `teemo_*` file is
an emote sprite sheet, not a font, so it was not used.

**Not done from the spec (open).**
- Key labels 1/2/3 (pixel font, outline) on the tool slots, and the hidden count
  label on the seed slots. Nothing was added to the scene for them yet.
- The 1 px divider uses Godot's default `VSeparator`, not a palette-coloured line.
- The 1 px icon nudge on selection and the Tween (<=100 ms) with its `@export` switch.
- A visual check of the final look. Screenshots were rendered, but the image viewer
  in this environment could not display them, so the result was checked by pixel
  values only.
