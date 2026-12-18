# UI system

The current UI lives in `src/ui/`, drawn with Raylib and the shared BoldPixels font. Pixel buttons use `widgets.zig`; Mocha colors are defined in `theme.zig`. `ui_scale.zig` maps framebuffer pixels and input into the same logical canvas.

## Meadow HUD

The compact layout puts the honey meter at top left, Bee TV and pause at top right, and four actions along the bottom. The shop folds away. U or X in pause toggles the expanded layout, which keeps the unlocked roles visible. Both layouts keep number keys and D-pad directions tied to roles. The optional `compact_hud` save record defaults to compact on older saves.

Hover the meter to see storage cost and production details. Activating it buys one Storage level when affordable. The Research badge and Bee TV use the same affordability check. Honey gains are grouped to leave the hive visible. The book dot flags new Discoveries.

The compact station shows the season or a live status between stories. Hover for news. Forecasts, votes and urgent events bring back the ticker automatically. Open Today with J or View to act on a vote or find a rare flower. The Colony page in The Daily Buzz lists the permanent aura multiplier and radius.

Press I or L3 to open a stationary inspector. Previous and Next, left and right arrows, D-pad left and right, or LB/RB cycle through simulated slots. Reading one slot and drawing its marker take constant time, including when the renderer samples a large colony. The sample label distinguishes the representatives from the total colony. Close with I, L3, B, Escape or the Close button.

On macOS the borderless window uses the current monitor’s GLFW work area in window points. The usual framebuffer scaling still applies inside that window.

F6 or R3 starts a 48-second drifting camera loop over the meadow. Space or Y holds the current shot while the colony continues working. The camera only affects world drawing, so screen effects and the underlying grid stay in their original coordinate systems.

The existing card pairs the role with a personality and one contextual line. Deliveries take priority over rain and snow. Names and personalities follow field numbers, so a replacement in a reused slot inherits the same character. These are flavor only. No per-bee data, save records or simulation ticks are added. Flower cards and achievement banners wait during inspection. Achievements appear one at a time at bottom right when the meadow is active.

## Research

`research_map.zig` places all 28 upgrades and computes directional navigation. `ui/research_board.zig` renders the selected prerequisite paths, with levels, price, storage limits and the action in the adjacent inspector. Use arrows or the D-pad to move selection, drag or use the right stick to pan, and use Home or R3 to recenter. Zoom with the wheel, +/− or triggers. A click selects a cell. Enter or X invokes the displayed action, including following a missing requirement. Escape or B retraces the path. T or Y closes directly.

`upgrade_browser.zig` also provides Next up and five branch lists. Next up snapshots price order on entry, refreshes prices and levels in place, and appends newly eligible upgrades. Reopening the tab rebuilds the order. In the lists, D-pad up/down selects rows, left/right cycles detail controls and A selects. Selecting a row never spends honey. View jumps to Prestige from Research. Narrow screens separate the Royal Shop and ascension preview into tabs. The reset confirmation defaults to Cancel.

## Handbook

F1 or Start then Y opens a seven-chapter illustrated guide. LB/RB or Tab switches chapters. Left/right turns pages. X on a pad or B on a keyboard opens Discoveries. Exiting returns to the book, then to the screen that opened it. Gameplay tips link directly to relevant pages. The optional `handbook` save line stores discovered pages and previously seen hints across runs. Existing saves infer progress from the colony. Locks affect reading only.

## Planting and achievements

The Garden palette selects a brush without spending honey. Opening `plant_menu.zig` on a tile instead remembers that target. The preview distinguishes immediate planting from a free replacement plan. With no brush active, the shared [spent bloom mask](flower-artwork.md#spent-blooms) lets a click or A clear a protruding flower while keeping its plan. The removal brush also deletes the plan.

`discoveries_view.zig` is a scrollable achievement book sharing the Steam/local tracker. New flower IDs are appended after the original three, and the original Botanical Trifecta still refers to Rose, Tulip, and Dandelion.

## Verification

Use throwaway `BT_SAVE_PATH` files. Set `BT_AUTOPLAY=1` with `BT_BOOK=wilt`, `BT_OPEN_TREE=1`, `BT_EXPANDED=1` or `BT_SHOP=1` to capture a specific view. See the [Deck playtest](../steam_input/README.md#meadow-and-research-playtest). Check English and Portuguese at 1280x800, 1920x1080, and increased UI scale; inspect unaffordable, storage-blocked, locked, purchased, and capped nodes. `zig build check`, `zig build test`, and the headless `zig build bench -Doptimize=ReleaseFast` cover compile, behavior, and simulation checks. Rendering captures require a display or Xvfb.

BoldPixels is loaded unchanged with point filtering and no extra letter spacing. The badge uses a 16px label; other UI sizes still follow the existing scale setting, so arbitrary window/UI scales are not guaranteed to be pixel-integer multiples. Attribution and the font notice ship with Steam staging and release archives.
