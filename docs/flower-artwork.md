# Flower artwork and Mocha conversion

The purchased source is **8flowers by Brysiaa**, a 96x128 transparent sheet containing eight rows and six stages per row. Keep the purchased original external; all eight flowers now use the same Mocha remap. The earlier hand-redrawn Rose, Tulip and Dandelion are preserved in git history and PR comparisons.

## Reproduce the new sprites

Install Pillow in a development environment, then run:

```sh
python tools/remap_flowers.py '/path/to/8flowers by Brysiaa.png'
```

The script reads the current Mocha constants from `src/theme.zig`, maps foliage and petal color families separately, preserves every alpha value, reverses the five living stages into seed-to-mature order, and enlarges by exactly 2x using nearest-neighbor sampling. It writes 160x32 strips for Rose, Tulip, Dandelion, Pink Tulip, Poppy, Hyacinth, Red Tulip, and Iris. This deliberately replaces the first three hand redraws with source-shape remaps at the user’s request; names, enum IDs, growth timing and balance are unchanged. Display names describe their in-game roles/appearance, not botanical identifications supplied by the artist.

Dandelion has a species-specific override: its source pink petal shades become Mocha white (`text`) with neutral shadows, and its center uses yellow with peach shading. This preserves its established in-game color identity without altering pixels or growth frames.

Color maps and enlarged comparisons go to `output/flower-comparison/`. The script verifies exact transparency preservation and that all visible remapped colors belong to Mocha. This is a palette adaptation; it does not add new outlines or redraw silhouettes.

## Spent blooms

A flower that has stopped producing pollen switches to the original pixel art in [src/wilt.zig](../src/wilt.zig). Each of the eight species has its own drooping silhouette on the same two-pixel grid as the living flowers. Muted brown stems and faded petals retain a hint of the original bloom. The leaf burst uses the same bark and straw colors. The game builds the atlas and its selection outline at startup. Regenerating the living flower strips leaves this art intact.

When changing a silhouette, check the bent stem, bright hover outline and clickable petals at different zoom levels. The hit mask follows the same pixels as the visible bloom, including larger SUPER flowers. Check [the meadow](daily-buzz/retired-flowers.png) and [the handbook illustration](daily-buzz/handbook-garden.png) together.

## Alternatives compared

- [Catppify](https://github.com/raluvy95/catppify): ran Mocha with noise 0 and 4. Alpha preserved.
- [Catppuccin Factory](https://github.com/Fxzzi/catppuccin-factory): ran its stock palette and the current [Mocha palette](https://catppuccin.com/palette/), through ImageGoNord 1.2.0. Alpha preserved. The stock palette predates current Mocha.
- Flower-aware remap: only current Mocha colors; light green/teal foliage matches the existing game's bright foliage more closely.

Direct converters map many saturated dark greens to gray or near-background colors. The flower-aware version retains readability against a dark meadow. The comparison images and the three previous game references are attached to PR #85 on the `pr-assets` branch.

An initial imagegen experiment was rejected because it changed shapes and frame alignment. None of its pixels are used by the game.

## Color identity

Each species has a distinct Mocha accent instead of inheriting the pack’s predominantly pink/purple hues. Source petal shades map to that accent with Mocha shadows; stems and leaves share the same green ramp.

| Flower | Mocha accent |
| --- | --- |
| Rose | Yellow |
| Tulip | Blue |
| Dandelion | Text (white), yellow center |
| Pink Tulip | Pink |
| Poppy | Peach |
| Hyacinth | Mauve |
| Red Tulip | Red |
| Iris | Teal |

`FLOWER_ACCENTS` documents the intended identity and `ROW_RAMPS` preserves it when regenerating the strips. All colors remain exact Mocha values; no silhouettes, alpha values or frame positions change.
