# Map redesign preview (not implemented)

Mockup-only proposal for the world map. No game scene, script, tileset or test was changed.
All images are rendered from the existing game assets; only the layout is new.

## Images

- `map_overview.png` — full 44×28 tile island overview.
- `map_overview_annotated.png` — same overview with zone labels and key points.
- `map_spawn_view.png` — what the player sees at spawn with the 2× camera (20×11 tiles).
- `compare_overview.png` — current map next to the proposal.
- `compare_spawn.png` — current spawn frame next to the proposal.
- `tree_sprites_used.png` — the 3 complete tree sprites used (no cropped/incomplete variants).

## What the proposal changes

1. **Organic island silhouette** — rounded 30×18 tile landmass with ocean on every side instead of
   two rectangles meeting the grey clear colour.
2. **Connected hub** — farmhouse → stepping-stone path → fenced farm (4×3 plots) and fenced chicken
   yard, with a pond and coast decor. The spawn point sits on the path so the first frame shows
   house, farm, yard, pond and ocean instead of 83% empty grass.
3. **Ground clutter and depth** — 20 trees using only the 3 complete tree sprites from the sheet
   (small green, big green, big flowering), clustered flowers/tufts/rocks, crops in several
   growth stages, scattered chickens, y-sorted objects.
4. **Small exterior coop mockup** — uses `free_chicken_house.png` to show the intended scale;
   the final implementation can keep the walk-in `ChickenHouse` tilemap if preferred.

## Re-render

```bash
godot --path . --script tools/previews/map_redesign/render_map_preview.gd
python3 tools/previews/map_redesign/make_sheets.py
```
