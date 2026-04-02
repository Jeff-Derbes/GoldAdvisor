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
- **RecencyMod**: flat 1.1 boost if method not run in 3+ days (`RECENCY_MOD_BOOST` in Config.lua)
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
| TSM price | `TSMAPI.GetCustomPriceValue(source, itemString)` — global is `TSMAPI`, NOT `TSM_API` |
| TSM region avg | `TSMAPI.GetCustomPriceValue("dbregionmarketavg", "i:"..itemID)` |
| Auctionator price (by ID) | `Auctionator.API.v1.GetAuctionPriceByItemID(addonName, itemID)` |
| Auctionator price (by link) | `Auctionator.API.v1.GetAuctionPriceByItemLink(addonName, link)` |
| Auctionator history | **Does not exist.** We roll our own via `GoldAdvisorDB.priceHistory` |
| Item info | `C_Item.GetItemInfo(itemID)` — `GetItemInfo()` deprecated since 10.2.6 |
| Frame creation | `CreateFrame("Frame", name, parent, template)` |

### Auctionator Public API (v1) — complete list
Only three functions exist in the supported API surface:
1. `Auctionator.API.v1.GetAuctionPriceByItemID(callerID, itemID)` → copper or nil
2. `Auctionator.API.v1.GetAuctionPriceByItemLink(callerID, itemLink)` → copper or nil
3. `Auctionator.API.v1.MultiSearch(callerID, terms)` → requires AH open

All other Auctionator functions are internal and may break without warning.

### Dependency Detection (Core.lua after ADDON_LOADED)
```lua
self.hasAuctionator = (Auctionator and Auctionator.API ~= nil)
self.hasTSM         = (TSMAPI ~= nil)  -- TSMAPI, not TSM_API
```
Auctionator is required for market features. TSM is optional — used for region avg fallback only.

### Price History Strategy
Since Auctionator exposes no history API, GoldAdvisor builds its own rolling record:
- Every time we read a price from Auctionator, `GA:RecordItemPrice(itemID, price)` stores `{price, time}` in `GoldAdvisorDB.priceHistory[itemID]`
- Entries older than 14 days are pruned on each write
- `GA:GetStoredPriceAvg(itemID, days)` returns the average over stored entries
- On first use (no history), `GetAggregateMarketMod` returns `1.0` (Normal) — degrades gracefully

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

1. **Auctionator history API — RESOLVED:** `GetPriceHistoryByItemLink` does not exist. Auctionator's public API has exactly three functions (see above). We build our own price history stored in `GoldAdvisorDB.priceHistory`.
2. **TSM global — RESOLVED:** Correct global is `TSMAPI` (not `TSM_API`). TSM v4.14.x, no rebrand, fully working in Midnight.
3. **Signal item IDs** — Midnight herb/ore itemIDs are TBD. `Config.lua` has empty tables ready; one-line-per-item update when datamined.
4. **Loot log depth** — Currently logs all items above 0 price. If performance is an issue, add a minimum-price filter in `LogLootItem`.
5. **Interface version** — Set to `120001` (WoW Midnight 12.0.1). Update when new patches release.

---

## Development Phases

### Phase 1 — Foundation ✅ COMPLETE
- [x] TOC file + Core.lua skeleton (event registration, dependency check, slash commands stub)
- [x] SavedVariables init + DB.lua CRUD (init, session insert, methodStats rebuild, settings)
- [x] Config.lua (methods, moods, MOOD_METHOD_MAP, defaults, signal items stubs)
- [x] Basic main window with tab scaffold (MainFrame.lua, Widgets.lua)
- [x] Settings tab with toggles

### Phase 2 — Session Tracking ✅ COMPLETE
- [x] Start/End Session flow (Sessions.lua) — includes `PromptStartSession` / `PromptEndSession` with StaticPopup dialogs
- [x] `PLAYER_MONEY` event tracking + gold delta calc — live GPH updates every second via C_Timer ticker
- [x] Session save to DB — `SaveSession` calls `RebuildMethodStats` cache
- [x] Active session HUD overlay (SessionPanel.lua) — draggable, shows gold/GPH/elapsed, prompts for note on end
- [x] History tab — Timeline (reverse-chrono) + By Method views with scroll frame

### Phase 3 — Market Integration ✅ COMPLETE (pending live data)
- [x] Auctionator API hook + price read — `GetAuctionatorPrice` + `GetAuctionatorHistoryAvg` in Market.lua
- [x] TSM supplemental hook — `GetTSMRegionAvg` in Market.lua; used as fallback when Auctionator data absent
- [x] Market modifier calculation + label output — `GetAggregateMarketMod`, `GetMarketLabel`, `GetMarketBadge`
- [x] Market strip in Recommend tab — live badge output in RecommendPanel.lua
- [~] Signal item IDs — Config.lua has empty tables ready; **blocked until Midnight launches** (one-line-per-item update)

### Phase 4 — Recommendation Engine ✅ COMPLETE
- [x] Scoring algorithm — `ScoreMethod` + `GetScoreBreakdown` in Recommender.lua
- [x] Mood filter bar (interactive) — mood buttons update `activeMood`, re-scores immediately
- [x] Top-3 recommendation output — `GetRecommendations` → displayed in three rows in RecommendPanel.lua
- [x] "Why this?" tooltip — `GetWhyText` rendered as `OnEnter` GameTooltip on each row
- [x] One-click Start Session from recommendation — calls `PromptStartSession` (spot name dialog)

### Phase 5 — Stats & Polish ✅ COMPLETE
- [x] By-Method aggregated stats view — `BuildByMethodView` in HistoryPanel.lua
- [x] History timeline view — `BuildTimelineView` in HistoryPanel.lua (reverse-chrono)
- [x] Community GPH defaults — hardcoded in Config.lua (`herbalism=60k, mining=55k`, etc.)
- [x] Daily Briefing widget — `UI/DailyBriefing.lua`; shown once/day via `GoldAdvisorCharDB.lastBriefingDate`; 2s delayed via `C_Timer.After` after PLAYER_ENTERING_WORLD; shows top market, best method this week, last session, today's pick
- [x] UI polish pass:
  - Spot label in recommendation rows now shows last used spot from session history (or blank)
  - RecommendPanel refreshes on tab show via `OnShow`
  - Market strip shows orange "Auctionator not found" when dependency missing
  - Session HUD gold delta colored green/red based on sign

### Phase 6 — QoL & Release ✅ COMPLETE
- [x] Slash commands (`/ga`, `/goldadvisor`) — both registered in Core.lua with full handler (open, start, end, status, help)
- [x] Item loot logging — `CHAT_MSG_LOOT` registered in Core.lua; `OnLootReceived` in Sessions.lua parses item link + count, snapshots Auctionator/TSM price, stores in `activeSession.items[itemID]`
- [x] Schema versioning + migration logic — bumped to v2; `MigrateDB` backfills missing `items = {}` and strips accidentally-persisted `currentGold` from v1 sessions
- [x] CurseForge packaging — `.pkgmeta` with externals (LibStub) and ignore list; `README.md` with full feature/usage/scoring docs

---

## Coding Conventions

- All Lua files use the `GoldAdvisor` table as namespace (no globals except the two SavedVariables)
- Methods are defined as `function GoldAdvisor:MethodName()` using colon syntax
- Local helpers within a file use `local function` and are not exposed on the namespace
- Gold amounts are always stored in **copper** (integer). Convert to gold for display only.
- Timestamps use `time()` (Unix seconds)
- Session IDs: `startTime .. "-" .. UnitName("player") .. "-" .. GetRealmName()`
- Print addon messages with prefix: `"|cffFFD100GoldAdvisor:|r "` (gold color)
