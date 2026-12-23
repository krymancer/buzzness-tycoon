# Buzzness Tycoon

Buzzness Tycoon is a simple game that I'm working on to learn Zig and have an excuse to use raylib.

## Concept

A chill, cozy idle game. On an isometric floating meadow, bees drift between flowers gathering pollen and carrying it back to the hive to make honey. Spend honey on bees and Research to unlock faster bees, bigger grids, labs, and prestige — then sit back and watch the little world hum along.

## Ambience & feel

The meadow is meant to be relaxing to leave running:

- **Day/night cycle** — a slow (~5 min) dawn → day → dusk → night loop with a gradient sky, drifting clouds, a rising/setting sun, a soft moon and a twinkling star field. The whole scene is lit by the current time of day.
- **A living world** — bees bob and buzz with soft shadows, flowers sway in the breeze and cast shadows, the hive gently breathes, and pollen-laden bees glow.
- **Fireflies** — daytime pollen dust warms into glowing fireflies at night.
- **Procedural audio** — the meadow plays a different tune each season. Listen for glass bells when butterflies visit and gentler arrangements at night and in the rain. [Hear all four seasons](docs/daily-buzz/meadow-suite.m4a).

## First jar of honey

A new game asks if you want a tour. Bea Buzz walks you through planting, hiring, Research and the market in about two minutes, and waits while you try each step. Skip a step or end the tour whenever you like. Turn the question off right there or in **Options → Game**. To take the tour later, pause and choose **Options → Game → Take the tour now**.

The sprouts need a little sunshine. Wait for flowers to open and watch the bees fly home with pollen. Each delivery makes honey. Hire another worker or try **Research → Instant Grow** to bloom a sprout automatically. A bent brown flower has retired. Click it to clear the tile and collect a little honey if you have room. Click as fast as you like.

- **Bees** opens the shop. **Garden** opens the paint tray. Pick a flower, then click or drag across the meadow to plant it. Clicking an empty tile picks up your last flower, and clicking a living one picks up its kind.
- On empty soil, planting costs the honey shown and starts a sprout. Over a living flower it is free and saves what grows there next. Over a wilted one it clears the tile, pays you for the chore and replants. If you are short on honey, empty soil waits for free growth.
- The **Eraser** sits at the end of the tray. Without research it clears wilted flowers and plans. Level 1 in **Research** erases any flower. Level 2 lets you choose all, living or withered.
- **Research** opens the honeycomb. Select a goal to see the paths leading to it and which levels are missing. The progress meter shows either the honey you need or the storage capacity the price requires.
- **Book** opens the illustrated Beekeeper's Handbook. The eight chapters cover the first delivery, gardening, new flowers, the crew, trading, seasons, research and Discoveries. Sealed pages explain how to open them. Temporary hints link to their own pages.
- The compact toolbar is the default. **U** switches to the expanded shop and status panels. The game remembers the layout. The little dot on the book marks a new Discovery.

## New flowers

A new meadow knows only roses and tulips. The other six grow from patterns. Paint the right flowers in the right places, leave the gaps empty, and a sparkling gap may sprout something new. It then joins the paint tray for good.

- Patterns run from 2 x 2 to 8 x 8 tiles and work in any direction. Later flowers need the earlier ones.
- Flowers that seeded themselves count once you paint over them, which is free.
- The handbook has a page for each flower. It starts as **???** with the size of the pattern. Pay honey for up to three hints, and the last one shows the whole pattern.
- A finished pattern keeps growing its flower for free.
- Discoveries and hints survive ascension and reset with New Game. Meadows saved before this update keep all eight flowers.

![A pattern page with two hints](docs/daily-buzz/pattern-page.png)

## The Daily Buzz

Open the newspaper with **J**, from the pause menu, or with **View** on a controller. **Esc** or **J** closes it. The colony and the calendar continue while you read. **F6** starts a slow camera tour. Press **Space** to hold or resume the shot and **F6** again to return to your original view. Press **I** once to open a fixed bee card. Use **Previous** and **Next** or the left and right arrow keys to browse. **I** or **Esc** closes the card. Nicknames follow simulation slots and can change as bees come and go.

Spring petals, summer sunshine, autumn leaves and winter snow rotate every five minutes of simulation. Each season has a little routine.

| Seconds into the season | What's happening |
| --- | --- |
| 15–65 | Butterflies cross the meadow. Spent pollen refills 50% faster, stacking with showers and Super Bloom. |
| 95–155 | The traveling beetle, announced beside the pause button, gives 20% off studio upgrades and sells a 15% honey bonus for 25 honey. |
| 205–265 | Show the queen your completed neighborhood contract in Market for an extra reputation point and 10% more honey. |

Twenty deliveries automatically complete the seasonal contract. The first three reputation points add cottages. Each of three studio levels adds 5% to deliveries. Studio and visitor bonuses add together, then multiply other boosts. Visitor bonuses expire at the end of the season. Ascending keeps reputation and resets the market, studio and calendar.

- **Market** trades one optional stock in honey. Quotes follow a repeating cycle every 30 seconds. Hold up to ten shares, with no debt. Selling needs enough free storage and never counts as bee income.
- **Flowers** shows the eight kinds. The ones you have not found yet show only the size of their pattern.
- **Colony** shows lifetime production and the last 60 seconds of income. **Archive** saves the eight most recent bulletins.
- **Today** welcomes returning players after a minute away. A hive with bees earns an estimate of 10% of the last saved honey rate for up to one hour, limited by storage. No offline bee deaths or missed deadlines. The calendar resumes where you left it.

## Meadow Guests

Small neighbours drop by when the garden suits them. A new guest says why it came. Look for the heart and click the guest, or point at it and press **A** on a controller, to say hello. Put the planting brush away first. A hello pays 25 seconds of current income, at least 40 honey, limited by free storage. Three hellos make a best friend, and each best friend adds 1% to every delivery. The reply shows your gift and progress.

| Guest | Comes for |
| --- | --- |
| Dot the ladybug | Three roses in bloom, by day |
| Turbo the snail | Rain, except in winter |
| Croak the frog | Two irises in bloom, at night |
| Pins the hedgehog | Autumn |
| Clover the bunny | Three dandelions in bloom, by day |
| Pip the robin | Winter |
| Digby the mole | Fifteen flowers in bloom |
| Maple the fox | Six kinds of flower in bloom, at night |

**Guests** in the newspaper keeps the list. Visits wait while a menu is open, and missing one costs nothing. Friendships survive ascension and reset with New Game.

![The guest book](docs/daily-buzz/guest-book.png)

## Styles and performance

**Options → Display** has three interface styles. Moonlight is the original look, Honeycomb is warm and dark, and Picnic is cream paper in daylight. The meadow, the bees and the handbook keep their own colours in all three.

| Moonlight | Honeycomb | Picnic |
| --- | --- | --- |
| ![Moonlight](docs/daily-buzz/style-moonlight.png) | ![Honeycomb](docs/daily-buzz/style-honeycomb.png) | ![Picnic](docs/daily-buzz/style-picnic.png) |

**Frame rate** follows the display by default. Pick 60 or 30 to save battery. The game rests at 30 whenever another window has focus. **Particles → Light** draws a third of the fireflies, petals, rain and snow for older graphics hardware. Nothing you can click changes.

## Bee TV

Bea Buzz, Bud Bloom, Polly Pollen and weather reporter Misty run the station. The meadow stays clear until something is on the clock: a vote, a boost, a challenge or a golden flower. Headlines, gossip and the forecast wait in the newspaper under **Today**. Bea hosts viewer votes, Bud covers golden flowers, and Polly calls the Hive Challenge. After 45 seconds in the meadow, a viewer vote opens at the top of the meadow. Pick one bonus within 25 seconds using the mouse or controller cursor.

- **Honey Rush** gives 50% more honey per delivery for 20 seconds.
- **Super Bloom** doubles growth and pollen refill for 20 seconds, stacking with rain.

Skipping a vote costs nothing. The next vote starts 150 meadow seconds after the offer or bonus ends. Golden flower alerts pause this countdown. Offers wait while menus are open. Active boosts follow simulation time. Broadcasts reset on ascension or restart.

### Special broadcasts

- **Golden Flower Alert** appears every 100–200 meadow seconds, waiting for other events to finish. Select Find to center the camera, then pick the glowing flower within 12 seconds. It pays one minute of current income with a minimum of 100 honey, limited to available storage. If storage is full, spend honey first.
- **Rainbow flowers** queue after a shower and pay 25% more than a golden flower. Both wait for the event panel.
- **Hive Challenge** starts 30 meadow seconds after a vote or its boost ends. Make two deliveries per bee in the starting swarm (capped at two per existing flower, minimum three total) within 45 seconds to win both boosts for 20 seconds. Only bee deliveries with the meadow open count. Missing the target costs nothing.

## Meadow bonuses

In Options → Game → Flower cards, choose All (default), Planting (previews only), or Off (keep the price without the stats). Hover a flower to see its life, pollen supply and yield after placement bonuses. The preview excludes bee and lab multipliers. A planting brush previews the layout before planting. Gold tiles mark a connected group of three or more flowers of one kind.

The **Today** page forecasts the next shower and counts down the rain. Showers last 30 seconds on a normal five-minute day. During rain, growth and pollen replenishment are 25% faster. Storage adds two honey sheds and a second storey at level 5. Honey Doubler powers a windmill, Lab Aura adds a glass tower, and your first ascension unlocks a permanent crown. Each addition reflects its own upgrade, so rebuilding after ascension leaves the crown in place. Returning bees have short golden trails at close zoom, limited to 32 carriers and disabled above 512 simulated bees. Large swarms show a representative sample of up to 256–4,096 bees depending on zoom and window size. This only affects rendering.

## Royal families

Open Prestige and choose Ascend to see three different families. Pick a queen, then confirm the reset. Her reign lasts until the following ascension. The Prestige footer shows her effects. Older saves start without a queen.

| Family | Silver bonus | Fixed trade-off |
| --- | --- | --- |
| Rosália | +100% growth and pollen refill speed | -20% flight speed |
| Voltária | +80% flight speed | -15% honey per delivery |
| Aurélia | +60% honey per delivery | -25% growth and pollen refill speed |
| Lunária | +300% honey at night | -30% honey by day |

Each card rolls Silver (75%), Gold (23%) or Prismatic (2%). Gold multiplies the bonus by 1.5 and Prismatic triples it. In the Royal Shop, Royal Blood adds 3 percentage points to Gold per level and Prismatic Genetics adds 2 to Prismatic. Both have five levels and draw from Silver. You can back out and improve the odds before confirming. Closing the panel and loading a save preserve the draw.

## Royal Harvest

After your first prestige, every five seconds of gameplay with at least one honey delivery earns two points. Keep 100 of each bee type for one bonus point and eight live SUPER flowers for another. Points persist across ascensions. Open Discoveries (B) for the current rate and lifetime total. Closed or paused games earn nothing.

First Crate, Honey Route and Royal Harvest unlock at 1,200, 4,200 and 8,400 points. Eight Petals requires all eight SUPER flower types together. Four Queens requires at least 25,000 of each bee type simultaneously.

The new Steam rows append after the original 21. Register harvest_points and the five achievements listed in docs/achievements.md before release. Regenerating all icons requires ImageMagick and Node 22.2+.

## Controls

### Steam Deck and controllers

- In the title screen, pause and Options, the **D-pad** or **left stick** moves between rows. **Left/right** changes a setting, **A** selects, **LB/RB** switches sections and **B** goes back.
- **Start** pauses. Press **Y** in pause to read the handbook or **X** to switch HUD layouts. In the book, **LB/RB** changes chapters, **D-pad left/right** turns pages and **X** opens Discoveries. **B** retraces the way you came.
- In the meadow, **Y** opens Research. Move between cells with the **D-pad**, zoom with **LT/RT**, pan with the **right stick** and recenter with **R3**. **A** selects under the cursor. **X** performs the action shown, which can buy a level or follow a missing requirement. **View** jumps to Prestige. **B** goes back.
- **X** opens or closes the paint tray. **LB/RB** changes the flower, and holding **A** paints. With the eraser at level 2, **D-pad left/right** changes the filter. **B** puts the brush away. With no brush, press **A** on a wilted flower to clear it.
- **View / Select** opens or closes The Daily Buzz. **LB / RB** cycle tabs, **D-pad** moves focus, **A** selects and **B** closes the paper. While reading, the D-pad moves through controls without hiring bees.
- **L3** toggles bee inspection. Use **LB/RB** or **D-pad left/right** to browse bees. **B** or **L3** exits. **R3** toggles cinematic mode. **Y** holds or resumes the camera. **B** or **A** also restores the HUD.
- Prefer to avoid stick clicks? Open **Daily Buzz → Colony** and select **Inspect bees** or **Cinematic** with **A**.
- **View → Today** pauses the active vote or flower timer and focuses the event. For a vote, choose with **left/right** and press **A**. For a rare flower, press **A** to center the camera and cursor, release, then press **A** again to collect. If storage is full, use **RB** to open Market, spend honey, then **LB** to return.
- Use the **left stick** or Deck right trackpad to point at votes or **Find**. Select with **A** or click the trackpad.

### Other shortcuts

- **F1** opens the handbook. **Tab** changes chapters. Left and right turn pages. **B** opens Discoveries and **Esc** returns to the same page.
- **Q** toggles the compact bee shop. **G** or **P** opens the paint tray. **1–8** pick a flower and **E** takes the eraser. Press **E** again to change its filter.
- **Mouse** — drag the meadow to pan and scroll to zoom. Click a wilted flower to clear it, or an empty tile to start painting. Clearing by hand keeps the next flower. The eraser cancels it.
- **H / Home** — recenter the hive at your current zoom. A button appears after panning or using Find.
- **Esc / controller B / right-click** — put the brush away.
- **1–4 / D-pad** — with no brush in hand, hire Worker (up), Swift (left), Efficient (right) or Gardener (down) bees.
- **Tab / LB / RB** — cycle the purchase quantity, or the flower while painting. Shift-click buys at least ten.
- **T / Y** opens Research. On the Tree tab, click a cell or move with arrows, drag to pan, use the wheel or **+/−** to zoom and **Home** to recenter. Select a requirement to follow it. **Enter / X** performs the displayed action. **Esc / B** retraces your steps. **T / Y** closes the tree directly.
- **Tab / LB / RB** switches research tabs. **Next up** keeps rows in place as prices change and appends new unlocks. Reopen the tab to sort by price. Scroll or use up/down to browse the list.
- **Prestige** in Research shows the route to unlocking it or opens the Royal Shop and an ascension preview. On narrow screens switch between the two panels with **Tab / LB / RB**. Ascending asks for confirmation.
- **B** — open the Discoveries achievement book. Scroll/right stick browses it. Click a filter or use Tab / LB / RB to cycle through All, Remaining, and Found.
- **WASD / arrows / right stick** — pan. **+/− / triggers** zoom.
- **Esc / controller B** — close the current menu or open pause. **Start** pauses from the meadow, and returns there from pause or Options.
- In the title screen, pause and Options, **up/down** or **W/S** moves between rows, **left/right** or **A/D** changes a setting, **Enter** selects and **Tab** switches sections. The mouse works everywhere too.
- **N** — mute / unmute audio.
- **Alt+Enter** — toggle fullscreen.
- **Cmd/Ctrl + / − / 0** — adjust/reset UI scale. Options has four sections: Game, Sound, Display and Controls.

New Game replaces the current save, including Prestige progress and Royal Jelly. Discoveries, lifetime counters, handbook notes and HUD preferences carry across runs.

The game captures an autosave every 10 seconds and writes it in the background. Pausing, ascending, and closing finish any pending write before saving the latest progress. Save
data is stored in the platform user-data directory so Steam installs and game
updates do not overwrite progress.

English and Brazilian Portuguese are included. On a fresh profile the game uses the supported Steam game language when available. Otherwise the initial language follows
the system locale, and can be changed from the title screen or pause menu.

Flowers: Rose, Tulip, Dandelion, Pink Tulip, Poppy, Hyacinth, Red Tulip, and Iris. The original three keep their save IDs and artwork; the additions use a pixel-preserving Catppuccin Mocha remap. See [flower artwork workflow](docs/flower-artwork.md).

For development, use a throwaway `BT_SAVE_PATH`. Set `BT_WINDOWED=1` and `BT_AUTOPLAY=1` to go straight to the meadow. `BT_LANG=pt_BR` overrides the language, `BT_PHASE=0..1` freezes the time of day, and `BT_UI_SCALE=X` sets a scale in framebuffer pixels. `BT_SHOOT=N` writes `bt_shot.png` after N frames and exits. For UI captures, use one of `BT_GUEST=fox`, `BT_PAPER=guests`, `BT_OPEN_OPTIONS=display`, `BT_BOOK=wilt`, `BT_QUEENS=1`, `BT_OPEN_TREE=1`, `BT_SHOP=1`, `BT_TOUR=ask` or `BT_EXPANDED=1`. `BT_STYLE=moonlight|honeycomb|picnic` picks the style.

To measure a change, add `BT_PERF=1` and `BT_UNCAPPED=1` to a `BT_SHOOT=900` run. It prints average update, draw and frame times after 90 warm-up frames. `BT_SEED=N` fixes the random seed and time step so two runs start alike.

## Screenshot

![The compact meadow during a butterfly migration](docs/daily-buzz/compact-meadow.png)

## Build

Requires **Zig 0.16** (uses `raylib-zig` 6.0.0).

You can use debug for vscode if you have the C/C++ extension. 

Or if you have Zig installed:

```shell
zig build run # this will build and run the project
```

Or: 

```shell
zig build 
./zig-out/bin/buzzness-tycoon.exe # or only buzzness-tycoon if in unix
```

## Daily Buzz beta

Pull requests targeting main produce a `daily-buzz-beta-PR…` archive in the Build Binaries workflow. Extract the archive for your platform. These GitHub artifacts are accessible to signed-in GitHub users with repository read access. PR builds cross-compile the Apple Silicon beta on Linux with the frameworks pinned by raylib. Main and tagged releases still use native macOS builds. No release or Steam deployment runs on a PR.

The title and pause menu show the beta build ID. Beta progress uses a separate file ending in `.daily-buzz`, including when overriding `BT_SAVE_PATH`. Steam achievements and stats stay local in beta builds. Pause and select **Feedback on GitHub** to open a public issue draft. Include the build ID, controls, what happened and what you expected. Review before submitting.

To build locally with Zig 0.16.0, run `zig build -Dbeta=true -Dversion=PR92-local -Doptimize=ReleaseFast --prefix zig-out/beta`. Normal builds default to the original save and Steam integration.
