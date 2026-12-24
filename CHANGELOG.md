# Changelog

## 0.5.0 — The Daily Buzz (unreleased)

- New games offer a short tour. Bea Buzz explains honey, planting, hiring, Research and the market one step at a time, with mouse, keyboard or controller. Skip a step, end it at any point, or quit and pick it up later. Options → Game turns the question off and can start the tour in any meadow.
- Paint your garden. Pick a flower from the tray and click or drag to plant it. The old popup is gone. Brushes only come from the Garden button, G or X, so clicking around the meadow never starts planting. The expanded toolbar has a Garden button too.
- Click wilted flowers as fast as you like to clear them, or paint straight over them to clear and replant in one stroke.
- The Removal Brush is now the Eraser, with two levels. The first erases any flower. The second lets you choose all, living or withered. It clears wilted flowers before you buy it.
- New games start with roses and tulips. Discover the other six flowers by painting patterns and leaving the gaps empty. The handbook shows ??? and the size of each pattern, and sells up to three hints for honey. Meadows saved before this update keep all eight flowers.
- News moved off the meadow and into The Daily Buzz. Only votes, boosts, challenges and golden flowers appear on screen. The beetle and the queen get a small button while they have something for you. The paper is also in the pause menu.
- Meadow Guests. Eight small neighbours visit depending on your flowers, the season, the weather and the time of day. Say hello for some honey. Three hellos make a best friend, worth 1% more honey per delivery, and friendships survive ascension. New guests say why they came and how to greet them, and each reply shows the honey and your progress. The Guests page in the newspaper shows who you have met and what brings the others.
- Three interface styles in Options → Display. Moonlight is the original, Honeycomb is warm and dark, and Picnic is cream paper.
- Choose a frame rate that follows the display, 60 or 30. The game used to draw as many frames as it could. It now rests at 30 in the background.
- The title screen, pause menu and Options now look and work alike. Move with the arrow keys, WASD, D-pad or stick, change a setting with left and right, and switch sections with Tab or LB/RB. Each row says what it does. Options has a Sound section with a mute switch, and the toolbar layout moved there from pause.
- Bees earn the same honey at 30, 60 or 120 frames a second. Slower frame rates used to earn up to a fifth less.
- The toolbar warns when three or fewer bees remain and says how to hire more. With no bees and no honey, it points to clearing withered flowers.
- Light particles for older graphics hardware. The meadow, night sky, snow and rain take much less work to draw in either setting.
- Fixed see-through toolbar buttons and bees that all had the same colour on Apple Silicon.
- The honey counter glides up as deliveries arrive and drops at once when you spend. Toolbar labels sit centred next to their counts.
- The meadow starts with a compact toolbar. Open the shop when needed, or switch back with U or Options → Game → Toolbar. The game remembers your layout.
- Read the illustrated Beekeeper's Handbook with F1 or Start then Y. New field notes and short optional hints follow discoveries in your garden. The notes survive both New Game and ascension.
- Research opens on a honeycomb of all 28 upgrades. Trace prerequisites, see missing levels and capacity, and switch to Next up for a stable shopping list. Y opens it on a controller, the D-pad selects and X takes the displayed action.
- Ascension previews the reset and starts confirmation on Cancel. The Royal Shop uses tabs when the two panels would be too narrow.
- Each flower now wilts in its own way. Look for a drooping stem, soft browns and faded petals. Hover to see an outline and clear it for a flurry of dry leaves. Clearing by hand saves the next planting plan.
- The hive lights up under the pointer and counts your pokes with a little buzz. The roof and upgrades count too.
- Options lists keyboard and controller controls side by side.
- Next up keeps upgrade rows stable while shopping. The bee shop shows lifespans and warns when three or fewer bees remain.
- Honey Exchange labels quotes and tracks average purchase price and potential gains on held shares. Older holdings show their value until the position is sold.
- New colonies get a first-delivery hint. Planting previews distinguish immediate planting from queued replacements.
- Rainbow flowers explain their honey bonus and show how to collect. Recenter the hive after Find with H, Home or the on-screen button.
- New Game explains what it replaces and what carries over. Discovery cards wrap long descriptions and label cross-run totals.
- Click a withered bloom or stem to clear the flower, even when it overlaps an empty tile. Transparent gaps still let you plant.
- Village buildings have their own edge tiles, and honey gains float above the hive.
- In Next up, trackpad scrolling moves one row at a time and stops at either end. See what you can afford, follow missing requirements and jump back to your goal.
- Fixed disappearing meadow tiles in summer, autumn and winter.
- A four-season meadow with migrating butterflies, snow flurries, rainbow flowers and seasonal visitors.
- Four seasonal tunes follow the weather and time of day. Butterflies join on bells, and busy hives play softer, less frequent delivery chimes.
- Borderless windows on Mac respect the menu bar and Dock.
- Inspect a bee with I or L3 to meet twelve personalities. The detective interviews tulips. The accountant wants a receipt for the pollen.
- A smaller bee shop shows prices and owned counts together. Inspection follows visible bees and gives their cards room.
- Bee TV reporters host viewer votes, delivery challenges, weather forecasts and golden flower hunts.
- The Daily Buzz brings a honey exchange, contracts, studio upgrades, a flower guide, colony charts and a welcome-back edition.
- Press I or L3 to browse bees with Previous and Next. J opens the newspaper. F6 or R3 starts a gentle camera tour, and Space or Y holds the shot. The calendar and archive use optional save records. Existing version 1 saves still load.

## 0.3.4 — 2026-09-06

- Reduced base bee lifespan from 8–16 minutes to 1–2 minutes. Bee Vitality and pollen-based life extensions still apply.

- Removed the persistent garden instructions panel. A 250-honey Removal Brush upgrade unlocks drag-to-remove flowers and plans, including whole Super flowers.

- Double-click a tech-tree card to buy it; storage-blocked purchases can upgrade capacity without changing the selected card.
- Bee purchases use a vertical stack of boxed rows, with a matching tech-tree button and the existing keyboard/gamepad shortcuts.
- Paint and erase garden plans, with brush previews and live layout bonuses. Plans survive save/load, shift with meadow expansion, and reset on a new run. Fast brush strokes fill gaps between pointer samples; erasing preserves living flowers.

- BoldPixels UI font with attribution; a stable tech-tree badge shows the full affordable-upgrade count.

- Five additional Mocha flowers: Pink Tulip, Poppy, Hyacinth, Red Tulip, and Iris. Rose, Tulip and Dandelion now share the same Mocha sprite treatment; existing save IDs and gameplay values are preserved.
- Readable upgrade cards, branch shortcuts, remembered map view, and a fixed inspector with explicit purchase controls.
- Upgrade levels remain visible; storage-blocked prices explain the blocker instead of showing impossible countdowns.
- A slim honey strip keeps the meadow visible; hover shows income, multipliers, and the price to upgrade Storage directly.
- Bee purchase details explain type, role, bulk price, ownership, and milestones. Affordable-upgrade counts use a stable badge.
- Discoveries opens from the HUD or an achievement notification and scrolls on smaller screens.
- Flower component slots are reused across turnover, bounding long-session component storage.
- Autosave disk writes run in the background; explicit saves drain older writes first.
- Headless benchmark texture initialization fixed; documentation refreshed.

- Honey Doubler replaces the old x2-to-x32 chain at the same price points, with old saves migrated.
- Full-screen Royal Shop and tree skip covered meadow rendering. Rotten flower textures are baked at load, and flower draw lists are cached.

## 0.3.3 — 2026-09-02

### New
- **Ascend to raise your caps.** Every repeatable tree node now has a
  per-run level cap that grows with each ascension (`Lv 12/40` on the
  node, "Ascend to raise the cap" on maxed tooltips). There is no hard
  ceiling: the economy can still reach infinity, it just takes many
  ascensions rather than one run. Caps also stop a monster first run
  from buying out the Royal Shop on run two.
- **Royal Shop needs Prestige this run.** Shop purchases now require the
  Prestige node in the current run, the same gate Ascend has; the shop
  stays browsable with a hint.
- **Queen's Count** (Royal Shop, 300 RJ): each bee type doubles its
  pollen at 10, 25, 50 and 100 owned, then at every doubling. Bee slots
  show `owned/next` and burst when a purchase crosses a milestone.
- **Drills**: a new tree column with one training node per bee type —
  ×1.1 speed and collection per level for that type only. Bee prices
  stay flat.
- **Tailwind**: all bees fly 15% faster per level.
- **Saddlebags**: bees visit one more flower per trip per level before
  flying home.
- **Flower types differ**: dandelion is cheap, quick and brief (5 honey,
  ×0.7 pollen); tulip is rich, slow and lasting (25, ×1.6); rose is the
  baseline. The plant chooser shows each niche.
- **Bees are mortal again** (8–16 min base, longer for busy bees). Bee
  Vitality now actually does something and caps at 10 (+2 per ascension).
  A small puff marks where a bee died.
- **Clearing rot by hand pays a little honey** (half a second of income,
  floor 5). Gardener sweeps pay nothing.

### Balance
- First-run caps: Honey Boost 10, Storage 30, Fertile Soil 15, Lab: Aura
  15, Grid Ring 10, Aura Reach 10, Tailwind 5, Drills 5, Bee Vitality 10,
  Saddlebags 4; each grows per ascension. Hardy Blooms now drops a flat
  10% per level and maxes at 6 where rot reaches 0%.
- Rule, enforced by a test: no upgrade's last level ever costs more than
  the tank Storage can build at the same ascension (Grid Ring was 160×
  over at prestige 0).

### Fixes
- **Crash** (`integer part of floating point value out of bounds`): with
  Swift, Tailwind and Drills stacked, a slow frame could make a bee
  overshoot its target and fly off to NaN. Bees now move at most to their
  target.
- Saves that had overflowed to `inf` load again; an `inf` run total is
  credited so the stuck player can finally ascend; spending from an
  infinite stockpile no longer produces NaN.
- `1e33` printed as `1000.00No` instead of `1.00Dc`.
- The tree centres on its full column span (the Drills column was
  clipped); the Royal Shop's rows fit seven items.
- The meadow stops growing at 127 cells, the size the bee simulation is
  built for.

## 0.3.2 — 2026-09-01

### Fixes
- **Ascend showed "Royal Jelly gained +0"** (and stayed disabled) once a
  run passed roughly 4.6e22 honey: the gain was clamped to `maxInt(u32)`
  as an f32, which rounds up to 2^32 and is out of range — in release
  builds that conversion read as 0. Royal Jelly is now a 64-bit counter
  (lifetime and spent), the gain is computed in f64, and saves with the
  larger numbers load in place.
- **Saves from before 0.3.0 could not ascend the run they were in.** 0.3.0
  started requiring the Prestige node in the current run (older builds
  only needed it once, and every ascend wiped it from the tree). A run
  carried over from an older build now gets the node granted on first load
  so it can finish the ascend it was working toward; runs after that buy
  it as usual.
- **Honey labels past `Dc`**: added `Ud`/`Dd` tiers so very long runs keep
  a readable suffix all the way to the f32 ceiling, and a non-finite
  honey value prints `inf` instead of garbage.

## 0.3.1 — 2026-08-26

### Performance: million-bee colonies — issue #59
- **Dense bee store** (`src/bees.zig`): bees are no longer ECS entities.
  Positions, AI state, pollen and lifespans live in one struct-of-arrays
  list swept linearly every frame — no per-bee hash lookups anywhere
  (simulation, rendering, saving, per-frame type census).
- **Simulation cap with a dormant surplus**: at most 50,000 bees are
  simulated; the rest of the colony is counted, saved and shown but not
  iterated. The simulated mix stays proportional to the colony (at least one
  of every owned type) and is rebalanced whenever purchases or deaths change
  it. Honey is unchanged — income is bounded by flower pollen, and the cap
  exceeds the claim slots of the largest meadow. Headless bench
  (`just sim-bench`): 1M bees on a 41x41 meadow, 0.31 ms per update frame
  (was ~262 ms per frame in the 2026-08-25 measurement).
- **Bees stay on the meadow**: idle bees that wander more than two tiles
  past the edge turn back toward the hive instead of blanketing the window.
- **Flower search scales with the meadow**: the target cache is sized for
  the largest grid (was capped at 512 flowers) and indexed by cell, so a
  bee scans the tiles around it rather than the whole cache; flowers past
  the first 512 are also drawn now, and off-screen flowers are culled.
- **Caps raised**: colony ceiling 1,000,000,000 per type (was 100,000 per
  type / 100,000 total on load); Grid Ring max level 10 → 20 and Royal
  Meadow 8 → 12 (largest meadow 81x81). "Land Baron" (max out Grid Ring)
  now requires level 20.
- **Wholesale Contract** (Royal Shop, 300 RJ, x2 per level, 4 levels): one
  more bulk-buy quantity step per level beyond Bulk Order's x1000 — x5000,
  x10K, x50K, x100K bees per click. A prestige perk, so it survives runs.
- **Seed Scouts** (bees branch, replaces Cleanup Crew at 15000): idle
  gardeners seek out empty tiles and fly there to plant — rot first, gaps
  second, pollen last. **Composting** now also does what Cleanup Crew did
  (gardeners hunt rotten flowers). Saves that owned Cleanup Crew own Seed
  Scouts.
- Dev: `zig build bench -- [bees] [grid] [frames]` / `just sim-bench`
  (headless update-side benchmark), `just swarm [bees]` (windowed run on a
  staged 1M-bee save), `sim N` line in the debug readout.

## 0.3.0 — 2026-08-26

### Achievements (Steam) — issue #53
- **Lifetime stats layer** in the save file (`stat` lines): lifetime honey,
  prestige count, SUPER flowers merged, rotten flowers cleared by gardeners,
  max bees alive. Profile-level: survive prestige and New Game.
- **21 achievements** (`src/achievements.zig`, EN + PT-BR copy): honey
  milestones, super flowers, prestige, colony, upgrade tree, and three hidden
  easter eggs. Unlocks persist in the save (`achievement` lines) and show an
  in-game banner; `docs/achievements.md` is the generated Steamworks sheet.
- **Steamworks binding at runtime** (`src/steam.zig`): loads
  `libsteam_api.so` / `steam_api64.dll` next to the executable, mirrors the
  stats and pushes unlocks; silent no-op without the library or Steam.
- Dev: `just achievements` (staged save one step from several unlocks),
  `just steam-dev`, `BT_STEAM=0`, `BT_RESET_ACHIEVEMENTS=1`,
  `just achievement-icons` (renders the 64×64 icons from game sprites).

## 0.2.6 — 2026-08-24

### New upgrades
- **Cleanup Crew** (bees branch, after Composting): gardener bees actively hunt
  rotten flowers and fly there to clear them.
- **Colony vitality column** (under Storage; buyable from the start, infinitely
  repeatable): **Fertile Soil** — flowers mature and re-pollen ×1.2/level;
  **Bee Vitality** — bees live ×1.2/level (already-living bees benefit too);
  **Hardy Blooms** — rot chance ×0.85/level.
- **Bulk Order** (grid column): level 1 adds ×50 to the bee buy cycle,
  level 2 adds ×100.

### Fixes
- D-pad / number-key quick buys now honor the selected ×10/×25 bulk quantity
  (they always bought a single bee before).

### UI
- Upgrade tree redesign: compact one-row nodes (effect icon + name + cost),
  the whole tree is ~25% shorter.
- Hovering a tree node shows a description tooltip with a live "Now → Next"
  line computed from the same formulas the game applies.
- All big numbers use the short honey format now (bee census, honey factor,
  rate, prestige totals): +675731072.0/s reads +675.73M/s.

## 0.2.1 — 2026-08-23

Merged in PRs #31, #34, #35, #36, #37. Steam Deploy workflow in PR #32.

### Progression & balance
- **Repeatable upgrades**: tree nodes can now be bought again to level up
  (geometric cost growth). Owned repeatables show `Name LvN` + next cost.
- **Honey**: new Honey x16 (3.5K) and Honey x32 (10K) nodes, plus repeatable
  **Honey Boost** (+25%/level, 8K ×1.5/level, uncapped).
- **Aura rework**: *Lab: Aura* is repeatable (+25% honey per level) and a new
  repeatable *Aura Reach* widens its radius (+1 tile/level, base 4). The Aura
  bonus now applies only to pollen from flowers inside the rings around the
  hive — the rings are gameplay, not decoration.
- **Burst and Bloom removed**; late-game buffs come from Instant Grow and Aura.
  Prestige now requires Aura Reach + Super Flowers.
- **Grow Speed / Grid Ring / Storage** collapsed from 3-node chains into single
  repeatable nodes (Grow: −1s/level down to 2s, 8 levels; Grid: +1 ring/level,
  10 levels; Storage: +500×1.6^level, uncapped). Old saves fold the legacy
  nodes into levels automatically.
- **Storage cap enabled** (it was silently disabled): honey stops at capacity,
  so Storage upgrades matter.
- **Flower spawning scales with meadow size** — fixes the ~500/s ceiling where
  the field stalled at ~25 flowers regardless of grid size.
- **Green Thumb** (repeatable, 8 levels): gardener plant chance 20% → +10%/level.
- **Composting** (one-shot): gardener bees clear rotten flowers they fly over.
- **Bulk bee buying**: ×1 / ×10 / ×25 chips in the shop (Shift-click = ×10).
- All flower types cost 10 to plant (they play identically).

### New mechanics
- **Rotten flowers**: when a mature flower's life ends it has a 60% chance to
  wither in place (grayscale, no pollen, blocks the cell). Click it to clear.
  Replaces the old "click the heart" rebirth bubble.
- **Plant chooser**: click an empty tile to plant a Dandelion / Rose / Tulip.
- The old tile popup (hive honey ×2 upgrade, per-flower upgrade, popup bee
  buying) is removed — the tree and side panel are the single upgrade path.

### UI
- **Aura pulse**: expanding lavender rings on the meadow around the hive;
  reach and ring count grow with Aura levels.
- **Sidebar footer**: Aura / Instant Grow status rows standardized as
  `[icon] Name: state`; Labs text removed from the left HUD.
- **HUD**: honey icon sized to the digits and vertically centred; reads
  `honey / capacity  ×factor  (+rate/s)` with a storage meter underneath
  (red + "STORAGE FULL" at the cap).
- **Title screen**: *Continue* / *New Game* when a save exists; New Game asks
  "Are you sure?" on a second click.
- Tree view: teal border on owned repeatables you can afford to level.

### Options & window
- **Options screen** (title screen and pause menu, replacing the language
  button): Window mode, Language, Volume slider, UI scale slider. Window mode
  and volume persist in the save.
- **Window modes**: Windowed / **Borderless** (default; Alt-Tab friendly) /
  Fullscreen (exclusive, for people who want true fullscreen). Alt+Enter
  toggles windowed ↔ the chosen mode. On macOS borderless keeps the menu bar
  visible (trade-off accepted for now).
- **Fixed mouse offset on Windows** in windowed/borderless modes at 125/150%
  display scaling (raylib reports the mouse in physical pixels there, in points
  on macOS).
- **Upgrade tree fits the panel** at large UI scales (layout scales down to
  60%), and scrolls/drag-pans when it still overflows.

### Saves
- New `level <id> <n>` lines; `is_rotten` flower flag. Old saves load.

### Dev / CI
- `BT_OPEN_TREE=1`, `BT_OPEN_PLANT=x,y`, `BT_OPEN_OPTIONS=1` open those UIs at
  start (screenshots).
- GitHub Actions bumped to Node 24 releases; `mlugg/setup-zig`.
- Manual **Steam Deploy** workflow (Actions → Steam Deploy → release tag).

### Known / next
- Per-bee-type upgrades (decide: flat vs. scaling bee prices).
- Tree node descriptions/tooltips; action-button layout + keyboard shortcuts;
  prestige rework.
- Balance knobs to watch after play-testing: `SPAWN_ROLLS_PER_CELL`
  (flower_spawning_system.zig), `ROT_CHANCE_PERCENT` (lifespan_system.zig),
  Lab: Aura 8K entry cost, starting storage cap 500.
