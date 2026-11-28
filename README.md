# GoldGrind

GoldGrind is a World of Warcraft addon that ranks level-appropriate farms by estimated gold per hour. It targets **WoW: Forever (Interface 16001)** and includes a **Classic Era (11509)** interface entry.

## Install

1. Copy the GoldGrind folder into World of Warcraft's _forever_/Interface/AddOns/ directory. On Classic Era use _classic_era_/Interface/AddOns/. The game should see AddOns/GoldGrind/GoldGrind.toc.
2. Restart the game after a first install. If GoldGrind was already installed, replace the addon files and run /reload.
3. Type /gg. Install the TradeSkillMaster build for your client and sync its price data to use auction pricing. TomTom is optional and adds a navigation arrow and multiple spawn pins. GoldGrind has no bundled library dependencies.

## Read the estimates

- **Best Nearby** shows your current zone first, then other zones and known overseas farms. Within each group, the score discounts GPH by straight-line distance when the client provides coordinates. **Best Global** sorts by GPH.
- Recommendations cover levels L − 4 through L, starting at level 1. A row shows the eligible part of a mob's level range. Individual spawn clusters can still contain higher-level mobs.
- Expected copper per kill is average raw coin plus the sum of each tracked item's drop chance × average stack size × unit value. GoldGrind multiplies that by your kills per hour (KPH). Estimates are gross and cover the included drops.
- The default TSM price source is DBMarket. Missing prices use the vendor sell price. Bound and quest items use vendor prices, as do drops below the configurable auction cutoff (0.5% by default). Set it to 0% to include all auction prices.
- **Live KPH** starts using your recorded pace after three readable creature kills and at least a minute of sampling. It uses up to the last 15 minutes, including idle time. While waiting for a sample or when the client restricts kill data, GoldGrind uses your configured pace. /gg debug shows the active mode.
- Hover over a row for its location, coordinates, straight-line distance, and top drops. Click to navigate to the nearest listed spawn. Shift-click opens the zone map. Alt-click shows the listed spawn clusters with TomTom.
- Drag the window by its header or resize the expanded view from the bottom right. **HUD** shows the top five farms. Right-click the minimap button to toggle the HUD. **Cfg** controls pricing and KPH. GoldGrind saves those settings and the window layout between sessions.

## Commands

| Command | Action |
| --- | --- |
| /gg | Toggle the window |
| /gg show or /gg hide | Show or hide the window |
| /gg compact | Toggle the five-row HUD |
| /gg nearby or /gg global | Change the ranking mode |
| /gg config | Open or close settings |
| /gg reset | Reset position and size |
| /gg debug | Show pace, current map and position, dependencies, and the farm count |

## Update the farm data

The starter set contains 59 farms across Kalimdor and Eastern Kingdoms. It has at least one eligible farm at each character level from 1 through 60. NPC identities, levels, and representative spawn coordinates were checked against [QuestieDB's Forever NPC data](https://github.com/Questie/QuestieDB/blob/46d104c6a783afb088b25ff2fd335e04af51a266/data/Forever/foreverNpcDB.lua). Coin, vendor values, and a selection of direct creature drops use [CMaNGOS Classic-DB](https://github.com/cmangos/classic-db/tree/04bc47631b680b99cdfeee88488dafb5e871c207/Full_DB) as a baseline. Actual drops and prices can differ in Forever. The estimates omit tradeskill gathering from corpses, shared world drops, and conditional loot.

Edit tools/mobs_source.json, then run python tools/generate_db.py with Python 3.10 or later. A drop's rate is a probability from 0 to 1. Optional quantity is the average stack when it drops and defaults to 1. Run python tools/generate_db.py --check to verify the committed Lua matches the JSON.

## In-game checklist

- [ ] Run /console scriptErrors 1, then /reload. Confirm the v1.1.0 load message appears and /gg opens.
- [ ] Compare Best Nearby and Best Global in a starter zone. Move between spawn areas and level up to check that the distance and level range refresh.
- [ ] With a synced TSM installation, inspect a row tooltip for TSM prices. Try an invalid price expression, then disable TSM and /reload to check vendor fallback.
- [ ] Turn on Live KPH. Kill at least three creatures yourself or with your pet and allow at least a minute to elapse. Use /gg debug to check whether the client provides a live sample.
- [ ] Test a click with and without TomTom. Verify that Shift-click opens the right map and that Alt-click shows several pins where TomTom and multiple spots are available.
- [ ] Drag and resize the window, toggle HUD and collapse, change a setting, and /reload to check that the chosen layout and settings persist.
