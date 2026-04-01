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

-- ── Static popup dialogs ──────────────────────────────────────────────────────

-- Defined at file scope so they're registered on load.
StaticPopupDialogs["GOLDADVISOR_START_SESSION"] = {
    text          = "Starting %s\nEnter a spot name (optional):",
    button1       = "Start",
    button2       = "Cancel",
    hasEditBox    = true,
    maxLetters    = 60,
    OnAccept      = function(self)
        local spot = strtrim(self.editBox:GetText())
        GA:StartSession(self.data.method, spot, self.data.mood)
    end,
    timeout       = 0,
    whileDead     = true,
    hideOnEscape  = true,
    preferredIndex = 3,
}

StaticPopupDialogs["GOLDADVISOR_END_SESSION"] = {
    text          = "End session? Add a note (optional):",
    button1       = "Save",
    button2       = "Discard",
    hasEditBox    = true,
    maxLetters    = 100,
    OnAccept      = function(self)
        local note = strtrim(self.editBox:GetText())
        GA:EndSession(note)
    end,
    OnCancel      = function()
        GA:EndSession("")
    end,
    timeout       = 0,
    whileDead     = true,
    hideOnEscape  = false,   -- require explicit choice
    preferredIndex = 3,
}

-- ── Prompt wrappers ───────────────────────────────────────────────────────────

function GA:PromptStartSession(method, mood)
    if GA.activeSession then
        print(GA.PREFIX .. "A session is already active. End it before starting a new one.")
        return
    end
    local dialog = StaticPopup_Show("GOLDADVISOR_START_SESSION", GA.MethodLabels[method])
    if dialog then
        dialog.data = { method = method, mood = mood }
    end
end

function GA:PromptEndSession()
    if not GA.activeSession then
        print(GA.PREFIX .. "No active session to end.")
        return
    end
    StaticPopup_Show("GOLDADVISOR_END_SESSION")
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

    -- Refresh panels that depend on session data
    GA:RefreshRecommendations()
    GA:RefreshHistoryPanel()
end

-- ── Gold tracking (PLAYER_MONEY) ──────────────────────────────────────────────
-- Registered in Core.lua. Called whenever player gold changes.

function GA:OnPlayerMoney()
    if GA.activeSession then
        GA.activeSession.currentGold = GetMoney()
        GA:RefreshSessionHUD()
    end
end

-- ── Loot logging (CHAT_MSG_LOOT) ─────────────────────────────────────────────
-- Registered in Core.lua. Fires for all nearby loot messages; we filter to self.

function GA:OnLootReceived(msg, senderName)
    if not GA.activeSession then return end

    -- Only log the player's own loot (senderName is empty for self in some builds)
    local playerName = UnitName("player")
    if senderName ~= "" and senderName ~= playerName then return end

    -- Extract item link: |cXXXXXX|Hitem:...|h[Name]|h|r
    local itemLink = string.match(msg, "|c%x+|Hitem:[^|]+|h%[.-%]|h|r")
    if not itemLink then return end

    -- Extract itemID from the link
    local itemID = tonumber(string.match(itemLink, "|Hitem:(%d+)"))
    if not itemID then return end

    -- Extract stack count: "x3." at end of message, else 1
    local count = tonumber(string.match(msg, "x(%d+)%.?$")) or 1

    GA:LogLootItem(itemID, count, itemLink)
end

function GA:LogLootItem(itemID, count, itemLink)
    local s = GA.activeSession
    if not s then return end

    -- Snapshot price at time of loot
    local price = 0
    if GA.hasAuctionator and itemLink then
        price = Auctionator.API.v1.GetAuctionPriceByItemLink("GoldAdvisor", itemLink) or 0
    elseif GA.hasTSM then
        price = TSM_API.GetCustomPriceValue("dbmarket", "i:" .. itemID) or 0
    end

    if not s.items[itemID] then
        s.items[itemID] = { count = 0, price = price }
    end
    s.items[itemID].count = s.items[itemID].count + count
    -- Keep the most recent non-zero price
    if price > 0 then
        s.items[itemID].price = price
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
