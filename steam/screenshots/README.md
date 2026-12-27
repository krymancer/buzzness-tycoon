# Steam screenshots — 0.5.0, The Daily Buzz

Eight original 1920 × 1080 framebuffer captures, in store order. No compositing,
colour correction, upscaling, or marketing text has been applied to the PNGs.
The JPEG contact sheet is a 4 × 2 review aid, not a store upload.

## Regenerate

Build this branch with Zig 0.16.0 (the machine-wide mise default may be newer):

```sh
mise exec zig@0.16.0 -- zig build -Doptimize=ReleaseFast -j4
bash steam/screenshots/capture.sh all
# Or regenerate one image:
bash steam/screenshots/capture.sh 03
```

The script only uses the game's framebuffer hook. It needs `DISPLAY=:0`, but
works while that X session is locked. It never sends desktop keystrokes, clicks,
or pointer movement. Every run copies the appropriate staged save into a
throwaway directory **inside this checkout**, uses that copy as `BT_SAVE_PATH`,
and removes the directory when finished. The authored saves stay unchanged.
No real player save is read or written. All three staged saves mute audio.

`BT_POINTER=x,y` is a small capture-only hook added with this set. It overrides
the in-game pointer in logical pixels only when `BT_SHOOT` is present. Negative
coordinates hide it outside the frame; the painting shot points at the missing
rose in the 3 × 3 poppy pattern. It does not synthesize a planting click.

`BT_ZOOM=factor` multiplies the initial meadow fit (0.5–4, also limited by the
normal game zoom bounds). `BT_CAM=x,y` centres the given tile, accepting fractional
coordinates. `BT_CAM=guest` follows the staged visitor. Both hooks only activate
when `BT_SHOOT` is present; camera framing is reapplied after window-size changes.
The summer shots use 1.25× framing (about 92% of the frame width); the painting
shot uses 1.75× centred on its pattern, and Maple uses a 2.1× close view.
Painting is captured at frame 45, before the first automatic two-second seeding
pass can fill the deliberately empty target.

## Stories and saves

| Screenshot | Story | Staged save |
| --- | --- | --- |
| `01-meadow-summer.png` | A thriving summer colony: eight species, SUPER blooms, clustered beds, 240 bees and migrating butterflies. | `saves/summer-meadow.txt` |
| `02-daily-buzz.png` | Bea presents the Today edition, a completed neighbourhood contract and an approaching-rain forecast. | `saves/summer-meadow.txt` |
| `03-paint-a-pattern.png` | Paint the final rose of a 3 × 3 pattern, with six species still hidden in the tray. | `saves/painting-pattern.txt` |
| `04-handbook-pattern.png` | The cream-paper handbook illustrates the 5 × 5 hyacinth recipe. | `saves/summer-meadow.txt` |
| `05-winter-guest.png` | Maple the fox visits a snowy night meadow surrounded by fireflies. | `saves/summer-meadow.txt` |
| `06-bee-tv.png` | Bea opens a live vote between extra honey and faster blooming over a busy meadow. | `saves/summer-meadow.txt` |
| `07-choose-your-queen.png` | Choose between Gold Aurélia, Silver Lunária and Silver Voltária for the next reign. | `saves/queen-court.txt` |
| `08-research-honeycomb.png` | Explore the research honeycomb and an affordable Grow Speed upgrade in the Honeycomb interface style. | `saves/summer-meadow.txt` |

The saves stage young, already-blooming flowers and living bee populations rather
than waiting for random sprouts. Ordinary flowers retain normal finite lifespans;
SUPER plants own their complete 2 × 2 footprints. The summer colony fills 352 of 361 tiles
with 320 ordinary blooms and eight SUPER plants; the remaining nine tiles leave
room around the hive. Same-species beds and 240 living bees keep the meadow
readable at thumbnail size. This dense save also backs the newspaper, vote and
winter visit. It has room in storage and all eight flower discoveries; the painting colony knows only Rose
and Tulip. Earned achievements are preloaded to avoid first-load toast overlays.
The queen save stages a later colony with Prestige unlocked and a saved draw.

## Exact capture commands

The `capture` function in `capture.sh` copies its second argument from `saves/`
to `$run_dir/save.txt`, changes into `$run_dir`, and runs this exact common command.
Scene arguments (`"$@"`) appear after the defaults so their values win:

```sh
env DISPLAY=:0 BT_WINDOWED=1 BT_W=1920 BT_H=1080 \
    BT_HIDE_DEBUG=1 BT_AUTOPLAY=1 BT_TOUR=off BT_LANG=en \
    BT_SEED=521 BT_UI_SCALE=1.5 BT_CALENDAR=320 \
    BT_SHOOT=120 BT_UNCAPPED=1 BT_POINTER=-100,-100 \
    BT_STYLE=moonlight BT_SAVE_PATH="$run_dir/save.txt" \
    "$@" "$repo_root/zig-out/bin/buzzness-tycoon"
```

These are the eight exact function calls used for the checked-in PNGs:

```sh
capture 01-meadow-summer summer-meadow.txt BT_PHASE=0.5 BT_SHOOT=360 BT_ZOOM=1.25 BT_CAM=9.5,9.5
capture 02-daily-buzz summer-meadow.txt BT_PAPER=today BT_CALENDAR=380 BT_UI_SCALE=1.35 BT_SHOOT=360 BT_ZOOM=1.25 BT_CAM=9.5,9.5
capture 03-paint-a-pattern painting-pattern.txt BT_PHASE=0.5 BT_BRUSH=rose BT_POINTER=640,409 BT_ZOOM=1.75 BT_CAM=8,12 BT_SHOOT=45
capture 04-handbook-pattern summer-meadow.txt BT_PHASE=0.5 BT_BOOK=hyacinth
capture 05-winter-guest summer-meadow.txt BT_PHASE=0.765 BT_GUEST=fox BT_CALENDAR=960 BT_SEED=523 BT_ZOOM=2.1 BT_CAM=guest
capture 06-bee-tv summer-meadow.txt BT_PHASE=0.5 BT_BEE_TV=1 BT_ZOOM=1.25 BT_CAM=9.5,9.5
capture 07-choose-your-queen queen-court.txt BT_PHASE=0.5 BT_QUEENS=1
capture 08-research-honeycomb summer-meadow.txt BT_PHASE=0.5 BT_OPEN_TREE=1 BT_STYLE=honeycomb
```

`BT_PHASE` is deliberately absent for the newspaper: the live countdown is only
shown with a running day clock. `BT_SEED` fixes the seed and the animation clock,
but simulation scheduling can still vary bee positions and honey totals slightly
between machines or runs. The saved scene, UI, dimensions and queen draw repeat.

The contact sheet command, also run by `capture.sh all`:

```sh
magick montage -background '#171724' -fill '#f9e2af' \
    -font DejaVu-Sans -pointsize 18 -label '%t' \
    steam/screenshots/0[1-8]-*.png -thumbnail 480x270 \
    -tile 4x2 -geometry +8+8 -quality 92 steam/screenshots/contact_sheet.jpg
```

## Validation

Every final PNG was opened and reviewed at both native 1920 × 1080 resolution
and Steam's 600 × 338 thumbnail size. The thumbnail check uses temporary copies:

```sh
magick steam/screenshots/01-meadow-summer.png -resize '600x338!' thumbnail.png
```

The thumbnails were inspected individually and discarded after review.
Checked for living flowers and bees, English text, clear scene subjects, readable
panels, safe UI edges, absent debug/achievement overlays, and no colony warnings.
The close painting and visitor compositions intentionally crop distant meadow
corners while keeping the brush, guest and speech bubble within the frame.
The ReleaseFast binary rendered all eight scenes successfully. Shell syntax,
Zig formatting and `git diff --check` passed. The test suite was not run because
of the known host GCC 16 `.sframe` test-linker incompatibility.

All eight planned subjects were captured. The fifth uses winter and Maple rather
than autumn and Pins; the eighth uses the research map in the Honeycomb style.
