# UI system

The current UI lives in `src/ui/`, drawn with Raylib and the shared BoldPixels font. Pixel buttons use `widgets.zig`; Mocha colors are defined in `theme.zig`. `ui_scale.zig` maps framebuffer pixels and input into the same logical canvas.

## Meadow HUD

The compact layout puts the honey meter at top left, Bee TV and pause at top right, and four actions along the bottom. The shop folds away. U or X in pause toggles the expanded layout, which keeps the unlocked roles visible. Both layouts keep number keys and D-pad directions tied to roles. The optional `compact_hud` save record defaults to compact on older saves.

Hover the meter to see storage cost and production details. Activating it buys one Storage level when affordable. The Research badge and Bee TV use the same affordability check. Honey gains are grouped to leave the hive visible. The book dot flags new Discoveries.

Events with a clock (votes, boosts, challenges and golden flowers) appear in a strip under the honey meter through `action_hud.drawEvents`. Everything else lives on the Today page of The Daily Buzz: headlines, gossip and the forecast. `newspaper.offer` adds a small button beside pause while the beetle has an unsold deal or the queen an unclaimed bonus. J or View opens the paper, and so does pause. The Colony page lists the permanent aura multiplier and radius.

Press I or L3 to open a stationary inspector. Previous and Next, left and right arrows, D-pad left and right, or LB/RB cycle through simulated slots. Reading one slot and drawing its marker take constant time, including when the renderer samples a large colony. The sample label distinguishes the representatives from the total colony. Close with I, L3, B, Escape or the Close button.

On macOS the borderless window uses the current monitor’s GLFW work area in window points. The usual framebuffer scaling still applies inside that window.

F6 or R3 starts a 48-second drifting camera loop over the meadow. Space or Y holds the current shot while the colony continues working. The camera only affects world drawing, so screen effects and the underlying grid stay in their original coordinate systems.

The existing card pairs the role with a personality and one contextual line. Deliveries take priority over rain and snow. Names and personalities follow field numbers, so a replacement in a reused slot inherits the same character. These are flavor only. No per-bee data, save records or simulation ticks are added. Flower cards and achievement banners wait during inspection. Achievements appear one at a time at bottom right when the meadow is active.

## Research

`research_map.zig` places all 28 upgrades and computes directional navigation. `ui/research_board.zig` renders the selected prerequisite paths, with levels, price, storage limits and the action in the adjacent inspector. Use arrows or the D-pad to move selection, drag or use the right stick to pan, and use Home or R3 to recenter. Zoom with the wheel, +/− or triggers. A click selects a cell. Enter or X invokes the displayed action, including following a missing requirement. Escape or B retraces the path. T or Y closes directly.

`upgrade_browser.zig` also provides Next up and five branch lists. Next up snapshots price order on entry, refreshes prices and levels in place, and appends newly eligible upgrades. Reopening the tab rebuilds the order. In the lists, D-pad up/down selects rows, left/right cycles detail controls and A selects. Selecting a row never spends honey. View jumps to Prestige from Research. Narrow screens separate the Royal Shop and ascension preview into tabs. The reset confirmation defaults to Cancel.

## Handbook

F1 or Start then Y opens an eight-chapter illustrated guide. LB/RB or Tab switches chapters. Left/right turns pages. X on a pad or B on a keyboard opens Discoveries. Exiting returns to the book, then to the screen that opened it. Gameplay tips link directly to relevant pages. The optional `handbook` save line stores discovered pages and previously seen hints across runs. Existing saves infer progress from the colony. Locks affect reading only.

## Guided tour

`lesson.zig` holds the steps and decides when each one is done. `game.zig` reports what is open and calls `paintedOne`, `cleared` and `hired`. `ui/lesson_view.zig` draws Bea's card on the meadow, a strip inside Research and the newspaper, and the question a new game opens with. Research gives up `lesson_view.strip` pixels at the bottom for it.

The meadow stops while the question is open. During the tour new votes, challenges, golden flowers, guests and handbook tips wait. Every step can be skipped, so running out of honey never blocks it. The clearing step needs a withered flower, so `stageWithered` in `game.zig` picks the closest one in view or lets an open flower wither, avoiding what the player planted when it can. The optional `tour` save line stores whether to ask on new games and the current step. Steps that need an open menu or a brush resume from the step before. Saves without the line never start a tour. `BT_TOUR=<step>` opens one for a capture.

## Planting and achievements

`plant_menu.zig` is a paint tray. `State.tool` is none, a flower or the eraser, and `draw` returns what the player clicked. `game.paintGardenStroke` applies the brush: empty soil plants for honey, a living flower takes a free plan, and a withered one clears, pays and replants. With no brush, a press on a withered flower clears it at once through the shared [spent bloom mask](flower-artwork.md#spent-blooms) and keeps its plan. Clicking any other tile does nothing. Brushes come from the Garden button (in both layouts), G, P, E or X, or from the card for a newly discovered flower. The eraser's reach comes from `garden_tools.Power`, set by its research level and filter.

`patterns.zig` holds the recipes for the six undiscovered flowers. Every half second it looks for finished patterns among planned, living flowers of the right kind, in all rotations and mirrors. Every three seconds there is a 20% chance that one gap, picked at random, sprouts an undiscovered flower. Gaps also decide what wind and gardeners seed there. Known flowers and bought hints are saved on the optional `species` line. Saves without it unlock everything.

`discoveries_view.zig` is a scrollable achievement book sharing the Steam/local tracker. New flower IDs are appended after the original three, and the original Botanical Trifecta still refers to Rose, Tulip, and Dandelion.

## Verification

Use throwaway `BT_SAVE_PATH` files. Set `BT_AUTOPLAY=1` with `BT_BOOK=wilt`, `BT_OPEN_TREE=1`, `BT_EXPANDED=1` or `BT_SHOP=1` to capture a specific view. See the [Deck playtest](../steam_input/README.md#meadow-and-research-playtest). Check English and Portuguese at 1280x800, 1920x1080, and increased UI scale; inspect unaffordable, storage-blocked, locked, purchased, and capped nodes. `zig build check`, `zig build test`, and the headless `zig build bench -Doptimize=ReleaseFast` cover compile, behavior, and simulation checks. Rendering captures require a display or Xvfb.

BoldPixels is loaded unchanged with point filtering and no extra letter spacing. The badge uses a 16px label; other UI sizes still follow the existing scale setting, so arbitrary window/UI scales are not guaranteed to be pixel-integer multiples. Attribution and the font notice ship with Steam staging and release archives.
