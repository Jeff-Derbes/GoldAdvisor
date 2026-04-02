# GoldAdvisor

> A contextual gold-making recommendation engine for World of Warcraft: Midnight (Retail).

GoldAdvisor tells you what to farm **right now** — based on current market conditions, your personal session history, and how you want to play. Instead of staring at the AH wondering what to do, open GoldAdvisor and get a ranked list of the top 3 opportunities waiting for you.

---

## Features

- **Mood filter** — Pick how you want to play (Mindless, Active, AH/Craft, Quick, Long Haul) and recommendations adapt instantly
- **Recommendation engine** — Scores every method using your personal avg GPH × market conditions × recency × mood fit
- **Session tracker** — Start/end sessions, track gold earned and GPH live, log a note when you're done
- **Market awareness** — Reads price data from Auctionator (required) and TSM (optional); no external API calls
- **Session history** — Timeline and by-method stats views showing all your past sessions
- **Daily briefing** — On login, shows your top opportunity, best method this week, last session, and today's pick
- **Loot logging** — Automatically records items looted during sessions with price snapshots

---

## Dependencies

| Addon | Required? | Purpose |
|---|---|---|
| [Auctionator](https://www.curseforge.com/wow/addons/auctionator) | **Required** | Current prices and local rolling price snapshots |
| [TradeSkillMaster](https://www.curseforge.com/wow/addons/tradeskillmaster) | Optional | Region average prices as fallback data |

GoldAdvisor is fully functional with Auctionator alone. Run an AH scan in Auctionator before opening GoldAdvisor for the most accurate market data.

---

## Installation

1. Download the latest release from CurseForge (or install via CurseForge App / Wago App)
2. Extract to `World of Warcraft/_retail_/Interface/AddOns/GoldAdvisor/`
3. Install and scan **Auctionator** if you haven't already
4. Log in and type `/ga` to open

---

## Usage

### Slash Commands

| Command | Action |
|---|---|
| `/ga` | Toggle the main window |
| `/ga start` | Start a session with the top recommendation |
| `/ga end` | End the current session (prompts for note) |
| `/ga status` | Print live session stats to chat |
| `/ga help` | Show all commands |

### Session Flow

1. Open GoldAdvisor (`/ga`) → pick a mood → choose a recommendation
2. Click **▶ Start** → enter an optional spot name → session begins
3. Farm — the HUD overlay tracks your gold and live GPH
4. Click **End Session** → add an optional note → session is saved

Hover any recommendation row for a **"Why this?"** tooltip explaining exactly which factors drove the score.

---

## How Scoring Works

```
Score = BaseGPH × MarketMod × RecencyMod × MoodMatch
```

| Factor | Values |
|---|---|
| **BaseGPH** | Your personal avg GPH for the method (falls back to community estimate if no data) |
| **MarketMod** | 1.25 if market is Hot (>20% above 14d avg) · 1.0 Normal · 0.80 if Slow |
| **RecencyMod** | 1.10 boost if you haven't run this method in 3+ days |
| **MoodMatch** | 1.0 if method fits your mood · 0.5 if off-mood |

---

## Notes for Midnight Launch

Signal item IDs (Midnight herbs, ores, dungeon drops) are left empty in `Config.lua` pending datamining at expansion launch. Once itemIDs are known, add them to `GoldAdvisor.SignalItems` and GoldAdvisor will start building its own rolling local price history from scanned prices on future use.

---

## Out of Scope (v1)

- Route generation (use GatherMate2)
- AH automation (use TSM)
- Cross-realm data
- Classic / Season of Discovery

---

## License

MIT
