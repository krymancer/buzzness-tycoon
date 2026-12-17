# Official Steam Input layouts

Ships the official default controller layouts with the game. The release
workflow copies this folder into every release archive, so it lands in the
Steam depots unchanged (`<install dir>/steam_input/`). Steamworks >
Application > Steam Input > Default Controller Configuration is set to
"Custom Configuration" with the path `steam_input/action_manifest.vdf`.

## Daily Buzz on Deck

The shipped layout already sends XInput Select (View), left and right stick clicks (L3/R3), both bumpers, the D-pad and A/B. The game handles these directly. View opens the paper, L3 toggles bee inspection and R3 toggles cinematic mode. LB/RB change pages while the newspaper is open. Colony also has clickable buttons for both modes. Keep the right trackpad set to mouse with a left click when re-exporting.

Check a new layout at 1280×800 in Game Mode. Open the paper, cycle tabs in both directions, use D-pad and A on a market action, and exit with B. Check that no bee purchase fires in the menu. During a vote, press View and check that D-pad left/right and A choose a boost while the timer waits. During a flower hunt, use View, A to find, then a separate A press to pick. Test both Colony buttons and stick clicks, then confirm votes and Find still work with the left stick and the trackpad.

### Meadow and Research playtest

Start with a fresh beta save. At 1280×800, run these checks once in English and once in Brazilian Portuguese. Do the first pass without touching the trackpads.

1. Press Start then Y. Change chapters with LB/RB, turn pages with the D-pad, open Discoveries with X and back out twice with B. Check that the same page reappears before returning to pause.
2. Switch HUD layouts with X in pause, resume and reopen the game. Check the saved layout. In the meadow, confirm that the D-pad hires the expected bee and LB/RB change the quantity.
3. Move the pointer above the toolbar and press X. Pick a brush. Check that choosing a brush costs nothing. Hold A over empty soil to plant, mark a living flower for replacement and put the brush away with B. Clear a wilted flower with A and check that its plan survives.
4. Open Research with Y and select Prestige with View. Follow a missing level with X and retrace it with B. Try the D-pad, right stick, triggers and R3. Check that LB/RB reach Next up, X buys only the shown level and Y closes the map. In an eligible save, confirm the ascension prompt starts on Cancel.
5. Repeat selection with the right trackpad. Check that dragging the map releases without buying an upgrade, and scrolling the list one row at a time stops at its ends. Put away the brush and verify the spent flower head and stem highlight the same tile.

## Updating the Steam Deck layout

1. On the Deck, tweak the layout in Game Mode as usual (game page >
   controller icon).
2. Switch to Desktop Mode, open Konsole, and run:

   ```bash
   steam "steam://dumpcontrollerconfig?appid=4980570"
   ```

   Steam writes the currently-applied layout VDF(s) into `~/Documents`.
3. Copy the Deck layout over `controller_neptune.vdf` in this folder,
   commit, and cut a release — the next Steam build carries it.

To add layouts for other controller types (Xbox, PS, Switch), dump them the
same way on a machine with that pad and add an entry under `configurations`
in `action_manifest.vdf` (`controller_xboxone`, `controller_ps4`,
`controller_switch_pro`, ...). Slot `"0"` per type is the default; higher
slots show as extra official layouts the player can pick.
