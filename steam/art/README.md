# Buzzness Tycoon — Steam Store & Library Art (`0.5.0 — The Daily Buzz`)

This directory contains the reproducible HTML/CSS/Canvas templates and render script for every Steam Store, Library, Community, and Client graphic for **Buzzness Tycoon** (App ID `4980570`).

## Regenerating assets

From the repository root:

```sh
just capsules
```

This runs `bash steam/art/render.sh`, which:

1. Starts a temporary local static HTTP server (via `node` or `bun`) rooted at the repository so relative `sprites/*` paths and canvas pixel operations work cleanly.
2. Renders each HTML template in `steam/art/templates/` at its exact pixel dimensions using headless Firefox (`firefox --headless --screenshot --window-size=W,H`).
3. Extracts lossless RGBA transparency for `library_logo.png` and `client_icon.png` via dual-matte compositing (black + white passes) in ImageMagick 7 (`magick`).
4. Encodes JPGs with `4:4:4` chroma subsampling so pixel-art edges stay crisp, verifies exact dimensions and Steam's 5 MB size limit, and regenerates `steam/art/contact_sheet.jpg`.

### Dependencies

- `firefox` (headless screenshot mode)
- `magick` (ImageMagick 7)
- `node` or `bun` (for the ephemeral local static server)

No extra npm packages, Chrome, Playwright, or Python libraries are required.

## Editing templates

- `shared/base.css` — `@font-face` bindings (`sprites/boldpixels.ttf`, `sprites/baloo2.ttf`), Catppuccin Mocha variables from `src/theme.zig`, and the stacked honey-yellow title treatment with crisp pixel outline and drop shadow.
- `shared/meadow.js` — Shared deterministic pixel-crisp isometric meadow renderer using the real `sprites/*.png` assets at integer nearest-neighbour multiples, plus ports of the in-game sunset sky (`src/sky.zig`), softened grass tiles and upgraded Royal Beehive (`src/meadow_art.zig`), village cottages and Bee TV studio (`src/season_art.zig`), Bea Buzz (`src/ui/reporters.zig`), Meadow Guests (`src/guest_art.zig`), folded newspaper accent, bees, and migrating butterflies.
- `templates/*.html` — One self-contained template per Steam slot. Tweak title size/position in CSS or meadow placement/guests/flowers in the inline config object, then re-run `just capsules`.

## Steamworks upload map

All generated deliverables live in `steam/art/out/`.

| File | Dimensions | Format | Steamworks location | Notes |
| --- | --- | --- | --- | --- |
| `out/header_capsule.jpg` | 920 × 430 | JPG | **Store Presence → Graphical Assets → Header Capsule** | Title + full 0.5.0 sunset meadow. |
| `out/small_capsule.jpg` | 462 × 174 | JPG | **Store Presence → Graphical Assets → Small Capsule** | High-contrast title tuned for 231×87 and 184×69 list thumbnails. |
| `out/main_capsule.jpg` | 1232 × 706 | JPG | **Store Presence → Graphical Assets → Main Capsule** | Storefront feature carousel cover. |
| `out/vertical_capsule.jpg` | 748 × 896 | JPG | **Store Presence → Graphical Assets → Vertical Capsule** | Store browse / seasonal sale vertical grid. |
| `out/page_background.jpg` | 1438 × 810 | JPG | **Store Presence → Graphical Assets → Page Background** | Softened, darkened sunset meadow; no text. |
| `out/library_capsule.jpg` | 600 × 900 | JPG | **Store Presence → Graphical Assets → Library Capsule** | 2:3 vertical Steam Library shelf cover. |
| `out/library_header.jpg` | 920 × 430 | JPG | **Store Presence → Graphical Assets → Library Header** | Steam Library Recent Games header. |
| `out/library_hero.jpg` | 3840 × 1240 | JPG | **Store Presence → Graphical Assets → Library Hero** | Text-free panoramic sunset meadow; left safe zone reserved for the logo overlay. |
| `out/library_logo.png` | 1280 × 720 | PNG (alpha) | **Store Presence → Graphical Assets → Library Logo** | Transparent title wordmark positioned for the hero's lower-left safe area. Set logo pinning in Steamworks to **Bottom Left**. |
| `out/community_icon.png` | 184 × 184 | PNG | **App Admin → General Application Settings → Community Icon** | Pixel bee emblem on a golden honey circle (also usable in Steam Community Hub). |
| `out/client_icon.png` | 32 × 32 | PNG (alpha) | **App Admin → General Application Settings → Client Icon** | 1× native pixel bee on a dark-rimmed honey circle. Convert to `.ico`/`.zip` if required by an older Steamworks prompt (`magick out/client_icon.png out/client_icon.ico`). |

## Preview

`steam/art/contact_sheet.jpg` collects all eleven outputs alongside 231×87 and 184×69 small-capsule legibility checks and a `library_hero` + `library_logo` composite preview.
