-- DB.lua
-- SavedVariables initialization, CRUD helpers, and methodStats cache rebuild.

local GA = GoldAdvisor

-- ── Schema version ────────────────────────────────────────────────────────────
local SCHEMA_VERSION = 1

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

    -- Schema migration hook (future-proof)
    GA:MigrateDB(db)
end

-- ── Schema migration ──────────────────────────────────────────────────────────
function GA:MigrateDB(db)
    -- v1 → v2, v2 → v3, etc. added here as needed.
    -- db.version is updated at the end of each migration block.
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

-- ── Settings helpers ──────────────────────────────────────────────────────────
function GA:GetSetting(key)
    return GoldAdvisorDB.settings[key]
end

function GA:SetSetting(key, value)
    GoldAdvisorDB.settings[key] = value
end
