# CLAUDE.md

Guidance for Claude Code (and other coding agents) working in this repository.

## Project

croptails is a cosy top-down 2D farming game built with **Godot 4.6** (GDScript,
Forward+). Pixel art is authored for a 640×360 viewport, shown in a 1280×720
window with `canvas_items` stretch, integer scaling and nearest-neighbour
filtering. Main scene: `world/scenes/main.tscn` — a thin composition root
(`Island` + `Farmstead` under `YSort`).

Read these before changing a system:

- `docs/architecture.md` — how the pieces fit together (wiring, ownership, invariants)
- `docs/decisions.md` — why things are the way they are (D1–D10); do not undo a decision by accident
- `docs/roadmap.md` — phases, scope, known open bugs
- `docs/specs/chicken.md` — chicken MVP spec (product scope + implementation)
- `docs/ui_theme.md` — UI theme rules

Code comments and docs are in English — keep them that way. The maintainer
communicates in Vietnamese; reply in the language they write in.

## Commands

```bash
godot --path .                                  # run the game
godot --path . --editor                         # open in the editor
bash tests/run_all.sh                           # all headless suites (imports first)
godot --headless --path . --script <suite.gd>   # one suite (needs .godot/ cache; run --import first on a fresh clone)
godot --headless --path . --import              # build the class cache / import assets
godot --path . <feature>/tests/fixtures/test_scene_<x>.tscn   # interactive test room
```

- `tests/run_all.sh` honours the `GODOT` env var for the binary. Exit codes: `0` = no
  FAIL and no SETUP ERROR, `1` = a suite failed, `2` = environment broken (Godot missing,
  import failed). It redirects `HOME` to a temp dir because Godot writes `user://` logs on
  startup and segfaults when that path is unwritable — keep that when editing the runner.
- Result labels: `PASS`, `FAIL` (fails the run), `KNOWN FAIL` (documented open bug, does
  not fail the run), `KNOWN FIXED` (a known-fail assertion started passing — promote it to
  `check()`), `SETUP ERROR` (broken fixture — fails the run).
- Interactive test rooms and their controls are listed in `README.md`. They are debug
  harnesses around the real scenes; the real game must never inherit their HUD, time
  multipliers or reset buttons.
- A full `run_all.sh` takes ~6 minutes on this machine: the chicken suites simulate 60 s of
  physics at 60 fps in real time (`test_chicken_area` alone is ~5 min). Give the command a
  generous timeout; the rest of the suites finish in seconds.

## Ralph Loop

An unattended loop lives alongside this file: `scripts/ralph.sh` calls `claude -p` repeatedly with
`PROMPT.md` on stdin (one task per round, fresh session each round). State lives in files,
not in the model:

- `specs/BACKLOG.md` — the single source of truth for remaining work. `- [ ]` todo,
  `- [x]` done, `- [~]` waiting on the owner (skipped). One round = the first `- [ ]` item.
  Never delete items; add new ones at the end prefixed `[Ralph]`.
- `PROGRESS.md` — append-only log; add a new entry at the end after each round.
- `.ralph/` — logs and lock (gitignored).

Usage: `./scripts/ralph.sh` (max 10 rounds), `--max N`, `--continue`, `--budget USD`,
`--model X`, `--dry-run`, `--yolo`. Exit codes: 0 = done (completion marker or empty
backlog), 2 = max rounds reached, 3 = no git-visible change for two rounds (stuck).
The loop stops early when the agent prints `<promise>COMPLETE</promise>`, which it must do
only when no `- [ ]` remains.

Rules when working inside the loop: don't edit `scripts/ralph.sh`, `PROMPT.md` or `.ralph/`
unless the task is about Ralph; never rewrite old entries in `PROGRESS.md`; no
`git commit` / `git push` unless the task asks; never `git checkout` / `reset` / `stash`
over the owner's in-progress changes. A full `bash tests/run_all.sh` (~6 min) is required
before marking a task `[x]`.

## Layout and dependency rules

Feature-first folders: `common/`, `player/`, `chicken/`, `crops/`, `farm/`, `world/`,
`ui/`. Each holds its own `scenes/`, `scripts/`, `resources/` (when needed),
`tests/` and `tests/fixtures/`.

- Features may depend on `common/`. `world/` is the composition root that instances the
  other features. Features never import each other in a cycle.
- `assets/` = raw art/fonts/audio (shared). `tools/` = dev-only previews and probes, not
  game code. `docs/` has a `.gdignore` so Godot does not import it.
- **Reusable scenes are the single source.** Instance them; never paste their children into
  another scene: `farm/scenes/farm.tscn`, `crops/scenes/crop_plot.tscn`,
  `common/scenes/interactable.tscn`, `chicken/scenes/chicken_flock.tscn`, etc. A test in
  `farm/tests/test_farm_scene.gd` pins this for plots.
- **Content is data, not code.** Items: one `ItemData` `.tres` per item in
  `common/items/`, listed in `item_catalog.tres`. Crops: one folder per crop,
  `crops/resources/<id>/<id>.tres` (one `CropData`), listed in `crop_catalog.tres`.
  Adding content must not require a code change. Catalogs are explicit lists, never
  directory scans. `crops/tests/test_crop_catalog.gd` enforces the crop layout.
- **No autoloads for game state.** `Inventory` (owned by Player), `ItemDB`, `CropDB`,
  `CropGrowthSystem` (owned by Farm) and `ChickenManager` are per-scene objects so tests
  start clean and state does not leak across scenes or test cases.
- **One owner per responsibility.** Farm owns the single `CropGrowthSystem` (the only
  growth clock) and the one `DirtLayer`. `CropPlot` owns soil state
  (`EMPTY → TILLED → SEEDED → READY`), `CropInstance` owns stage/water timers,
  `CropData`/`CropDB` own content. Callers go through Farm's public API
  (`till / plant / water / harvest / tick / get_plot_ahead`); never reach into plot
  internals.
- **Ids are `StringName`** (`&"wheat_seed"`, `&"egg"`). `PlayerConstants.Tool` is "which
  swing to animate", not an item category.
- Input actions live in `project.godot` (`[input]`: `walk_*`, `use_tool`,
  `select_chopping`, `select_tilling`, `select_watering`, `interact`, `care_feed`).
  Add new actions there — never hardcode keycodes in scripts.
- Physics layers (`layer_names` in `project.godot`): 1 Ground, 2 Player, 3 Interactable,
  4 Choppable.

## GDScript conventions

- Tabs for indentation, LF line endings, UTF-8.
- Static typing where practical: `var x := ...`, typed parameters/returns, typed arrays.
- `##` doc comments. Every non-trivial script starts with a file-level header saying what it
  owns and what it deliberately does not. Comments explain *why* and state invariants; do
  not restate the code.
- **`preload` instead of `class_name` references in scripts that must run from a bare
  `godot --script` call** (tests, DBs, and type references inside them):
  `const FooScript := preload("res://.../foo.gd")`. A `class_name` only resolves after
  Godot has written the class cache, which a fresh clone does not have. `class_name` is
  fine for scene-attached types.
- Guard `_ready()` / `_process()` with `if Engine.is_editor_hint(): return` in scripts
  attached to scenes that are also opened in the editor (`@tool` scripts, test rooms).
- Hand-written `.tres` catalogs use `Array[Resource]` and validate the concrete type on
  register. A typed `Array[ScriptClass]` in a hand-written `.tres` silently loads as an
  empty array when the class cache is missing. (Native-class arrays like
  `Array[Texture2D]` are fine.)
- Scripts that tick in `_process` and need deterministic tests expose `auto_tick` (Farm,
  CropGrowthSystem, ChickenManager); gameplay leaves it `true`, tests set it `false` and
  step manually.

## Tests

The project uses a custom `SceneTree` harness, not GUT. Harness: `tests/lib/test_case.gd`.

- A suite is `<feature>/tests/test_<name>.gd`, `extends "res://tests/lib/test_case.gd"`,
  sets `suite_name`, overrides `run_suite()`, and groups cases with
  `await _case("title", callable)`. The runner discovers suites with
  `find . -type f -path '*/tests/test_*.gd'` (sorted, `tests/lib` excluded), so fixture
  scripts in `tests/fixtures/` must NOT be named `test_*.gd`.
- Use harness helpers: `spawn_scene(path)`, `fresh(path)`, `clear_world()`, `frames(n)`,
  `press / release / tap(action)`, `check(name, got, want)`, `check_true`,
  `check_false`, `check_known_fail`. Assertions are explicit — nothing reports success by
  printing alone.
- Suites must be order-independent and deterministic: every case builds and tears down its
  own world; `clear_world()` frees spawned nodes and releases held input. Don't race
  `_process` — disable `auto_tick` and call `tick()` / `step()` with explicit values.
- `check_known_fail()` documents a still-open bug with the desired behaviour; it does not
  fail the run. When it starts passing the harness prints `KNOWN FIXED` — promote that
  assertion to `check()`. Never use it to hide a new regression. Current open known fails:
  2 chicken-yard overlap cases in `chicken/tests/test_chicken_yard.gd` (see README).
- Interactive test rooms: `<feature>/tests/fixtures/test_scene_<x>.tscn` plus a harness
  script that wraps the real scenes and adds HUD/debug controls only. Room tests
  (`test_<x>_room.gd`) instantiate the real scene and assert layout + behaviour.
- Tests run headless via `godot --headless --script` (no class cache), so use `preload`
  as described above. Keep suites fast and headless; visual checks belong in a test room.

## Workflow

- Read the relevant doc before editing a system (see Project). When behaviour, controls,
  layout or status changes, update `README.md`, `docs/architecture.md` and
  `docs/roadmap.md` in the same change.
- Non-obvious choices get a new numbered entry in `docs/decisions.md`: problem, decision,
  rejected alternatives, verified by. (D1–D10 already exist; D5 and D10 record fixed map
  collision bugs.)
- Verify with `bash tests/run_all.sh` and report the real counts. Do not call work done
  while a suite fails or while KNOWN FIXED appears without promotion. Keep the README's
  test summary in sync when counts change.
- Scope: the game is a cosy farming game. Crops are the core pillar; chickens + eggs are the
  only animals in scope for the MVP. There is no stamina, action limit or day/night cycle
  yet. Chicken MVP deliberately has **no** Needs, Condition, Friendship/Bond or Personality,
  and daily care flags never affect production — do not reintroduce them.
- Keep it simple: no new addons or dependencies, no speculative abstractions, no autoloads,
  no backwards-compatibility shims. Prefer editing an existing scene/resource over
  duplicating it.
- UI styling: every colour, border, font and spacing value lives in
  `ui/resources/game_ui_theme.tres` (type variations such as `ToolSlotSelected`).
  Scripts choose *which* variation (state); the theme decides *how* it looks (style). No
  `add_theme_*_override` in game UI (fine for one-off debug labels). All pixel values are
  whole numbers.
- `.godot/` is gitignored. `.gd.uid` files are tracked for every script — Godot 4.6
  generates them on import; commit them alongside new scripts and never delete them by hand.
- Commit messages: short imperative sentence in sentence case, no prefix
  (e.g. `Collect nest eggs with left click and mouse icon`).

## Gotchas

- **Tree sprite is centred.** Origin is mid-canopy; the trunk meets the ground 16 px below
  (`BaseTree.TRUNK_OFFSET`, `get_trunk_position()`). Collision and chop reach are anchored
  to the trunk. The stump sprite has `offset = (0, 8)` so its art lines up.
- **Crop sprite sheet** `assets/game/crops/crops.png` is a 6×2 grid of 16 px cells, one crop
  per row: `[seed bag, 4 growth stages, harvest]`. Columns 0 and 5 are icons for the matching
  `ItemData`; only the middle four are growth stages.
- `CropData.is_valid()` (data coherent) vs `is_plantable()` (valid and every stage has a
  sprite). An art-pending crop can be registered but cannot be planted. `stages = []` is
  only allowed when `stage_seconds` is also empty.
- `E` interaction: `Interactable.interaction_priority` first, then nearest. Eggs in the
  nest are mouse-only (left click) and are not in the `interactable` group, so `E` pets a
  chicken instead. Drops (e.g. wood) are still collected with `E`. The door ignores `E`
  mid-animation and refuses to close while the player overlaps the doorway.
- `Interactable` scene (`common/scenes/interactable.tscn`) reports proximity/intent only;
  the owner keeps the animation and collision. Plot components opt out of overlap selection
  so nearby plots cannot intercept `E`; Main aims at the farm cell in front of the player.
- Pixel font: `assets/ui/pixel_font_sproutlands.ttf`; chicken world text is tested to use
  only glyphs that exist in it.
- Never edit `.godot/` by hand (it is gitignored build cache; `godot --headless --path .
  --import` rebuilds it).
