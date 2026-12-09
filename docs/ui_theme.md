# UI styling with Theme resources

## Where things live

| Path | Role |
| --- | --- |
| `resources/ui/game_theme.tres` | The shared `Theme`. Colours, borders and type variations live here. |
| `scenes/ui/tools_panel.tscn` | The hotbar scene. Sets `theme = game_theme.tres` on its root. |
| `scripts/ui/tools_panel.gd` | Behaviour only: builds slots, picks icons, moves the highlight. |
| `scenes/world/main.tscn` (`HUD`) | A `CanvasLayer` so the panel stays fixed on screen. |

## Tools panel

Three 28x28 slots, bottom-left, with the axe, hoe and watering can icons (read
from `ItemDB`). The slot of the held tool is highlighted. Keys 1/2/3 change the
tool; `Player` emits `tool_changed`, and the panel listens to it.

## How styling works

1. **Theme** holds the defaults for a control type (`Label`, `PanelContainer`...).
2. A **type variation** is a named style that inherits from a base type. Set it
   on a control with `theme_type_variation`, e.g. `&"ToolSlotSelected"`.
3. A control's `theme` property (or a parent's) decides which theme applies.

Current variations in `game_theme.tres`:

| Name | Base type | Used for |
| --- | --- | --- |
| `ToolSlot` | `PanelContainer` | Unselected hotbar slot |
| `ToolSlotSelected` | `PanelContainer` | Selected hotbar slot (gold border) |

## Changing the look

Edit the theme in the editor (open `game_theme.tres` in the Inspector, or
select the `ToolsPanel` scene and use its Theme property). Changes apply to
every control that uses the theme, without touching code.

To add a variation: in the Theme editor add a type variation with a base type,
then set `theme_type_variation` in code or in the Inspector.

## Rules

- Do not call `add_theme_*_override` in game UI for colours or boxes. Put them
  in the theme so there is one place to change them. Overrides are fine for a
  one-off debug label.
- Scripts choose **which** variation to use (state); the theme decides **how**
  it looks (style).
- Keep `game_theme.tres` the only `Theme` the game UI points at, so a whole UI
  can be restyled in one file.

## Verification

`tests/test_tools_panel.gd` checks the slot count, icons, the theme variations
and that the highlight follows the player.
