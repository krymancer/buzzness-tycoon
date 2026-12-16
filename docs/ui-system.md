# UI system

The current UI lives in `src/ui/`, drawn with Raylib and the shared BoldPixels font. Pixel buttons use `widgets.zig`; Mocha colors are defined in `theme.zig`. `ui_scale.zig` maps framebuffer pixels and input into the same logical canvas.

## Meadow HUD

`hud.zig` uses a 48-logical-pixel strip: honey/capacity, income or a full-storage warning, and a thin meter. Hover (including the controller cursor) reveals overflowing production and hive/night multipliers. Selecting the strip focuses Storage in the existing tree. The translucent backing permits single-pass text instead of nine outline passes.

The shop only shows unlocked bee roles. Each row keeps its original number key and D-pad direction even when another row is hidden. Counts sit beside prices. Focus a row for role details, purchase estimates, milestones and storage advice. The tree badge shares a single affordability check with Bee TV. Instant Grow, Prestige and Discoveries stay on the right. The Colony page in The Daily Buzz lists the permanent aura multiplier and radius.

Bee TV shows a countdown between events. Hover the station for the ticker or its portrait for the cast. Weather forecasts, live events, full storage and calendar notices expand the strip automatically. Open Today with J or View to act on a vote or find a rare flower.

Press I or L3 to open a stationary inspector. Previous and Next, left and right arrows, D-pad left and right, or LB/RB cycle through simulated slots. Reading one slot and drawing its marker take constant time, including when the renderer samples a large colony. The sample label distinguishes the representatives from the total colony. Close with I, L3, B, Escape or the Close button.

On macOS the borderless window uses the current monitor’s GLFW work area in window points. The usual framebuffer scaling still applies inside that window.

F6 or R3 starts a 48-second drifting camera loop over the meadow. Space or Y holds the current shot while the colony continues working. The camera only affects world drawing, so screen effects and the underlying grid stay in their original coordinate systems.

The existing card pairs the role with a personality and one contextual line. Deliveries take priority over rain and snow. Names and personalities follow field numbers, so a replacement in a reused slot inherits the same character. These are flavor only. No per-bee data, save records or simulation ticks are added. Flower cards and achievement banners wait during inspection. Achievements appear one at a time at bottom right when the meadow is active.

## Upgrade tree

`tree_view.zig` is a full-screen pannable map. It opens at a readable scale, remembers selection/pan/zoom across visits, and provides Bees/Honey/Meadow/Colony/Labs shortcuts. Fit is an optional overview. Node selection and purchase are separate actions; dragging cannot purchase. Visible locked nodes remain controller-focusable.

The selected upgrade has a fixed inspector on wide logical canvases, or below the map on narrower ones. Its description, Now/Next effect, level/cap, missing prerequisites, and buy action stay readable independently of map zoom. ETAs live here rather than competing with card levels. "Cheapest" is a price hint, not a claim about the best strategy.

The simulation continues while full-screen views are open; the covered meadow is not rendered.

## Planting and achievements

`plant_menu.zig` lists all eight flowers with price and niche. `discoveries_view.zig` is a scrollable achievement book sharing the Steam/local tracker. New flower IDs are appended after the original three, and the original Botanical Trifecta still refers to Rose, Tulip, and Dandelion.

## Verification

Use throwaway `BT_SAVE_PATH` files. Check English and Portuguese at 1280x800, 1920x1080, and increased UI scale; inspect unaffordable, storage-blocked, locked, purchased, and capped nodes. `zig build check`, `zig build test`, and the headless `zig build bench -Doptimize=ReleaseFast` cover compile, behavior, and simulation checks. Rendering captures require a display or Xvfb.

BoldPixels is loaded unchanged with point filtering and no extra letter spacing. The badge uses a 16px label; other UI sizes still follow the existing scale setting, so arbitrary window/UI scales are not guaranteed to be pixel-integer multiples. Attribution and the font notice ship with Steam staging and release archives.

Tree cards use a 240×60 layout (previously 208×84), with two text rows and 50% larger effect icons. Standard headings are 20px and prices 18px; long localized headings scale down to preserve the full name. Row spacing is 84px instead of 108px. Buy-button currency is “Honey” in English and “Mel” in Portuguese.
