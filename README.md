# Buzzness Tycoon

Buzzness Tycoon is a simple game that I'm working on to learn Zig and have an excuse to use raylib.

## Concept

A chill, cozy idle game. On an isometric floating meadow, bees drift between flowers gathering pollen and carrying it back to the hive to make honey. Spend honey in the shop and Upgrades to unlock faster bees, bigger grids, labs, and prestige — then sit back and watch the little world hum along.

## Ambience & feel

The meadow is meant to be relaxing to leave running:

- **Day/night cycle** — a slow (~5 min) dawn → day → dusk → night loop with a gradient sky, drifting clouds, a rising/setting sun, a soft moon and a twinkling star field. The whole scene is lit by the current time of day.
- **A living world** — bees bob and buzz with soft shadows, flowers sway in the breeze and cast shadows, the hive gently breathes, and pollen-laden bees glow.
- **Fireflies** — daytime pollen dust warms into glowing fireflies at night.
- **Procedural audio** — the meadow plays a different tune each season. Listen for glass bells when butterflies visit and gentler arrangements at night and in the rain. [Hear all four seasons](docs/daily-buzz/meadow-suite.m4a).

## The Daily Buzz

Open the newspaper with **J** or its button by the honey meter. **Esc** or **J** closes it. The colony and the calendar continue while you read. **F6** starts a slow camera tour. Press **Space** to hold or resume the shot and **F6** again to return to your original view. Press **I** once to open a fixed bee card. Use **Previous** and **Next** or the left and right arrow keys to browse. **I** or **Esc** closes the card. Nicknames follow simulation slots and can change as bees come and go.

Spring petals, summer sunshine, autumn leaves and winter snow rotate every five minutes of simulation. Each season has a little routine.

| Seconds into the season | What's happening |
| --- | --- |
| 15–65 | Butterflies cross the meadow. Spent pollen refills 50% faster, stacking with showers and Super Bloom. |
| 95–155 | The traveling beetle gives 20% off studio upgrades and sells a 15% honey bonus for 25 honey. |
| 205–265 | Show the queen your completed neighborhood contract in Market for an extra reputation point and 10% more honey. |

Twenty deliveries automatically complete the seasonal contract. The first three reputation points add cottages. Each of three studio levels adds 5% to deliveries. Studio and visitor bonuses add together, then multiply other boosts. Visitor bonuses expire at the end of the season. Ascending keeps reputation and resets the market, studio and calendar.

- **Market** trades one optional stock in honey. Quotes follow a repeating cycle every 30 seconds. Hold up to ten shares, with no debt. Selling needs enough free storage and never counts as bee income.
- **Flowers** illustrates eight varieties. Leave one unplanned cell between a tulip and a rose or poppy along either grid axis. Natural reseeding there yields a pink or red tulip respectively.
- **Colony** shows lifetime production and the last 60 seconds of income. **Archive** saves the eight most recent bulletins.
- **Today** welcomes returning players after a minute away. A hive with bees earns an estimate of 10% of the last saved honey rate for up to one hour, limited by storage. No offline bee deaths or missed deadlines. The calendar resumes where you left it.

## Bee TV

Bea Buzz, Bud Bloom, Polly Pollen and weather reporter Misty report on the hive. Hover over the ticker to pause the headlines. Hover over the animated portrait or station logo to see the cast. Bea hosts viewer votes, Bud covers golden flowers, and Polly calls the Hive Challenge. After 45 seconds in the meadow, a viewer vote interrupts the broadcast. Pick one bonus within 25 seconds using the mouse or controller cursor.

- **Honey Rush** gives 50% more honey per delivery for 20 seconds.
- **Super Bloom** doubles growth and pollen refill for 20 seconds, stacking with rain.

Skipping a vote costs nothing. The next vote starts 150 meadow seconds after the offer or bonus ends. Golden flower alerts pause this countdown. Offers wait while menus are open. Active boosts follow simulation time. Broadcasts reset on ascension or restart.

### Special broadcasts

- **Golden Flower Alert** appears every 100–200 meadow seconds, waiting for other events to finish. Select Find to center the camera, then pick the glowing flower within 12 seconds. It pays one minute of current income with a minimum of 100 honey, limited to available storage. If storage is full, spend honey first.
- **Rainbow flowers** queue after a shower and pay 25% more than a golden flower. Both wait for the event panel.
- **Hive Challenge** starts 30 meadow seconds after a vote or its boost ends. Make two deliveries per bee in the starting swarm (capped at two per existing flower, minimum three total) within 45 seconds to win both boosts for 20 seconds. Only bee deliveries with the meadow open count. Missing the target costs nothing.

## Meadow bonuses

In Options → General → Flower cards, choose All (default), Planting (previews only), or Off (keep the price without the stats). Hover a flower to see its life, pollen supply and yield after placement bonuses. The preview excludes bee and lab multipliers. A planting brush previews the layout before planting. Gold tiles mark a connected group of three or more flowers of one kind.

Bee TV scrolls hive news and tips below the honey meter. Its weather panel shows a 15-second forecast before each daily shower, then counts down the remaining rain time. Showers last 30 seconds on a normal five-minute day. During rain, growth and pollen replenishment are 25% faster. Storage adds two honey sheds and a second storey at level 5. Honey Doubler powers a windmill, Lab Aura adds a glass tower, and your first ascension unlocks a permanent crown. Each addition reflects its own upgrade, so rebuilding after ascension leaves the crown in place. Returning bees have short golden trails at close zoom, limited to 32 carriers and disabled above 512 simulated bees. Large swarms show a representative sample of up to 256–4,096 bees depending on zoom and window size. This only affects rendering.

## Royal Harvest

After your first prestige, every five seconds of gameplay with at least one honey delivery earns two points. Keep 100 of each bee type for one bonus point and eight live SUPER flowers for another. Points persist across ascensions. Open Discoveries (B) for the current rate and lifetime total. Closed or paused games earn nothing.

First Crate, Honey Route and Royal Harvest unlock at 1,200, 4,200 and 8,400 points. Eight Petals requires all eight SUPER flower types together. Four Queens requires at least 25,000 of each bee type simultaneously.

The new Steam rows append after the original 21. Register harvest_points and the five achievements listed in docs/achievements.md before release. Regenerating all icons requires ImageMagick and Node 22.2+.

## Controls

### Steam Deck and controllers

- **View / Select** opens or closes The Daily Buzz. **LB / RB** cycle tabs, **D-pad** moves focus, **A** selects and **B** closes the paper. The meadow keeps its normal purchase shortcuts while the paper is closed.
- **L3** toggles bee inspection. Use **LB/RB** or **D-pad left/right** to browse bees. **B** or **L3** exits. **R3** toggles cinematic mode. **Y** holds or resumes the camera. **B** or **A** also restores the HUD.
- Prefer to avoid stick clicks? Open **Daily Buzz → Colony** and select **Inspect bees** or **Cinematic** with **A**.
- **View → Today** pauses the active vote or flower timer and focuses the event. For a vote, choose with **left/right** and press **A**. For a rare flower, press **A** to center the camera and cursor, release, then press **A** again to collect. If storage is full, use **RB** to open Market, spend honey, then **LB** to return.
- Use the **left stick** or Deck right trackpad to point at Bee TV votes, the station logo or **Find**. Select with **A** or click the trackpad. The paper is also clickable next to the honey meter.

### Other shortcuts

- **Mouse** — drag the meadow to pan, scroll to zoom, click an empty tile to plant or a rotten flower to clear it.
- **H / Home** — recenter the hive at your current zoom. A button appears after panning or using Find.
- **Esc / controller B** — put away the active planting brush. Planting immediately costs honey. An occupied tile keeps its flower and queues free regrowth once cleared. Reopen the picker to change or clear that plan.
- **1–4 / D-pad** — quick-buy Worker, Swift, Efficient, or Gardener bees.
- **Tab / LB / RB** — cycle the purchase quantity; Shift-click buys at least ten.
- **T / Y** — open Upgrades. Next up starts in price order and stays in place while you shop. Newly unlocked upgrades appear at the end. Reopen the tab to sort again. Switch branches with Tab or LB/RB. Browse with the wheel, arrows or D-pad up/down. Select a requirement to follow it. Enter or X performs the displayed action. Esc or B retraces your steps, then closes the tree.
- **B** — open the Discoveries achievement book. Scroll/right stick browses it. Click a filter or use Tab / LB / RB to cycle through All, Remaining, and Found.
- **WASD / arrows / right stick** — pan; **+/− / triggers** — zoom.
- **Esc / controller B** — close the current menu or open pause; **Start** pauses from the meadow.
- **N** — mute / unmute audio.
- **Alt+Enter** — toggle fullscreen.
- **Cmd/Ctrl + / − / 0** — adjust/reset UI scale. Options also includes language, display mode, sound, and controller settings.

New Game replaces the current save, including Prestige progress and Royal Jelly. Discoveries and lifetime counters carry across runs.

The game captures an autosave every 10 seconds and writes it in the background. Pausing, ascending, and closing finish any pending write before saving the latest progress. Save
data is stored in the platform user-data directory so Steam installs and game
updates do not overwrite progress.

English and Brazilian Portuguese are included. On a fresh profile the game uses the supported Steam game language when available. Otherwise the initial language follows
the system locale, and can be changed from the title screen or pause menu.

Flowers: Rose, Tulip, Dandelion, Pink Tulip, Poppy, Hyacinth, Red Tulip, and Iris. The original three keep their save IDs and artwork; the additions use a pixel-preserving Catppuccin Mocha remap. See [flower artwork workflow](docs/flower-artwork.md).

Dev/debug env vars: `BT_WINDOWED=1` launches in a window instead of fullscreen; `BT_AUTOPLAY=1` skips the title screen; `BT_LANG=pt-BR` overrides locale detection; `BT_SAVE_PATH=/path/to/save.txt` overrides the save location; `BT_PHASE=0..1` freezes the time of day; `BT_SHOOT=N` renders N frames, writes `bt_shot.png`, then exits; `BT_UI_SCALE=X` pins the UI scale factor (in framebuffer pixels), bypassing auto-fit and the saved preference.

## Screenshot

![Buzzness Tycoon Screenshot](.github/game.png)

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

Pull requests targeting main produce a `daily-buzz-beta-PR…` archive in the Build Binaries workflow. Extract the archive for your platform. These GitHub artifacts are accessible to signed-in GitHub users with repository read access. No release or Steam deployment runs on a PR.

The title and pause menu show the beta build ID. Beta progress uses a separate file ending in `.daily-buzz`, including when overriding `BT_SAVE_PATH`. Steam achievements and stats stay local in beta builds. Pause and select **Feedback on GitHub** to open a public issue draft. Include the build ID, controls, what happened and what you expected. Review before submitting.

To build locally with Zig 0.16.0, run `zig build -Dbeta=true -Dversion=PR92-local -Doptimize=ReleaseFast --prefix zig-out/beta`. Normal builds default to the original save and Steam integration.
