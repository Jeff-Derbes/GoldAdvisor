-- Core.lua
-- Addon entry point: event frame, ADDON_LOADED handler, dependency check,
-- PLAYER_MONEY hook, slash commands.

GoldAdvisor = GoldAdvisor or {}
local GA = GoldAdvisor

-- ── Event frame ───────────────────────────────────────────────────────────────

local frame = CreateFrame("Frame", "GoldAdvisorCoreFrame", UIParent)
GA._frame = frame

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_MONEY")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("CHAT_MSG_LOOT")

frame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName == "GoldAdvisor" then
            GA:OnAddonLoaded()
        end

    elseif event == "PLAYER_MONEY" then
        GA:OnPlayerMoney()

    elseif event == "PLAYER_ENTERING_WORLD" then
        GA:OnPlayerEnteringWorld()

    elseif event == "CHAT_MSG_LOOT" then
        local msg, senderName = ...
        GA:OnLootReceived(msg, senderName or "")
    end
end)

-- ── ADDON_LOADED ──────────────────────────────────────────────────────────────

function GA:OnAddonLoaded()
    GA:InitDB()
    GA:CheckDependencies()
    GA:BuildSessionPanel()   -- always-present HUD (hidden until session starts)
    GA:BuildDailyBriefing()  -- pre-build so it's ready on PLAYER_ENTERING_WORLD
    GA:RestoreActiveSession()

    print(GA.PREFIX .. "Loaded. Type |cffFFD100/ga|r to open.")
end

-- ── PLAYER_ENTERING_WORLD ─────────────────────────────────────────────────────

function GA:OnPlayerEnteringWorld()
    -- Record gold at login for session tracking baseline
    if GoldAdvisorCharDB then
        GoldAdvisorCharDB.lastLoginGold = GetMoney()
    end

    -- Delay briefing slightly so UI is settled after loading screen
    C_Timer.After(2, function() GA:ShowDailyBriefing() end)
end

-- ── Dependency detection ──────────────────────────────────────────────────────

function GA:CheckDependencies()
    GA.auctionatorAvailable = (Auctionator ~= nil and Auctionator.API ~= nil)
    GA.tsmAvailable         = (TSMAPI ~= nil)  -- correct global is TSMAPI, not TSM_API

    GA.hasAuctionator = GA.auctionatorAvailable and GA:GetSetting("auctionatorEnabled")
    GA.hasTSM         = GA.tsmAvailable and GA:GetSetting("tsmEnabled")

    if GA:GetSetting("auctionatorEnabled") and not GA.auctionatorAvailable then
        print(GA.PREFIX
            .. "|cffFF9900Auctionator not found.|r Market features disabled. "
            .. "Install and scan Auctionator for full functionality.")
    end
end

-- ── Slash commands ────────────────────────────────────────────────────────────

local function HandleSlash(msg)
    msg = strtrim(msg:lower())

    if msg == "" or msg == "open" then
        GA:ToggleMainFrame()

    elseif msg == "start" then
        -- Quick-start with defaults (mood from settings, no spot label)
        local mood   = GA:GetSetting("defaultMood") or "mindless"
        local method = GA:GetRecommendations(mood)[1]
        if method then
            GA:StartSession(method.method, "", mood)
        else
            print(GA.PREFIX .. "No recommendation available to start.")
        end

    elseif msg == "end" or msg == "stop" then
        GA:PromptEndSession()

    elseif msg == "status" then
        if GA.activeSession then
            local s = GA.activeSession
            print(GA.PREFIX .. "Active: "
                .. GA.MethodLabels[s.method]
                .. " | Gold: " .. GA:FormatCopper(GA:GetSessionGoldDelta())
                .. " | GPH: "  .. GA:FormatCopper(GA:GetSessionLiveGPH()))
        else
            print(GA.PREFIX .. "No active session.")
        end

    elseif msg == "help" then
        print(GA.PREFIX .. "Commands:")
        print("  /ga           — toggle main window")
        print("  /ga start     — start session with top recommendation")
        print("  /ga end       — end current session")
        print("  /ga status    — print current session stats")
        print("  /ga help      — show this help")

    else
        print(GA.PREFIX .. "Unknown command. Type /ga help for options.")
    end
end

SLASH_GOLDADVISOR1 = "/goldadvisor"
SLASH_GOLDADVISOR2 = "/ga"
SlashCmdList["GOLDADVISOR"] = HandleSlash
