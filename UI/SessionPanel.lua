-- UI/SessionPanel.lua
-- Active session HUD: small floating overlay shown while a session is running.

local GA = GoldAdvisor

local PANEL_WIDTH  = 200
local PANEL_HEIGHT = 110

function GA:BuildSessionPanel()
    if GA.SessionPanel then return end

    local f = CreateFrame("Frame", "GoldAdvisorSessionHUD", UIParent, "BackdropTemplate")
    f:SetSize(PANEL_WIDTH, PANEL_HEIGHT)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetPoint("CENTER", UIParent, "CENTER", 300, -200)
    f:SetFrameStrata("HIGH")
    GA:SetFrameBackdrop(f, 0.0, 0.08, 0.0, 0.92)

    -- Status dot + method name
    local methodLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    methodLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -8)
    methodLabel:SetText("|cff00FF00●|r Session")
    f.methodLabel = methodLabel

    -- Gold delta
    local goldLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    goldLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -28)
    goldLabel:SetText("Gold: +0g")
    f.goldLabel = goldLabel

    -- GPH
    local gphLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gphLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -44)
    gphLabel:SetText("GPH:  0")
    f.gphLabel = gphLabel

    -- Elapsed time
    local timeLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    timeLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -60)
    timeLabel:SetText("Time: 00:00:00")
    f.timeLabel = timeLabel

    -- End session button
    local endBtn = GA:CreateButton(f, "End Session", 100, 20, function()
        GA:PromptEndSession()
    end)
    endBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 6)
    f.endBtn = endBtn

    -- Ticker: refreshes every second while visible
    local ticker = nil
    f:SetScript("OnShow", function()
        GA:RefreshSessionHUD()
        if not ticker then
            ticker = C_Timer.NewTicker(1, function()
                if f:IsShown() then
                    GA:RefreshSessionHUD()
                end
            end)
        end
    end)
    f:SetScript("OnHide", function()
        if ticker then
            ticker:Cancel()
            ticker = nil
        end
    end)

    f:Hide()
    GA.SessionPanel = f
end

-- ── Refresh HUD labels ────────────────────────────────────────────────────────

function GA:RefreshSessionHUD()
    local f = GA.SessionPanel
    if not f or not GA.activeSession then return end

    local s = GA.activeSession

    -- Method label
    local methodName = GA.MethodLabels[s.method] or s.method
    local spot = s.spot ~= "" and (" — " .. s.spot) or ""
    f.methodLabel:SetText("|cff00FF00●|r " .. methodName .. spot)

    -- Gold delta (green positive, red negative)
    local delta = GA:GetSessionGoldDelta()
    local sign  = delta >= 0 and "+" or ""
    f.goldLabel:SetText("Gold: " .. sign .. GA:FormatCopper(delta))
    if delta >= 0 then
        f.goldLabel:SetTextColor(0.2, 1.0, 0.2, 1)
    else
        f.goldLabel:SetTextColor(1.0, 0.3, 0.3, 1)
    end

    -- Live GPH
    local liveGPH = GA:GetSessionLiveGPH()
    f.gphLabel:SetText("GPH:  " .. GA:FormatCopper(liveGPH))

    -- Elapsed time (HH:MM:SS)
    local elapsed = GA:GetSessionElapsed()
    local h = math.floor(elapsed / 3600)
    local m = math.floor((elapsed % 3600) / 60)
    local sc = elapsed % 60
    f.timeLabel:SetText(string.format("Time: %02d:%02d:%02d", h, m, sc))
end

