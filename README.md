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

The main scene is `scenes/world/main.tscn`: the island, the player at their
spawn point, a camera following the player at 2x zoom, and three trees.

## Controls

| Key | Action |
| --- | --- |
| `W` `A` `S` `D` | Walk |
| `1` | Select axe (chopping) |
| `2` | Select hoe (tilling) |
| `3` | Select watering can |
| `Space` | Use the selected tool |
| `E` | Interact (open/close doors) |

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

Current status: **297 passed, 0 failed, 1 known fail** (B1, see
`docs/decisions.md`). Suites: chopping, stump, world, inventory, item_db,
item_catalog.

## Layout

```
assets/          art (mostly unused so far; see docs/architecture.md)
docs/            architecture, decisions, roadmap
scenes/          components, environment, houses, player, test fixtures, world
scripts/         GDScript; scenes/ mirror, systems/ engine-agnostic data
resources/       shared Resources: player SpriteFrames, one .tres per item
tests/           headless test suites and runner
tilesets/        TileSet resources
```

See `docs/architecture.md` for how the pieces fit together.
