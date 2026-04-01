-- UI/DailyBriefing.lua
-- Small login widget: top market opportunity, best method this week,
-- last session summary, and today's top recommendation.
-- Shown once per calendar day when enabled in settings.

local GA = GoldAdvisor

-- ── Data helpers ──────────────────────────────────────────────────────────────

local function GetLastSession()
    local sessions = GoldAdvisorDB.sessions
    return sessions[#sessions]
end

local function GetBestMethodThisWeek()
    local cutoff = time() - (7 * 86400)
    local totals = {}

    for _, s in ipairs(GoldAdvisorDB.sessions) do
        if s.startTime >= cutoff and s.endTime and s.endGold then
            local m = s.method
            totals[m] = totals[m] or { gold = 0, secs = 0 }
            totals[m].gold = totals[m].gold + (s.endGold - s.startGold)
            totals[m].secs = totals[m].secs + (s.endTime - s.startTime)
        end
    end

    local best = { method = nil, gph = 0 }
    for method, t in pairs(totals) do
        if t.secs > 0 then
            local gph = math.floor((t.gold / t.secs) * 3600)
            if gph > best.gph then
                best.gph    = gph
                best.method = method
            end
        end
    end
    return best
end

local function TodayKey()
    return date("%Y%m%d")
end

-- ── Build ─────────────────────────────────────────────────────────────────────

function GA:BuildDailyBriefing()
    if GA.DailyBriefing then return end

    local f = CreateFrame("Frame", "GoldAdvisorDailyBriefing", UIParent, "BackdropTemplate")
    f:SetSize(310, 168)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetPoint("TOP", UIParent, "TOP", 0, -80)
    f:SetFrameStrata("DIALOG")
    GA:SetFrameBackdrop(f, 0.05, 0.04, 0.01, 0.96)

    -- ── Title bar ─────────────────────────────────────────────────────────────
    local titleBar = f:CreateTexture(nil, "BACKGROUND")
    titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    titleBar:SetHeight(22)
    titleBar:SetColorTexture(0.12, 0.09, 0.02, 0.98)

    local titleLabel = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    titleLabel:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -5)
    titleLabel:SetText("|cffFFD100GoldAdvisor|r — Daily Briefing")

    -- ── Content lines ─────────────────────────────────────────────────────────
    local function MakeLine(yOffset, iconText)
        local icon = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        icon:SetPoint("TOPLEFT", f, "TOPLEFT", 8, yOffset)
        icon:SetText(iconText)
        icon:SetTextColor(0.8, 0.7, 0.3, 1)

        local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("TOPLEFT", f, "TOPLEFT", 28, yOffset)
        text:SetPoint("RIGHT", f, "RIGHT", -8, 0)
        text:SetJustifyH("LEFT")
        return text
    end

    local lineTopMarket  = MakeLine(-30, "📊")
    local lineBestWeek   = MakeLine(-52, "🏆")
    local lineLastSess   = MakeLine(-74, "🕐")
    local lineTodayRec   = MakeLine(-96, "⭐")

    f.lineTopMarket = lineTopMarket
    f.lineBestWeek  = lineBestWeek
    f.lineLastSess  = lineLastSess
    f.lineTodayRec  = lineTodayRec

    -- ── Separator ─────────────────────────────────────────────────────────────
    local sep = GA:CreateSeparator(f, 294)
    sep:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -118)

    -- ── Buttons ───────────────────────────────────────────────────────────────
    local openBtn = GA:CreateButton(f, "Open GoldAdvisor", 130, 22, function()
        f:Hide()
        GA:ToggleMainFrame()
    end)
    openBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 8, 8)

    local dismissBtn = GA:CreateButton(f, "Dismiss", 80, 22, function()
        f:Hide()
    end)
    dismissBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8)

    f:Hide()
    GA.DailyBriefing = f
end

-- ── Show ──────────────────────────────────────────────────────────────────────

function GA:ShowDailyBriefing()
    if not GA:GetSetting("showDailyBriefing") then return end

    -- Only once per calendar day per character
    local today = TodayKey()
    if GoldAdvisorCharDB.lastBriefingDate == today then return end

    GA:BuildDailyBriefing()
    GA:RefreshDailyBriefing()
    GA.DailyBriefing:Show()

    GoldAdvisorCharDB.lastBriefingDate = today
end

-- ── Refresh content ───────────────────────────────────────────────────────────

function GA:RefreshDailyBriefing()
    local f = GA.DailyBriefing
    if not f then return end

    local mood = GA:GetSetting("defaultMood") or "mindless"
    local recs = GA:GetRecommendations(mood)

    -- Top market opportunity
    if recs[1] then
        local badge = GA:GetMarketBadge(recs[1].method)
        f.lineTopMarket:SetText(
            string.format("Top market: %s (%s)", GA.MethodLabels[recs[1].method], badge)
        )
    else
        f.lineTopMarket:SetText("Top market: no data")
    end

    -- Best method this week
    local best = GetBestMethodThisWeek()
    if best.method then
        f.lineBestWeek:SetText(
            string.format("Best this week: %s (~%s/hr)",
                GA.MethodLabels[best.method], GA:FormatCopper(best.gph))
        )
    else
        f.lineBestWeek:SetText("Best this week: no sessions recorded yet")
    end

    -- Last session
    local last = GetLastSession()
    if last then
        local delta = (last.endGold or 0) - (last.startGold or 0)
        f.lineLastSess:SetText(
            string.format("Last session: %s — %s (GPH: %s)",
                GA.MethodLabels[last.method] or last.method,
                GA:FormatCopper(delta),
                last.gph and GA:FormatCopper(last.gph) or "—")
        )
    else
        f.lineLastSess:SetText("Last session: none yet")
    end

    -- Today's recommendation
    if recs[1] then
        f.lineTodayRec:SetText(
            string.format("Today's pick: %s — ~%s/hr",
                GA.MethodLabels[recs[1].method],
                GA:FormatCopper(math.floor(recs[1].estimatedGPH)))
        )
    else
        f.lineTodayRec:SetText("Today's pick: —")
    end
end
