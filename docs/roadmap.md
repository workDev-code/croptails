# Roadmap

Scope decisions: the game is a cosy farming game. Crops are the core pillar;
animals are an expansion pillar and only chickens plus eggs are in scope for the
MVP. There is no stamina, no action limit and no day/night cycle yet — those need
player-experience data first.

Status legend: `[x]` done, `[~]` in progress, `[ ]` not started, `[!]` blocked.

---

## Phase 0 — Trustworthy foundation `[x]`

The goal is that verification stops depending on memory.

- [x] Repair the broken commit message that had engine output pasted into it
- [x] Commit the `project.godot` key ordering so `git status` stays clean
- [x] Restore the lost test coverage in-repo with a runner
- [x] Distinguish PASS / FAIL / KNOWN FAIL / SETUP ERROR and exit non-zero on failure
- [x] Write README, architecture and decision docs
- [x] Remove the dead sprite-frame generator script
- [x] Merge to `main`

**Acceptance:** `bash tests/run_all.sh` reports 68 passed, 0 failed, 1 known fail
and exits 0; the same holds on a copy with no `.godot/` cache.

---

## Phase 1 — Crop loop `[~]`  ← core of the game

- [x] Minimal inventory: `StringName -> count` map with a `changed` signal (`common/scripts/inventory.gd`, 65 assertions)
- [x] Item database: id to name, icon, category (`ItemData` + `.tres` catalog; 160 assertions)
- [x] Crop data resource: growth stages and timing (`CropData` + `CropDB`; `is_valid()` vs `is_plantable()`; 41 + 126 assertions)
- [x] Standalone crop test room: `crops/tests/fixtures/test_scene_crop.tscn` (visual data browser; 120 assertions)
- [x] Crop growth system: `CropInstance` + `CropGrowthSystem` (stages, water 2x/20s, pause, time scale, offline cap 8h; 116 + 74 assertions)
- [x] Growth test room: `crops/tests/fixtures/test_scene_crop_growth.tscn`
- [x] `CropPlot`: `EMPTY -> TILLED -> SEEDED -> READY` (soil state; growth stays in CropInstance)
- [x] Gameplay test room with the shipped Player: hoe, sow, water, harvest (111 assertions)
- [x] Terrain reuse: grass + dirt autotiles from `game_tile_set.tres`; farm owns the layers, plots only report state
- [x] Extract reusable `farm/scenes/farm.tscn` (+ `farm.gd`); test room and Main instance the same scene; 10-check `farm/tests/test_farm_scene.gd`
- [x] Instance Farm in Main without double terrain (island grass vs baked farm grass)
- [x] CropPlot is one reusable scene (`crops/scenes/crop_plot.tscn`); farms instance it instead of pasting sprite/collision/interactable per plot
- [ ] Refactor `tool.gd` target lookup (duck-typed `get_target_position()` / `hit()`)
- [x] Tilling works: hoe changes soil tile (Main and test room, via CropPlot)
- [x] Planting: seed item places a crop on a tilled plot (Main and test room; seed cost not charged)
- [x] Watering: accelerates growth (Main and test room; no water resource)
- [ ] Harvest: deliver the yield to Inventory (Main and test room already reset the crop to tilled soil)

Available art: `assets/game/crops/crops.png` is a 6x2 grid of 16px cells, one
crop per row (row 0 wheat, row 1 the purple root crop used for eggplant). Per
row: seed bag, four growth stages, loose harvest. Both shipped crops (wheat,
eggplant) use one row each, and those are the only crops in the catalog.
`tilled_dirt_wide_v2.png` is
already in the tileset with a Dirt terrain.

**Acceptance:** till, plant, water, wait, harvest, and see the count change.

---

## Phase 2 — Game feel `[ ]`

Phase 1 will work without this and will not be fun.

- [ ] Shake the sprite on hit (tree and plot)
- [ ] Dirt particles when tilling
- [ ] HUD hotbar showing the selected tool
- [ ] Interaction prompt when near a door
- [ ] Basic audio: chop, till, water, harvest

---

## Phase 3 — World polish and open bugs `[ ]`

- [ ] Fix B1: door must not close on the player, and must ignore input mid-animation
- [ ] Add a physics layer to `game_tile_set.tres`, split `Solid` from `Water`
- [ ] Furnish the house interior (`basic_furniture.png`)
- [ ] More trees with natural placement
- [ ] Fenced planting area (`fences.png`)

---

## Phase 4 — Animals `[ ]`

- [ ] Chickens wander and lay eggs (`free_chicken_sprites.png`, `egg_and_nest.png`)
- [ ] Chickens need a coop (`free_chicken_house.png`)
- [ ] Collect eggs into the inventory (`egg_item.png`)
- [ ] Cows produce milk (`free_cow_sprites.png`, `simple_milk_and_grass_item.png`)

---

## Phase 5 — Meta `[ ]`

- [ ] Save/load to `user://save.json`
- [ ] Title screen and pause menu
- [ ] Export builds for Windows and Linux

---

## Deferred by decision

| Feature | Why |
| --- | --- |
| Stamina / energy | Needs player-experience data first |
| Day/night cycle | Same |
| Shop and selling | Depends on inventory and crops landing first |
