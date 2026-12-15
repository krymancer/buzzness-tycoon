# Buzzness Tycoon

Buzzness Tycoon is a simple game that I'm working on to learn Zig and have an excuse to use raylib.

## Concept

A chill, cozy idle game. On an isometric floating meadow, bees drift between flowers gathering pollen and carrying it back to the hive to make honey. Spend honey in the shop and upgrade tree to unlock faster bees, bigger grids, labs, and prestige — then sit back and watch the little world hum along.

## Ambience & feel

The meadow is meant to be relaxing to leave running:

- **Day/night cycle** — a slow (~5 min) dawn → day → dusk → night loop with a gradient sky, drifting clouds, a rising/setting sun, a soft moon and a twinkling star field. The whole scene is lit by the current time of day.
- **A living world** — bees bob and buzz with soft shadows, flowers sway in the breeze and cast shadows, the hive gently breathes, and pollen-laden bees glow.
- **Fireflies** — daytime pollen dust warms into glowing fireflies at night.
- **Procedural audio** — a gentle synthesized music-box loop plus soft pentatonic chimes when honey is delivered. No sample assets; it's all generated at startup.

## Bee TV

Bea Buzz, Bud Bloom and Polly Pollen report on the hive. Hover over the ticker to pause the headlines. Hover over the animated portrait or station logo to see the cast. Bea hosts viewer votes, Bud covers golden flowers, and Polly calls the Hive Challenge. After 45 seconds in the meadow, a viewer vote interrupts the broadcast. Pick one bonus within 25 seconds using the mouse or controller cursor.

- **Honey Rush** gives 50% more honey per delivery for 20 seconds.
- **Super Bloom** doubles growth and pollen refill for 20 seconds, stacking with rain.

Skipping a vote costs nothing. The next vote starts 150 meadow seconds after the offer or bonus ends. Golden flower alerts pause this countdown. Offers wait while menus are open. Active boosts follow simulation time. Broadcasts reset on ascension or restart.

### Special broadcasts

- **Golden Flower Alert** appears every 100–200 meadow seconds, waiting for other events to finish. Select Find to center the camera, then pick the glowing flower within 12 seconds. It pays one minute of current income with a minimum of 100 honey, limited to available storage. If storage is full, spend honey first.
- **Hive Challenge** starts 30 meadow seconds after a vote or its boost ends. Make two deliveries per bee in the starting swarm (minimum three total) within 45 seconds to win both boosts for 20 seconds. Only bee deliveries with the meadow open count. Missing the target costs nothing.

## Meadow bonuses

In Options → General → Flower cards, choose All (default), Planting (previews only), or Off (keep the price without the stats). Hover a flower to see its life, pollen supply and yield after placement bonuses. The preview excludes bee and lab multipliers. A planting brush previews the layout before planting. Gold tiles mark a connected group of three or more flowers of one kind.

Bee TV scrolls hive news and tips below the honey meter. Its weather panel shows a 15-second forecast before each daily shower, then counts down the remaining rain time. Showers last 30 seconds on a normal five-minute day. During rain, growth and pollen replenishment are 25% faster. Storage adds two honey sheds and a second storey at level 5. Honey Doubler powers a windmill, Lab Aura adds a glass tower, and your first ascension unlocks a permanent crown. Each addition reflects its own upgrade, so rebuilding after ascension leaves the crown in place. Returning bees have short golden trails at close zoom, limited to 32 carriers and disabled above 512 simulated bees. Large swarms show a representative sample of up to 256–4,096 bees depending on zoom and window size. This only affects rendering.

## Royal Harvest

After your first prestige, every five seconds of gameplay with at least one honey delivery earns two points. Keep 100 of each bee type for one bonus point and eight live SUPER flowers for another. Points persist across ascensions. Open Discoveries (B) for the current rate and lifetime total. Closed or paused games earn nothing.

First Crate, Honey Route and Royal Harvest unlock at 1,200, 4,200 and 8,400 points. Eight Petals requires all eight SUPER flower types together. Four Queens requires at least 25,000 of each bee type simultaneously.

The new Steam rows append after the original 21. Register harvest_points and the five achievements listed in docs/achievements.md before release. Regenerating all icons requires ImageMagick and Node 22.2+.

## Controls

- **Mouse** — drag the meadow to pan, scroll to zoom, click an empty tile to plant or a rotten flower to clear it.
- **1–4 / D-pad** — quick-buy Worker, Swift, Efficient, or Gardener bees.
- **Tab / LB / RB** — cycle the purchase quantity; Shift-click buys at least ten.
- **T / Y** — open the upgrade tree. Select a node to inspect its effect, requirements, and level cap; buy from the details panel. Named branch buttons jump to a readable view. Drag/right stick pans; wheel/triggers zoom; Home or Fit shows the overview.
- **B** — open the Discoveries achievement book. Scroll/right stick browses it. Click a filter or use Tab / LB / RB to cycle through All, Remaining, and Found.
- **WASD / arrows / right stick** — pan; **+/− / triggers** — zoom.
- **Esc / controller B** — close the current menu or open pause; **Start** pauses from the meadow.
- **N** — mute / unmute audio.
- **Alt+Enter** — toggle fullscreen.
- **Cmd/Ctrl + / − / 0** — adjust/reset UI scale. Options also includes language, display mode, sound, and controller settings.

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
