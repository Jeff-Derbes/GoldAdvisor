# GoldAdvisor — CLAUDE.md

Contextual gold-making recommendation engine for World of Warcraft: Midnight (Retail).
Active recommendations based on market conditions, personal performance history, and play style mood.

---

## Project Overview

**Elevator pitch:** A daily briefing for your gold-making session — surfaces top 3 methods ranked by personal GPH, market conditions, and how you want to play.

**Hard constraints:**
- Retail WoW only (Midnight expansion). No Classic/SoD.
- No external API calls — reads only from already-scanned AH addon data (Auctionator required, TSM optional).
- No AH automation, no route generation — those are TSM's and GatherMate2's jobs.

---

## File Structure

```
GoldAdvisor/
├── CLAUDE.md                # This file
├── GoldAdvisor-Spec.md      # Full original spec
├── GoldAdvisor.toc          # Addon manifest
├── Core.lua                 # Init, event registration, global state
├── DB.lua                   # SavedVariables CRUD, schema migration
├── Market.lua               # TSM / Auctionator API integration
├── Sessions.lua             # Session start/stop/log logic
├── Recommender.lua          # Scoring algorithm, output ranking
├── Config.lua               # Default settings, method/mood definitions, signal items
├── UI/
│   ├── MainFrame.lua        # Primary window, tab controller
│   ├── RecommendPanel.lua   # Recommendation output panel
│   ├── SessionPanel.lua     # Active session HUD overlay
│   ├── HistoryPanel.lua     # History + stats views
│   └── Widgets.lua          # Shared UI helpers (buttons, badges, etc.)
└── libs/
    └── LibStub.lua          # Minimal LibStub for optional AceDB support
```

---

## Core Architecture

### Global Namespace
`GoldAdvisor` — single addon table, never pollute global scope with other names.

### SavedVariables
- `GoldAdvisorDB` — account-wide: sessions array, methodStats cache, settings
- `GoldAdvisorCharDB` — per-character: active session state (survives /reload)

### Methods Enum (Config.lua)
```
herbalism | mining | dungeon | rare_farm | ah_flip | crafting
```

### Mood Enum (Config.lua)
```
mindless | active | ah_craft | quick | long_haul
```

### Opportunity Score Formula
```
Score = BaseGPH × MarketMod × RecencyMod × MoodMatch
```
- **BaseGPH**: personal avg GPH from sessions, falls back to `communityGPHDefaults`
- **MarketMod**: 1.25 (hot >20% above 14d avg) | 1.0 (normal) | 0.8 (slow >15% below)
- **RecencyMod**: 1.05–1.1 if spot not run in 3+ days
- **MoodMatch**: 1.0 if method matches mood, 0.5 if not (from MOOD_METHOD_MAP)

### Market Signal Labels
- `Hot` — current price >20% above 14-day avg
- `Normal` — within threshold
- `Slow` — current price >15% below 14-day avg

---

## Key WoW API Reference

| Need | API |
|---|---|
| Track gold changes | `PLAYER_MONEY` event + `GetMoney()` |
| Track loot | `CHAT_MSG_LOOT` event |
| Get item info | `GetItemInfo(itemID)` |
| Get item link | `select(2, GetItemInfo(itemID))` |
| Current time | `time()` (Unix) |
| Player name/realm | `UnitName("player")`, `GetRealmName()` |
| TSM price | `TSM_API.GetCustomPriceValue(source, itemString)` |
| Auctionator price | `Auctionator.API.v1.GetAuctionPriceByItemLink(addonName, link)` |
| Auctionator history | `Auctionator.API.v1.GetPriceHistoryByItemLink(addonName, link)` |
| Frame creation | `CreateFrame("Frame", name, parent, template)` |

### Dependency Detection (Core.lua after ADDON_LOADED)
```lua
self.hasAuctionator = (Auctionator and Auctionator.API ~= nil)
self.hasTSM         = (TSM_API ~= nil)
```
Auctionator is required for market features. TSM is optional — used for region avg fallback only.

---

## Session Schema (GoldAdvisorDB.sessions[n])

```lua
{
  id        = "timestamp-Charname-Realm",
  character = "Charname-Realm",
  method    = "herbalism",   -- enum key
  spot      = "Zone Name",   -- user label
  mood      = "mindless",    -- enum key
  startTime = 1711900000,    -- Unix timestamp
  endTime   = 1711903600,
  startGold = 1500000,       -- copper
  endGold   = 1568000,       -- copper
  gph       = 68000,         -- copper/hr, calculated on close
  items     = {
    [itemID] = { count = N, price = P },  -- price at session time
  },
  note      = "Optional user note",
}
```

---

## Open Questions / Notes

1. **Auctionator API** — verify `GetPriceHistoryByItemLink` exists in current Auctionator release before relying on it. May need fallback if not exposed.
2. **Signal item IDs** — Midnight herb/ore itemIDs are TBD until expansion launches. `Config.lua` has empty tables ready; this will be a one-line-per-item update.
3. **Loot log depth** — Phase 6 decision: log everything vs. price-threshold filter. Defer until Phase 6 performance testing.
4. **TSM API version** — `TSM_API` global vs newer `TradeSkillMaster` namespace — check at runtime.

---

## Development Phases

### Phase 1 — Foundation ✅ COMPLETE
- [x] TOC file + Core.lua skeleton (event registration, dependency check, slash commands stub)
- [x] SavedVariables init + DB.lua CRUD (init, session insert, methodStats rebuild, settings)
- [x] Config.lua (methods, moods, MOOD_METHOD_MAP, defaults, signal items stubs)
- [x] Basic main window with tab scaffold (MainFrame.lua, Widgets.lua)
- [x] Settings tab with toggles

### Phase 2 — Session Tracking
- [ ] Start/End Session flow (Sessions.lua)
- [ ] `PLAYER_MONEY` event tracking + gold delta calc
- [ ] Session save to DB
- [ ] Active session HUD overlay (SessionPanel.lua)
- [ ] History tab — session list view (HistoryPanel.lua)

### Phase 3 — Market Integration
- [ ] Auctionator API hook + price read (Market.lua)
- [ ] TSM supplemental hook
- [ ] Signal item registry (Config.lua population post-Midnight)
- [ ] Market modifier calculation + label output
- [ ] Market strip in Recommend tab

### Phase 4 — Recommendation Engine
- [ ] Scoring algorithm in Recommender.lua (BaseGPH × marketMod × recencyMod × moodMod)
- [ ] Mood filter bar (interactive)
- [ ] Top-3 recommendation output (RecommendPanel.lua)
- [ ] "Why this?" tooltip per recommendation
- [ ] One-click Start Session from recommendation

### Phase 5 — Stats & Polish
- [ ] By-Method aggregated stats view
- [ ] History timeline view
- [ ] Community GPH defaults (research + configure)
- [ ] Daily Briefing widget on login
- [ ] UI polish pass — colors, iconography, spacing

### Phase 6 — QoL & Release
- [ ] Slash commands (`/ga`, `/goldadvisor`)
- [ ] Item loot logging (hook `CHAT_MSG_LOOT`)
- [ ] Schema versioning + migration logic
- [ ] CurseForge packaging + README

---

## Coding Conventions

- All Lua files use the `GoldAdvisor` table as namespace (no globals except the two SavedVariables)
- Methods are defined as `function GoldAdvisor:MethodName()` using colon syntax
- Local helpers within a file use `local function` and are not exposed on the namespace
- Gold amounts are always stored in **copper** (integer). Convert to gold for display only.
- Timestamps use `time()` (Unix seconds)
- Session IDs: `startTime .. "-" .. UnitName("player") .. "-" .. GetRealmName()`
- Print addon messages with prefix: `"|cffFFD100GoldAdvisor:|r "` (gold color)
