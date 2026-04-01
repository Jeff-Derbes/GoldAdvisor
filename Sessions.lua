-- Sessions.lua
-- Session start/stop/gold-tracking logic.

local GA = GoldAdvisor

-- ── Helpers ───────────────────────────────────────────────────────────────────

local function MakeSessionID(startTime)
    return startTime .. "-" .. UnitName("player") .. "-" .. GetRealmName()
end

local function CharKey()
    return UnitName("player") .. "-" .. GetRealmName()
end

-- ── Start session ─────────────────────────────────────────────────────────────

function GA:StartSession(method, spot, mood)
    if GA.activeSession then
        print(GA.PREFIX .. "A session is already active. End it before starting a new one.")
        return
    end

    local session = {
        id        = nil,             -- set on close
        character = CharKey(),
        method    = method,
        spot      = spot or "",
        mood      = mood or GA:GetSetting("defaultMood"),
        startTime = time(),
        endTime   = nil,
        startGold = GetMoney(),
        endGold   = nil,
        gph       = nil,
        items     = {},
        note      = "",
    }

    GA.activeSession = session
    GoldAdvisorCharDB.activeSession = session  -- persists across /reload

    print(GA.PREFIX .. "Session started: " .. GA.MethodLabels[method] .. " — " .. (spot ~= "" and spot or "unlabeled"))

    -- Notify the HUD to show
    if GA.SessionPanel then
        GA.SessionPanel:Show()
    end
end

-- ── End session ───────────────────────────────────────────────────────────────

function GA:EndSession(note)
    local s = GA.activeSession
    if not s then
        print(GA.PREFIX .. "No active session to end.")
        return
    end

    s.endTime = time()
    s.endGold = GetMoney()
    s.note    = note or ""
    s.id      = MakeSessionID(s.startTime)

    local duration  = s.endTime - s.startTime
    local goldDelta = s.endGold - s.startGold

    if duration > 0 then
        s.gph = math.floor((goldDelta / duration) * 3600)
    else
        s.gph = 0
    end

    GA:SaveSession(s)

    local goldStr = GA:FormatCopper(goldDelta)
    local gphStr  = GA:FormatCopper(s.gph)
    print(GA.PREFIX .. "Session ended. Earned: " .. goldStr .. "  GPH: " .. gphStr)

    GA.activeSession = nil
    GoldAdvisorCharDB.activeSession = nil

    if GA.SessionPanel then
        GA.SessionPanel:Hide()
    end
end

-- ── Gold tracking (PLAYER_MONEY) ──────────────────────────────────────────────
-- Registered in Core.lua. Called whenever player gold changes.

function GA:OnPlayerMoney()
    if GA.activeSession then
        GA.activeSession.currentGold = GetMoney()
        if GA.SessionPanel then
            GA.SessionPanel:Refresh()
        end
    end
end

-- ── Restore active session after /reload ─────────────────────────────────────
-- Called from Core.lua after DB init.

function GA:RestoreActiveSession()
    if GoldAdvisorCharDB.activeSession then
        GA.activeSession = GoldAdvisorCharDB.activeSession
        print(GA.PREFIX .. "Restored active session: " .. GA.MethodLabels[GA.activeSession.method])
        if GA.SessionPanel then
            GA.SessionPanel:Show()
        end
    end
end

-- ── Utility: format copper to gold string ────────────────────────────────────

function GA:FormatCopper(copper)
    local negative = copper < 0
    copper = math.abs(copper)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    local str = string.format("%dg %ds %dc", g, s, c)
    return negative and ("-" .. str) or str
end

-- ── Current session elapsed time (seconds) ───────────────────────────────────

function GA:GetSessionElapsed()
    if not GA.activeSession then return 0 end
    return time() - GA.activeSession.startTime
end

-- ── Current session gold delta ────────────────────────────────────────────────

function GA:GetSessionGoldDelta()
    if not GA.activeSession then return 0 end
    local current = GA.activeSession.currentGold or GA.activeSession.startGold
    return current - GA.activeSession.startGold
end

-- ── Current session live GPH ──────────────────────────────────────────────────

function GA:GetSessionLiveGPH()
    local elapsed = GA:GetSessionElapsed()
    if elapsed < 10 then return 0 end  -- avoid wild numbers at session start
    return math.floor((GA:GetSessionGoldDelta() / elapsed) * 3600)
end
