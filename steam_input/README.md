# Official Steam Input layouts

Ships the official default controller layouts with the game. The release
workflow copies this folder into every release archive, so it lands in the
Steam depots unchanged (`<install dir>/steam_input/`). Steamworks >
Application > Steam Input > Default Controller Configuration is set to
"Custom Configuration" with the path `steam_input/action_manifest.vdf`.

## Daily Buzz on Deck

The shipped layout already sends XInput Select (View), left and right stick clicks (L3/R3), both bumpers, the D-pad and A/B. The game handles these directly. View opens the paper, L3 toggles bee inspection and R3 toggles cinematic mode. LB/RB change pages while the newspaper is open. Colony also has clickable buttons for both modes. Keep the right trackpad set to mouse with a left click when re-exporting.

Check a new layout at 1280×800 in Game Mode. Open the paper, cycle tabs in both directions, use D-pad and A on a market action, and exit with B. Check that no bee purchase fires in the menu. During a vote, press View and check that D-pad left/right and A choose a boost while the timer waits. During a flower hunt, use View, A to find, then a separate A press to pick. Test both Colony buttons and stick clicks, then confirm votes and Find still work with the left stick and the trackpad.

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
