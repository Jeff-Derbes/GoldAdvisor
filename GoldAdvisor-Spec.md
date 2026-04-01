# GoldAdvisor — WoW Addon Project Spec

> A contextual gold-making recommendation engine for World of Warcraft: Midnight (Retail).  
> Tells you what to farm *right now* based on current market conditions, your personal performance history, and how you want to play.

---

## 1. Core Concept

Most gold-making addons are passive — they track what you're already doing or automate AH tasks. **GoldAdvisor is active**: it surfaces a prioritized recommendation before you start, so you spend less mental energy deciding and more time earning.

**The pitch in one sentence:**  
> "Like a daily briefing for your gold-making session — here's what the market looks like, here's what you've performed best at, here's what to do."

---

## 2. Feature Set

### 2.1 Mood/Mode Filter
A quick-select bar at the top of the main panel. Filters recommendations by engagement style so the addon respects how you want to play, not just what's theoretically most profitable.

| Mode | Description |
|---|---|
| `Mindless` | Low-attention farming — herb/ore circuits, mob grinds |
| `Active` | Engaged play — dungeon soloing, rare farming, PvP raw gold |
| `AH / Crafting` | Market work — flipping, crafting for profit, cancel scanning |
| `Quick Session` | Under 30 min — favors fast-turnaround methods |
| `Long Haul` | 1hr+ — favors high GPH ceiling spots regardless of effort |

---

### 2.2 Session Tracker
Tracks and **persists** every farming session. This is the core data engine — everything else feeds off it.

**Per session, records:**
- Method (e.g., `herbalism`, `mining`, `dungeon`, `rare_farm`, `ah_flip`, `crafting`)
- Spot/label (user-defined short name, e.g., "Waking Shores Herbs")
- Mood mode used
- Character + realm
- Start/end timestamps
- Gold delta (raw gold earned)
- Item loot log (itemID + count + price at time of session)
- Calculated GPH (smoothed)
- Manual notes (optional short text field)

**Session flow:**
1. Open GoldAdvisor → pick a recommendation or manually select method/spot
2. Hit **Start Session**
3. Farm normally — addon tracks gold delta passively in background
4. Hit **End Session** → prompts for optional note → saves to DB

---

### 2.3 Market Awareness
Hooks into **Auctionator** (primary) and **TSM** (supplemental, if present) to read price data already on the client. No external API calls — uses what you've already scanned.

Auctionator is the baseline dependency. Its scan data is the source of truth for current prices and price history. TSM data is read opportunistically when available to fill gaps (e.g. region averages), but the addon is fully functional with Auctionator alone.

For each farmable method, GoldAdvisor tracks a set of **"signal items"** — the key commodities that indicate whether a method is above or below its baseline value.

**Examples:**
| Method | Signal Items |
|---|---|
| Herbalism (Midnight) | Midnight-expansion herbs (itemIDs TBD at launch) |
| Mining (Midnight) | Midnight-expansion ores (itemIDs TBD at launch) |
| Dungeon farming | Method-specific drops (configurable per season) |
| Crafting | Key reagents vs finished goods spread |

> **Note:** Signal item IDs will be populated once Midnight launches and the new gathering materials are datamined. Config.lua is designed to make this a one-line-per-item update.

**Market signal output:**  
Each method gets a **Market Modifier** label: `🔥 Hot`, `✅ Normal`, `📉 Slow`.  
Calculated from: `(current price / 14-day avg) - 1`. Hot = >20% above avg, Slow = >15% below.

---

### 2.4 Recommendation Engine
Combines three signals into a ranked list of top 3 recommendations.

**Opportunity Score formula (per method/spot):**

```
Score = BaseGPH × MarketMod × RecencyMod × MoodMatch
```

| Factor | Logic |
|---|---|
| `BaseGPH` | Your personal avg GPH for this method/spot (from session history). Defaults to community estimate if no personal data yet. |
| `MarketMod` | 1.0 = normal, 1.25 = hot market, 0.8 = slow market |
| `RecencyMod` | Slight boost (1.05–1.1) if you haven't run this spot in 3+ days — encourages variety and freshness |
| `MoodMatch` | 1.0 if method matches selected mood, 0.5 if it doesn't — ensures off-mood methods are deprioritized but not hidden |

**Output panel shows:**
- Rank 1–3 with method name, spot suggestion, estimated GPH, market signal badge
- "Why this?" tooltip explaining which factors drove the score
- One-click **Start Session** from any recommendation

---

### 2.5 History & Stats Panel
A secondary tab showing your personal farming history and aggregate performance.

**Views:**
- **Timeline** — recent sessions in reverse chronological order, gold earned, GPH, method tag
- **By Method** — avg GPH, total gold, session count, best/worst session per method
- **Market Trends** — price history chart for signal items (sourced from TSM historical data if available)

---

### 2.6 Daily Briefing Widget (Optional / Phase 2)
A small collapsible HUD shown on login or first open per day.

Displays:
- Top market opportunity right now (hottest signal item vs avg)
- Your best-performing method this week
- "Last session" summary (method, GPH, gold earned)
- One recommended method for today

---

## 3. Technical Architecture

### 3.1 File Structure

```
GoldAdvisor/
├── GoldAdvisor.toc          # Addon manifest
├── Core.lua                 # Init, event registration, global state
├── DB.lua                   # SavedVariables CRUD, schema migration
├── Market.lua               # TSM / Auctionator API integration
├── Sessions.lua             # Session start/stop/log logic
├── Recommender.lua          # Scoring algorithm, output ranking
├── Config.lua               # Default settings, method/mood definitions
├── UI/
│   ├── MainFrame.lua        # Primary window, tab controller
│   ├── RecommendPanel.lua   # Recommendation output panel
│   ├── SessionPanel.lua     # Active session HUD overlay
│   ├── HistoryPanel.lua     # History + stats views
│   └── Widgets.lua          # Shared UI helpers (buttons, badges, etc.)
└── libs/
    └── LibStub.lua          # (Optional) for AceDB or other libs
```

---

### 3.2 SavedVariables Schema

Stored in `GoldAdvisorDB` (account-wide) and `GoldAdvisorCharDB` (per-character).

```lua
-- Account-wide
GoldAdvisorDB = {
  version = 1,  -- for schema migration

  sessions = {
    -- Array of session records
    {
      id        = "1711900000-Charname-Realm",  -- timestamp + char for uniqueness
      character = "Charname-Realm",
      method    = "herbalism",     -- enum key from Config.lua
      spot      = "Waking Shores", -- user label
      mood      = "mindless",      -- enum key
      startTime = 1711900000,      -- Unix timestamp
      endTime   = 1711903600,
      startGold = 1500000,         -- in copper
      endGold   = 1568000,
      gph       = 68000,           -- copper/hr, calculated on close
      items     = {
        -- [itemID] = { count, priceAtSession }
        [210781] = { count = 42, price = 800 },
      },
      note      = "Good respawns today",
    },
  },

  -- Aggregated stats cache (rebuilt from sessions on demand)
  methodStats = {
    ["herbalism"] = {
      sessions  = 12,
      totalGold = 820000,  -- copper
      avgGPH    = 68000,
      bestGPH   = 91000,
      lastRun   = 1711900000,
    },
  },

  settings = {
    defaultMood          = "mindless",
    tsmEnabled           = true,
    auctionatorEnabled   = true,
    showDailyBriefing    = true,
    marketHotThreshold   = 0.20,  -- 20% above avg = "Hot"
    marketSlowThreshold  = -0.15, -- 15% below avg = "Slow"
    communityGPHDefaults = {
      -- Fallback estimates when no personal data exists
      herbalism  = 60000,
      mining     = 55000,
      dungeon    = 45000,
      rare_farm  = 35000,
      ah_flip    = 80000,
      crafting   = 70000,
    },
  },
}

-- Per-character (tracks active session state so /reload doesn't break it)
GoldAdvisorCharDB = {
  activeSession = nil,  -- populated during a live session
  lastLoginGold = 0,
}
```

---

### 3.3 Market.lua — Price Integration

**Auctionator integration** (primary):
```lua
-- Auctionator exposes a versioned API
local function GetAuctionatorPrice(itemLink)
  if not Auctionator or not Auctionator.API then return nil end
  -- Returns current scanned price in copper
  return Auctionator.API.v1.GetAuctionPriceByItemLink("GoldAdvisor", itemLink)
end

-- Price history (Auctionator stores scan history natively)
local function GetAuctionatorHistoryAvg(itemLink, days)
  if not Auctionator or not Auctionator.API then return nil end
  -- Returns table of { price, time } entries; we average over `days`
  local history = Auctionator.API.v1.GetPriceHistoryByItemLink("GoldAdvisor", itemLink)
  if not history or #history == 0 then return nil end

  local cutoff = time() - (days * 86400)
  local sum, count = 0, 0
  for _, entry in ipairs(history) do
    if entry.time >= cutoff then
      sum   = sum + entry.price
      count = count + 1
    end
  end
  return count > 0 and math.floor(sum / count) or nil
end

local function GetMarketModifier(itemLink)
  local current = GetAuctionatorPrice(itemLink)
  local avg     = GetAuctionatorHistoryAvg(itemLink, 14)
  if not current or not avg or avg == 0 then return 1.0 end
  return current / avg
end
```

**TSM supplemental** (optional, used for region-level data when available):
```lua
local function GetTSMRegionAvg(itemID)
  if not TSM_API then return nil end
  local itemString = "i:" .. itemID
  return TSM_API.GetCustomPriceValue("dbregionmarketavg", itemString)
end
```

**Dependency check on load:**
```lua
-- In Core.lua after ADDON_LOADED
function GoldAdvisor:CheckDependencies()
  self.hasAuctionator = (Auctionator and Auctionator.API ~= nil)
  self.hasTSM         = (TSM_API ~= nil)

  if not self.hasAuctionator then
    print("|cffff9900GoldAdvisor:|r Auctionator not found — market features disabled. "
          .. "Please install and scan Auctionator for full functionality.")
  end
end
```

**Signal item registry** (in Config.lua):
```lua
-- Item IDs populated post-Midnight launch from datamining
-- Auctionator uses item links, so we resolve IDs -> links on first use
GoldAdvisor.SignalItems = {
  herbalism = {},  -- Midnight herb itemIDs (TBD)
  mining    = {},  -- Midnight ore itemIDs (TBD)
  -- etc.
}
```

---

### 3.4 Sessions.lua — Gold Tracking

Gold is tracked via the `PLAYER_MONEY` event, which fires whenever the player's currency changes.

```lua
-- Core event hook
frame:RegisterEvent("PLAYER_MONEY")

frame:SetScript("OnEvent", function(self, event)
  if event == "PLAYER_MONEY" and GoldAdvisor.activeSession then
    GoldAdvisor.activeSession.currentGold = GetMoney()
  end
end)

-- Session close calculates gold delta and GPH
function GoldAdvisor:EndSession(note)
  local s         = self.activeSession
  s.endTime       = time()
  s.endGold       = GetMoney()
  s.note          = note or ""

  local duration  = s.endTime - s.startTime  -- seconds
  local goldDelta = s.endGold - s.startGold  -- copper

  if duration > 0 then
    s.gph = math.floor((goldDelta / duration) * 3600)
  end

  s.id = s.startTime .. "-" .. UnitName("player") .. "-" .. GetRealmName()
  table.insert(GoldAdvisorDB.sessions, s)
  self:RebuildMethodStats()
  self.activeSession = nil
  GoldAdvisorCharDB.activeSession = nil
end
```

---

### 3.5 Recommender.lua — Scoring Logic

```lua
local MOOD_METHOD_MAP = {
  mindless  = { herbalism=1.0, mining=1.0, rare_farm=0.8, dungeon=0.6, ah_flip=0.2, crafting=0.3 },
  active    = { dungeon=1.0, rare_farm=1.0, herbalism=0.7, mining=0.7, ah_flip=0.5, crafting=0.5 },
  ah_craft  = { ah_flip=1.0, crafting=1.0, dungeon=0.4, herbalism=0.3, mining=0.3, rare_farm=0.3 },
  quick     = { ah_flip=1.0, rare_farm=0.8, herbalism=0.7, mining=0.7, crafting=0.6, dungeon=0.3 },
  long_haul = { dungeon=1.0, herbalism=1.0, mining=1.0, crafting=0.9, ah_flip=0.8, rare_farm=0.7 },
}

function GoldAdvisor:ScoreMethod(method, mood)
  local stats    = GoldAdvisorDB.methodStats[method]
  local baseGPH  = (stats and stats.avgGPH)
                   or GoldAdvisorDB.settings.communityGPHDefaults[method]
                   or 50000

  local marketMod  = self:GetAggregateMarketMod(method)  -- avg mod across signal items
  local recencyMod = self:GetRecencyMod(method)           -- 1.0–1.1 based on days since last run
  local moodMatch  = MOOD_METHOD_MAP[mood][method] or 0.5

  return baseGPH * marketMod * recencyMod * moodMatch
end

function GoldAdvisor:GetRecommendations(mood)
  local methods = { "herbalism", "mining", "dungeon", "rare_farm", "ah_flip", "crafting" }
  local scored  = {}

  for _, method in ipairs(methods) do
    table.insert(scored, {
      method = method,
      score  = self:ScoreMethod(method, mood),
      marketLabel = self:GetMarketLabel(method),
    })
  end

  table.sort(scored, function(a, b) return a.score > b.score end)
  return { scored[1], scored[2], scored[3] }  -- top 3
end
```

---

## 4. UI Design

### Main Window
- Draggable, resizable frame — positioned bottom-right by default
- **Tabs:** `Recommend` | `History` | `Settings`
- Persistent between sessions (position saved in `settings`)

### Recommend Tab Layout
```
┌────────────────────────────────────────────┐
│  GoldAdvisor           [_] [■] [×]         │
├────────────────────────────────────────────┤
│  Mood:  [Mindless] [Active] [AH] [Quick]  │
├────────────────────────────────────────────┤
│  📊 Market: Herbs 🔥 Hot  |  Ore ✅ Normal  │
├────────────────────────────────────────────┤
│  #1  Herbalism — Midnight Zone (TBD)        │
│      ~68k GPH  |  🔥 Hot Market            │
│      [▶ Start Session]                     │
│                                            │
│  #2  Mining — Midnight Zone (TBD)          │
│      ~54k GPH  |  ✅ Normal                │
│      [▶ Start Session]                     │
│                                            │
│  #3  Dungeon — Midnight Dungeon (TBD)      │
│      ~48k GPH  |  ✅ Normal                │
│      [▶ Start Session]                     │
└────────────────────────────────────────────┘
```

### Active Session HUD (small overlay)
```
┌─────────────────────────┐
│ 🟢 Herbalism — Midnight Zone   │
│ Gold: +4,230g           │
│ GPH:  ~67,800           │
│ Time: 00:03:44          │
│ [End Session]           │
└─────────────────────────┘
```

---

## 5. Development Phases

### Phase 1 — Foundation
- [ ] TOC file + Core.lua skeleton
- [ ] SavedVariables init + DB.lua CRUD
- [ ] Basic main window with tab scaffold
- [ ] Settings tab with toggles

### Phase 2 — Session Tracking
- [ ] Start/End Session flow
- [ ] `PLAYER_MONEY` event tracking + gold delta calc
- [ ] Session save to DB
- [ ] Active session HUD overlay
- [ ] History tab — session list view

### Phase 3 — Market Integration
- [ ] TSM API hook + price read
- [ ] Auctionator fallback
- [ ] Signal item registry (Config.lua)
- [ ] Market modifier calculation + label output
- [ ] Market strip in Recommend tab

### Phase 4 — Recommendation Engine
- [ ] Scoring algorithm (BaseGPH × marketMod × recencyMod × moodMod)
- [ ] Mood filter bar (interactive)
- [ ] Top-3 recommendation output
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

## 6. Key WoW API Reference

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
| Frame creation | `CreateFrame("Frame", name, parent, template)` |

---

## 7. Out of Scope (v1)

- Automatic route generation (GatherMate2 already does this)
- AH automation (TSM already does this)
- Cross-realm data (too complex, Blizzard API restrictions)
- Mobile / external dashboard (out of WoW addon scope)
- Multiplayer / guild gold tracking

These could be v2 additions after the core loop is solid.

---

## 8. Open Questions Before Build

1. **Auctionator API version** — confirm `Auctionator.API.v1.GetPriceHistoryByItemLink` is available in the current Midnight-era Auctionator release (may need to verify against source or addon author docs)
2. **Require TSM as a dependency, or make it fully optional?** — **Resolved:** Auctionator is the required baseline. TSM is optional/supplemental. The addon degrades gracefully without TSM (loses region avg comparison; everything else works).
3. **Signal item IDs** — research and populate Midnight herb/ore itemIDs once expansion launches; Config.lua is structured to make this a fast update
4. **Item loot logging depth** — log everything, or only items above a price threshold? (Performance consideration)
5. **Retail confirmed** — Classic/SoD explicitly out of scope for v1
