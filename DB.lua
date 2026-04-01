-- DB.lua
-- SavedVariables initialization, CRUD helpers, and methodStats cache rebuild.

local GA = GoldAdvisor

-- ── Schema version ────────────────────────────────────────────────────────────
local SCHEMA_VERSION = 3

-- ── Init ──────────────────────────────────────────────────────────────────────
-- Called after ADDON_LOADED once SavedVariables are available.
function GA:InitDB()
    -- Account-wide DB
    if not GoldAdvisorDB or type(GoldAdvisorDB) ~= "table" then
        GoldAdvisorDB = {}
    end
    local db = GoldAdvisorDB

    if not db.version then db.version = SCHEMA_VERSION end
    if not db.sessions then db.sessions = {} end
    if not db.methodStats then db.methodStats = {} end
    if not db.priceHistory then db.priceHistory = {} end  -- rolling price snapshots per itemID

    -- Merge settings: keep any existing user values, fill missing keys from defaults
    if not db.settings then
        db.settings = {}
    end
    for k, v in pairs(GA.DefaultSettings) do
        if db.settings[k] == nil then
            db.settings[k] = v
        end
    end

    -- Per-character DB
    if not GoldAdvisorCharDB or type(GoldAdvisorCharDB) ~= "table" then
        GoldAdvisorCharDB = {}
    end
    if GoldAdvisorCharDB.activeSession == nil then
        GoldAdvisorCharDB.activeSession = nil
    end
    if not GoldAdvisorCharDB.lastLoginGold then
        GoldAdvisorCharDB.lastLoginGold = 0
    end
    if GoldAdvisorCharDB.lastBriefingDate == nil then
        GoldAdvisorCharDB.lastBriefingDate = ""
    end

    -- Schema migration hook (future-proof)
    GA:MigrateDB(db)
end

-- ── Schema migration ──────────────────────────────────────────────────────────
function GA:MigrateDB(db)
    -- v1 → v2
    -- Backfill missing items table on existing sessions.
    -- Strip currentGold (runtime field that should never have been persisted).
    if db.version < 2 then
        for _, s in ipairs(db.sessions) do
            if not s.items then
                s.items = {}
            end
            s.currentGold = nil  -- runtime only; remove if accidentally saved
        end
        db.version = 2
    end

    -- v2 → v3: add priceHistory table for rolling Auctionator price snapshots.
    if db.version < 3 then
        if not db.priceHistory then
            db.priceHistory = {}
        end
        db.version = 3
    end

    -- v3 → v4 and beyond: add blocks here as needed.
end

-- ── Session CRUD ──────────────────────────────────────────────────────────────
function GA:SaveSession(session)
    table.insert(GoldAdvisorDB.sessions, session)
    GA:RebuildMethodStats()
end

function GA:GetSessions()
    return GoldAdvisorDB.sessions
end

function GA:GetSessionsByMethod(method)
    local result = {}
    for _, s in ipairs(GoldAdvisorDB.sessions) do
        if s.method == method then
            table.insert(result, s)
        end
    end
    return result
end

-- ── methodStats cache ─────────────────────────────────────────────────────────
-- Rebuilt from raw sessions whenever a session is saved.
-- Reading from cache avoids iterating all sessions on every score calculation.
function GA:RebuildMethodStats()
    local stats = {}

    for _, s in ipairs(GoldAdvisorDB.sessions) do
        local m = s.method
        if not stats[m] then
            stats[m] = {
                sessions  = 0,
                totalGold = 0,   -- copper
                totalTime = 0,   -- seconds
                avgGPH    = 0,
                bestGPH   = 0,
                lastRun   = 0,
            }
        end

        local entry = stats[m]
        entry.sessions  = entry.sessions + 1
        entry.totalGold = entry.totalGold + (s.endGold - s.startGold)
        entry.totalTime = entry.totalTime + (s.endTime - s.startTime)

        if s.gph and s.gph > entry.bestGPH then
            entry.bestGPH = s.gph
        end
        if s.startTime > entry.lastRun then
            entry.lastRun = s.startTime
        end
    end

    -- Calculate avgGPH from totals (more accurate than averaging per-session GPH)
    for _, entry in pairs(stats) do
        if entry.totalTime > 0 then
            entry.avgGPH = math.floor((entry.totalGold / entry.totalTime) * 3600)
        end
    end

    GoldAdvisorDB.methodStats = stats
end

-- ── Price history helpers ─────────────────────────────────────────────────────
-- Auctionator exposes no history API; we build our own rolling record.
-- Each call to RecordItemPrice stores one {price, time} entry and prunes old ones.

local PRICE_HISTORY_DAYS = 14
local PRICE_HISTORY_MAX_ENTRIES = 200  -- safety cap per item

function GA:RecordItemPrice(itemID, price)
    if not price or price <= 0 then return end

    local history = GoldAdvisorDB.priceHistory
    if not history[itemID] then
        history[itemID] = {}
    end

    table.insert(history[itemID], { price = price, time = time() })

    -- Prune entries older than PRICE_HISTORY_DAYS
    local cutoff = time() - (PRICE_HISTORY_DAYS * 86400)
    local pruned = {}
    for _, entry in ipairs(history[itemID]) do
        if entry.time >= cutoff then
            table.insert(pruned, entry)
        end
    end

    -- Also enforce the max-entries cap (keep most recent)
    if #pruned > PRICE_HISTORY_MAX_ENTRIES then
        local start = #pruned - PRICE_HISTORY_MAX_ENTRIES + 1
        local capped = {}
        for i = start, #pruned do
            table.insert(capped, pruned[i])
        end
        pruned = capped
    end

    history[itemID] = pruned
end

-- Returns the average price over the last `days` days for itemID, or nil if no data.
function GA:GetStoredPriceAvg(itemID, days)
    local history = GoldAdvisorDB.priceHistory[itemID]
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

-- ── Settings helpers ──────────────────────────────────────────────────────────
function GA:GetSetting(key)
    return GoldAdvisorDB.settings[key]
end

function GA:SetSetting(key, value)
    GoldAdvisorDB.settings[key] = value
end
