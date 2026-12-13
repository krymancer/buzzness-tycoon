# Royal Harvest release checklist

## Steamworks

Use app 4980570, Stats & Achievements. [Full entry sheet](achievements.md) includes exact English and Brazilian Portuguese copy for each row.

1. Add the INT stat `harvest_points` with default 0, increment only enabled and max change unset.
2. Keep the existing 21 entries. Append the five visible achievements in the order below. For the three milestones use `harvest_points` with minimum 0 and the listed maximum. Leave the other two without a progress stat.
3. Extract the [icon ZIP](../steam/achievements/buzzness-achievement-icons.zip). For each API name use the matching PNG from both `icons/unlocked` and `icons/locked`.
4. Compare the current Steamworks localization export with the [API-name VDF](../steam/achievements/loc/api/4980570_loc.vdf) and [indexed VDF](../steam/achievements/loc/index/4980570_loc.vdf). Import only the matching scheme. Both cover all 26 entries in English and Brazilian Portuguese. Preserve any other existing translations.
5. Review the five entries and publish the Steamworks definitions when ready. Test a connected build before releasing the game update. Local-only testing cannot confirm Steam unlocks.

| API name | Name | Progress maximum | Unlock condition |
|---|---|---:|---|
| first_crate | First Crate | 1,200 | Harvest points |
| eight_petals | Eight Petals | — | All eight SUPER flower types alive at once |
| honey_route | Honey Route | 4,200 | Harvest points |
| four_queens | Four Queens | — | At least 25,000 of each bee type at once |
| royal_harvest | Royal Harvest | 8,400 | Harvest points |

![Achievement icons in order](../steam/achievements/icons/contact_sheet.png)

## Local playtesting on Windows

Build with `zig build -Doptimize=ReleaseFast`. Run the following from the repo root. Each mode disables Steam and uses a separate save under the ignored output directory. Subsequent launches resume that mode.

| Command | What to check |
|---|---|
| `tools\playtest.cmd` | Short days, flower cards and planting previews, cluster highlights and bee trails |
| `tools\playtest.cmd rain` | Continuous rain, Effects volume and mute |
| `tools\playtest.cmd hive` | Upgraded hive, rotating sails and crown |
| `tools\playtest.cmd progression` | Normal day length. Open Discoveries with B and check the filters and harvest rate after prestige. |

![Hive additions](hive-evolution.png)

The 3–5 hour completion target needs a full playthrough. At 4 points per productive 5-second window, Royal Harvest takes 2h55 after first prestige. At 3 points it takes 3h53m20s. At 2 points it takes 5h50. Time spent rebuilding or missing deliveries can extend these estimates.
