# GoldGrind (WoW: Forever)

A sleek, minimalist **World of Warcraft: Forever** addon that recommends the highest **Gold Per Hour (GPH)** mobs to grind in real time using **TradeSkillMaster (TSM)** pricing, your character's current level (`playerLevel - 4` to `playerLevel`), and your live world position.

---

## Features

- **Real-Time TSM Pricing:** Uses `TSM_API.GetCustomPriceValue` with your preferred price source (default `DBMarket`), automatically falling back to vendor sell price if TSM isn't installed or has no data.
- **Smart Loot Valuation:** Values soulbound (`BoP`) and quest items at vendor price only, and filters out ultra-rare lottery drops (default `< 0.5%`, configurable) so GPH stays realistic.
- **Manual or Live KPH:** Configure your expected Kills Per Hour (default `60`), or toggle **Live KPH** to dynamically compute your actual kill speed over a 15-minute rolling window.
- **Dynamic Level Filtering:** Automatically tracks your level and shows mobs between `playerLevel - 4` and `playerLevel`.
- **Location-Aware Modes:**
  - **Best Nearby:** Prioritizes profitable mobs in your current zone and closest travel distance.
  - **Best Global:** Ranks all eligible mobs worldwide purely by GPH.
- **One-Click Waypoints:** Clicking any mob sets a **TomTom** waypoint (if installed), falls back to a **native WoW map pin**, or opens the World Map directly (`Shift-click` always opens the map to the zone).
- **Sleek Dark UI:** Minimalist matte charcoal window with crisp 1px borders, warm gold accents, **Compact HUD** mode (top 5 mobs), rich hover loot breakdown tooltips, draggable/resizable frame, and a lightweight minimap button.

---

## Installation

1. Copy the entire `GoldGrind` folder into your WoW AddOns directory (e.g., `World of Warcraft\_classic_era_\Interface\AddOns\GoldGrind` or your *WoW: Forever* client's `Interface\AddOns\GoldGrind`).
2. Launch the game or run `/reload`.
3. **(Optional) Verify exact live Interface version:**
   In-game, run:
   ```text
   /run print((select(4, GetBuildInfo())))
   ```
   If the printed number isn't `16001` or `11508`, add it to the `## Interface:` line in `GoldGrind.toc` so the client doesn't flag the addon as out of date.

---

## Slash Commands

| Command | Action |
| :--- | :--- |
| `/gg` | Toggle main window |
| `/gg show` / `/gg hide` | Show or hide main window |
| `/gg compact` | Toggle Compact HUD (top 5) vs. Expanded view |
| `/gg nearby` / `/gg global` | Switch between Best Nearby and Best Global |
| `/gg config` | Open the inline settings panel |
| `/gg reset` | Reset window position and size to center |
| `/gg debug` | Print level, TSM/TomTom status, map ID, and DB count |

---

## Expanding the Mob Database

The starter database in `Data/Mobs.lua` is compiled from `tools/mobs_source.json` and covers 45+ classic 1–60 grinding spots across Kalimdor and Eastern Kingdoms.

To add new mobs or adjust *WoW: Forever*-specific drop rates:
1. Edit `tools/mobs_source.json`.
2. Recompile and validate with Python 3:
   ```bash
   python tools/generate_db.py
   ```
3. Run `/reload` in-game.

---

## In-Game Testing Checklist

- [ ] **Addon Load:** Confirm `[GoldGrind] v1.0.0 loaded.` appears in chat with zero Lua errors (`/console scriptErrors 1`).
- [ ] **TSM Connected:** Run `/gg debug` and verify `TSM: Connected` (or `Not Found (Vendor Fallback)` if testing without TSM).
- [ ] **Level Filtering:** Confirm the header badge reads `Lv (L-4)-L` and only mobs in that range appear.
- [ ] **Hover Tooltip:** Hover over a mob row and verify top drops, drop %, and `[TSM]` / `[Vend]` tags display cleanly.
- [ ] **Waypoints:** Left-click a mob to set a TomTom/native waypoint; `Shift+Left-click` to open the World Map to its zone.
- [ ] **Persistence:** Drag/resize the window, change a setting in `Cfg`, run `/reload`, and confirm position and settings persist.
