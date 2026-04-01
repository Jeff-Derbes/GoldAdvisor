-- Config.lua
-- Static configuration: methods, moods, scoring maps, defaults, signal item stubs.

GoldAdvisor = GoldAdvisor or {}

-- ── Methods ──────────────────────────────────────────────────────────────────
GoldAdvisor.Methods = {
    "herbalism",
    "mining",
    "dungeon",
    "rare_farm",
    "ah_flip",
    "crafting",
}

GoldAdvisor.MethodLabels = {
    herbalism = "Herbalism",
    mining    = "Mining",
    dungeon   = "Dungeon Farming",
    rare_farm = "Rare Farming",
    ah_flip   = "AH Flipping",
    crafting  = "Crafting",
}

-- ── Moods ─────────────────────────────────────────────────────────────────────
GoldAdvisor.Moods = {
    { key = "mindless",  label = "Mindless"    },
    { key = "active",    label = "Active"       },
    { key = "ah_craft",  label = "AH / Craft"  },
    { key = "quick",     label = "Quick"        },
    { key = "long_haul", label = "Long Haul"   },
}

-- ── Mood → Method affinity map ───────────────────────────────────────────────
-- 1.0 = perfect match, 0.5 = off-mood (deprioritized but not hidden)
GoldAdvisor.MOOD_METHOD_MAP = {
    mindless  = { herbalism=1.0, mining=1.0, rare_farm=0.8, dungeon=0.6, ah_flip=0.2, crafting=0.3 },
    active    = { dungeon=1.0, rare_farm=1.0, herbalism=0.7, mining=0.7, ah_flip=0.5, crafting=0.5 },
    ah_craft  = { ah_flip=1.0, crafting=1.0, dungeon=0.4, herbalism=0.3, mining=0.3, rare_farm=0.3 },
    quick     = { ah_flip=1.0, rare_farm=0.8, herbalism=0.7, mining=0.7, crafting=0.6, dungeon=0.3 },
    long_haul = { dungeon=1.0, herbalism=1.0, mining=1.0, crafting=0.9, ah_flip=0.8, rare_farm=0.7 },
}

-- ── Market thresholds ────────────────────────────────────────────────────────
GoldAdvisor.MARKET_HOT_THRESHOLD  =  0.20   -- >20% above 14d avg → Hot
GoldAdvisor.MARKET_SLOW_THRESHOLD = -0.15   -- >15% below 14d avg → Slow
GoldAdvisor.MARKET_HISTORY_DAYS   = 14

-- ── Market modifier values ───────────────────────────────────────────────────
GoldAdvisor.MarketMods = {
    hot    = 1.25,
    normal = 1.0,
    slow   = 0.80,
}

-- ── Recency modifier ─────────────────────────────────────────────────────────
GoldAdvisor.RECENCY_DAYS_THRESHOLD = 3   -- days since last run to apply boost
GoldAdvisor.RECENCY_MOD_BOOST      = 1.1 -- multiplier when threshold exceeded

-- ── Community GPH defaults (copper/hr) ──────────────────────────────────────
-- Used when no personal session data exists for a method.
GoldAdvisor.CommunityGPHDefaults = {
    herbalism = 60000,
    mining    = 55000,
    dungeon   = 45000,
    rare_farm = 35000,
    ah_flip   = 80000,
    crafting  = 70000,
}

-- ── Signal items ─────────────────────────────────────────────────────────────
-- Item IDs populated post-Midnight launch from datamining.
-- Add itemIDs here — Market.lua resolves them to item links on first use.
GoldAdvisor.SignalItems = {
    herbalism = {},  -- TODO: Midnight herb itemIDs (TBD at launch)
    mining    = {},  -- TODO: Midnight ore itemIDs (TBD at launch)
    dungeon   = {},  -- TODO: Method-specific drops (configurable per season)
    rare_farm = {},
    ah_flip   = {},
    crafting  = {},
}

-- ── Default settings ─────────────────────────────────────────────────────────
GoldAdvisor.DefaultSettings = {
    defaultMood          = "mindless",
    tsmEnabled           = true,
    auctionatorEnabled   = true,
    showDailyBriefing    = true,
    marketHotThreshold   = GoldAdvisor.MARKET_HOT_THRESHOLD,
    marketSlowThreshold  = GoldAdvisor.MARKET_SLOW_THRESHOLD,
    communityGPHDefaults = GoldAdvisor.CommunityGPHDefaults,
    windowX              = nil,  -- saved position; nil = use default anchor
    windowY              = nil,
}

-- ── Print prefix ─────────────────────────────────────────────────────────────
GoldAdvisor.PREFIX = "|cffFFD100GoldAdvisor:|r "
