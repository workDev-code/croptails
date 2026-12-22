# croptails

A cosy top-down farming game built with Godot 4.6.

## Requirements

- Godot 4.6.x (the project uses scene format 4 and `unique_id` node attributes)
- A GPU capable of Forward+ rendering

## Running

```bash
godot --path .                     # play
godot --path . --editor            # open in the editor
```

The main scene is `world/scenes/main.tscn`: the island, the player at their
spawn point, a camera following the player at 2x zoom, three trees, and a
six-plot farm just southeast of spawn.

## Crop test room

`crops/tests/fixtures/test_scene_crop.tscn` is a standalone browser for the crop data
layer. It loads `CropCatalog` and `CropDB` itself and draws every growth stage,
the seed and harvest icons, and each crop's id, timings and yield. It runs
without the main scene and contains no planting, watering, growth or harvest
logic.

```bash
godot --path . crops/tests/fixtures/test_scene_crop.tscn   # run it
```

It is also `@tool`, so the layout is visible by opening the scene in the editor
without pressing Play. Anything marked `NOT PLANTABLE` is data that exists but
has no sprites yet; no shipped crop is in that state today.

## Crop growth test room

`crops/tests/fixtures/test_scene_crop_growth.tscn` exercises `CropGrowthSystem`:
planting, automatic growth, watering, pause, a debug time multiplier and
simulated offline catch-up. Every control is generated from `CropDB`, so no
crop is hardcoded.

```bash
godot --path . crops/tests/fixtures/test_scene_crop_growth.tscn
```

Harvest only reports a yield — Inventory is not touched, and there is no
save/load or farming tool integration yet. Timings are prototype values, not
final balance.

## Crop gameplay test room

`crops/tests/fixtures/test_scene_crop_gameplay.tscn` is the first room where the real
player walks a farm grid:

```bash
godot --path . crops/tests/fixtures/test_scene_crop_gameplay.tscn
```

| Input | Action |
| --- | --- |
| `W` `A` `S` `D` | Walk (the shipped Player + StateMachine) |
| `2` | Select hoe |
| `Space` | Till the plot in front |
| `E` | Sow the selected seed, or harvest when ripe |
| `3` | Select watering can |
| `Space` | Water the crop in front |

The debug seed selector in the HUD picks between every plantable crop in
`CropDB`; nothing is hardcoded to wheat or eggplant. Only the plot directly
ahead of the player is targeted, and one `CropGrowthSystem` (owned by the
reusable `farm/scenes/farm.tscn`) drives every plot. Each plot is an instance of
`crops/scenes/crop_plot.tscn`, so its sprite, collision and interactable area
are declared once instead of copy-pasted per plot.

This room is only a harness (HUD, input glue, seed selection). Both the room
and Main reuse `farm/scenes/farm.tscn`. Main uses the island's grass instead
of the farm's baked grass. In Main, face a plot and use the same controls;
`E` sows wheat on tilled soil or harvests a ripe crop. Farming does not charge
seeds or add harvested crops to Inventory yet.

## Controls

| Key | Action |
| --- | --- |
| `W` `A` `S` `D` | Walk |
| `1` | Select axe (chopping) |
| `2` | Select hoe (tilling) |
| `3` | Select watering can |
| `Space` | Use the selected tool |
| `E` | Interact (e.g. doors, drops, sow/harvest a plot) |

## Testing

```bash
bash tests/run_all.sh
```

The runner imports the project first, so it also works on a fresh clone with no
`.godot/` cache. It exits `0` only when every suite has no failures and no setup
errors.

### Reading the output

| Label | Meaning |
| --- | --- |
| `PASS` | The behaviour is correct |
| `FAIL` | Regression or unexpected breakage — fails the run |
| `KNOWN FAIL` | A documented, still-open bug — does **not** fail the run |
| `KNOWN FIXED` | A bug that has been fixed; promote the assertion to `check()` |
| `SETUP ERROR` | The fixture could not be built (missing scene, hang) — fails the run |

Current status: **2095 passed, 0 failed, 2 known fail** across 24 suites
(2 known fails are documented Chicken yard overlap cases in
`chicken/tests/test_chicken_yard.gd`). The world suite covers farming and
chopping in Main.

## Layout

```
assets/                         raw art, fonts, audio (shared, not shipped by feature)
common/                         shared code + items: components/, scripts/, items/, tests/
player/                         scenes/, scripts/, resources/, tests/
chicken/                        scenes/, scripts/, tests/ (+ resources/)
crops/                          scenes/, scripts/, resources/, tests/
farm/                           scenes/, scripts/, tests/
world/                          scenes/, scripts/, tilesets/, tests/ (incl. main.tscn)
ui/                             scenes/, scripts/, resources/, tests/
tests/                          shared runner (run_all.sh) + harness (lib/test_case.gd)
tools/                          dev-only previews and probes (not game code)
docs/                           architecture, decisions, roadmap, specs/, archive/, previews/
```

Each feature folder contains its own scenes, scripts, resources (when needed),
and tests: fixture scenes live in `<feature>/tests/fixtures/`. Feature folders may
depend on `common/`, and `world/` is the composition root that instances the
other features; features never import each other in a cycle.

See `docs/architecture.md` for how the pieces fit together.
