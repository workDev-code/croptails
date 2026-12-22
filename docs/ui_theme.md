# UI styling with Theme resources

## Where things live

| Path | Role |
| --- | --- |
| `ui/resources/game_ui_theme.tres` | The shared `Theme`. Colours, borders, fonts, spacing and type variations live here. |
| `ui/scenes/tools_panel.tscn` | The tool panel scene: tool buttons, a divider, seed buttons. Uses `ui/resources/game_ui_theme.tres`. |
| `ui/scripts/tools_panel.gd` | Behaviour only: connects buttons to the player and seed state, moves the highlight. |
| `world/scenes/main.tscn` (`HUD`) | A `CanvasLayer` so the panel stays fixed on screen. |

## Tools panel

Bottom-left, fixed size **167x44** (set in `tools_panel.tscn`). Left to right:
three tool slots (axe, hoe, watering can), a 1 px divider, and two seed slots
(wheat, eggplant). Icons are 16 px atlas regions; each slot is 28x28.

- Clicking a tool slot calls `Player.select_tool`; keys 1/2/3 do the same.
- Clicking a seed slot sets the crop that the next till-then-interact plants.
- The held tool gets `ToolSlotSelected`; the chosen seed gets `SeedSlotSelected`.

### Values

| Item | Value | Where |
| --- | --- | --- |
| Panel frame | `DarkWoodPanel`, 30x30 region, texture margin 4 on all sides, Tile on both axes | `game_ui_theme.tres` |
| Panel content margin | 0 (the frame is drawn by the texture margin) | `game_ui_theme.tres` |
| Container margin | 8 px on all sides (`MarginContainer/constants`); 8 + 151x28 content + 8 = 167x44 | `game_ui_theme.tres` |
| Container separation | 2 px (`HBoxContainer/constants`) | `game_ui_theme.tres` |
| Divider | `SlotDivider`: 1 px wide, 20 px tall, colour `#575e5c` | `game_ui_theme.tres`, `tools_panel.tscn` |
| Key and count labels | `SlotLabel`: font size 8, light text `#f3e5c2`, outline 2 px `#474a4b` | `game_ui_theme.tres` |
| Slot size | 28x28 minimum, all slots equal | `tools_panel.tscn` |
| Key labels | `1`, `2`, `3` at the top-left of each tool slot | `tools_panel.tscn` |
| Seed count | `xN` at the bottom-right of a seed slot; hidden until `set_seed_count()` is called | `tools_panel.tscn`, `tools_panel.gd` |
| Slot colours (normal) | dark fill `#474a4b`, border 1 px `#575e5c`, hover border `#c8a731`, pressed fill `#3a3f40`, light text `#f3e5c2`, outline `#474a4b` | `game_ui_theme.tres` |
| Slot colours (disabled) | fill `#2e3233`, border 1 px `#1f2223` | `game_ui_theme.tres` |
| Selected colour | yellow fill `#eae178` (sheet yellow), border 1 px `#c8a731`, dark text `#2e3133`, outline `#eae178` | `game_ui_theme.tres` |
| Key/seed font | `assets/ui/pixel_font_sproutlands.ttf`, size 8 | `game_ui_theme.tres` |
| Focus | `StyleBoxEmpty` (no focus rectangle) | `game_ui_theme.tres` |

All values are whole pixels. Texture filter stays at the project default
(Nearest, `textures/canvas_textures/default_texture_filter=0`).

## Variations

| Name | Base type | Used for |
| --- | --- | --- |
| `DarkWoodPanel` | `PanelContainer` | Panel frame |
| `SlotDivider` | `VSeparator` | Divider between tools and seeds |
| `SlotLabel` | `Label` | Key and seed count text |
| `ToolSlot` | `Button` | Tool slot, not selected |
| `ToolSlotSelected` | `Button` | Tool slot, held tool |
| `SeedSlot` | `Button` | Seed slot, not selected |
| `SeedSlotSelected` | `Button` | Seed slot, chosen seed |

Tool and seed slots share one palette so the two groups look the same. Normal
slots are dark; the selected slot is filled yellow with dark text.

Not yet done: the selection tween, and wiring `set_seed_count()` to the
inventory (no caller yet, so the count stays hidden in game).

## How styling works

1. **Theme** holds the defaults for a control type (`Label`, `PanelContainer`...).
2. A **type variation** is a named style that inherits from a base type. Set it
   on a control with `theme_type_variation`, e.g. `&"ToolSlotSelected"`.
3. A control's `theme` property (or a parent's) decides which theme applies.


## Changing the look

Edit the theme in the editor (open `ui/resources/game_ui_theme.tres` in the
Inspector, or select the `ToolsPanel` scene and use its Theme property).
Changes apply to every control that uses the theme, without touching code.

To add a variation: in the Theme editor add a type variation with a base type,
then set `theme_type_variation` in code or in the Inspector.

## Rules

- Do not call `add_theme_*_override` in game UI for colours or boxes. Put them
  in the theme so there is one place to change them. Overrides are fine for a
  one-off debug label.
- Scripts choose **which** variation to use (state); the theme decides **how**
  it looks (style).
- Keep `game_ui_theme.tres` the only `Theme` the game UI points at, so a whole
  UI can be restyled in one file.

## Verification

`ui/tests/test_tools_panel.gd` checks:

- the button count and that each button has an icon;
- the theme resource loads and defines `ToolSlotSelected` and `SeedSlotSelected`;
- the selected tool uses `ToolSlotSelected` and the others use `ToolSlot`;
- the selected seed uses `SeedSlotSelected` and the other uses `SeedSlot`;
- `select_tool` moves the highlight, and a press selects the tool on the player;
- re-selecting the same tool emits no signal;
- two seed buttons exist, a press selects that crop, and Main plants the
  selected seed;
- `main.tscn` wires the panel (`HUD/ToolsPanel`) to the player;
- key labels 1/2/3 exist on the tool slots;
- the seed count is hidden until `set_seed_count()` is called, then shows `xN`;
- the margin container uses 8 px on all sides.
