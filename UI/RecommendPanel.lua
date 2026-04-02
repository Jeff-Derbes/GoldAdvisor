-- UI/RecommendPanel.lua
-- Recommendation tab: mood filter bar, market strip, top-3 ranked methods.

local GA = GoldAdvisor

local activeMood = nil   -- set on first build from settings

-- Returns the spot name from the most recent session for a given method, or nil.
local function GetLastSpot(method)
    local sessions = GoldAdvisorDB.sessions
    for i = #sessions, 1, -1 do
        local s = sessions[i]
        if s.method == method and s.spot and s.spot ~= "" then
            return s.spot
        end
    end
    return nil
end

function GA:BuildRecommendPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints(parent)
    panel:Hide()
    GA.RecommendPanel = panel

    activeMood = GA:GetSetting("defaultMood") or "mindless"

    -- ── Mood filter bar ───────────────────────────────────────────────────────
    local moodBar = CreateFrame("Frame", nil, panel)
    moodBar:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -6)
    moodBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -6)
    moodBar:SetHeight(24)

    local moodButtons = {}
    local btnX = 0
    for _, mood in ipairs(GA.Moods) do
        local btn = GA:CreateMoodButton(moodBar, mood.key, mood.label, function(key)
            activeMood = key
            GA:SetSetting("defaultMood", key)
            for _, b in pairs(moodButtons) do
                b:SetActive(b.moodKey == key)
            end
            GA:RefreshRecommendations()
        end)
        btn:SetPoint("LEFT", moodBar, "LEFT", btnX, 0)
        btn:SetActive(mood.key == activeMood)
        moodButtons[mood.key] = btn
        btnX = btnX + 72
    end

    -- ── Market strip ──────────────────────────────────────────────────────────
    local marketStrip = CreateFrame("Frame", nil, panel)
    marketStrip:SetPoint("TOPLEFT", moodBar, "BOTTOMLEFT", 0, -4)
    marketStrip:SetPoint("TOPRIGHT", moodBar, "BOTTOMRIGHT", 0, -4)
    marketStrip:SetHeight(18)

    local marketLabel = marketStrip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    marketLabel:SetPoint("LEFT", marketStrip, "LEFT", 4, 0)
    marketLabel:SetText("Market: loading...")
    panel.marketLabel = marketLabel

    -- ── Recommendation rows ───────────────────────────────────────────────────
    local rows = {}
    local rowY = -54  -- offset from top of panel

    for i = 1, 3 do
        local row = GA:BuildRecommendRow(panel, i)
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, rowY)
        row:SetPoint("RIGHT", panel, "RIGHT", -6, 0)
        row:SetHeight(72)
        rowY = rowY - 78
        rows[i] = row
    end

    panel.rows = rows

    -- Refresh button
    local refreshBtn = GA:CreateButton(panel, "Refresh", 80, 20, function()
        GA:RefreshRecommendations()
    end)
    refreshBtn:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -6, 6)

    -- Refresh whenever this tab is shown
    panel:SetScript("OnShow", function() GA:RefreshRecommendations() end)

    GA:RefreshRecommendations()
end

-- ── Build a single recommendation row ────────────────────────────────────────

function GA:BuildRecommendRow(parent, rank)
    local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    GA:SetFrameBackdrop(row, 0.08, 0.07, 0.04, 0.85)

    -- Rank badge
    local rankLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    rankLabel:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -6)
    rankLabel:SetText("#" .. rank)
    rankLabel:SetTextColor(1, 0.82, 0, 1)
    row.rankLabel = rankLabel

    -- Method name
    local methodLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    methodLabel:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -6)
    methodLabel:SetText("—")
    row.methodLabel = methodLabel

    -- Spot (sub-label)
    local spotLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    spotLabel:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -22)
    spotLabel:SetTextColor(0.7, 0.7, 0.7, 1)
    spotLabel:SetText("")
    row.spotLabel = spotLabel

    -- GPH estimate
    local gphLabel = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gphLabel:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -38)
    gphLabel:SetText("~— GPH")
    row.gphLabel = gphLabel

    -- Market badge
    local mktBadge = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mktBadge:SetPoint("TOPRIGHT", row, "TOPRIGHT", -90, -6)
    mktBadge:SetJustifyH("RIGHT")
    mktBadge:SetText("")
    row.mktBadge = mktBadge

    -- Start session button
    local startBtn = GA:CreateButton(row, "▶ Start", 80, 20, function()
        if row.method then
            GA:PromptStartSession(row.method, activeMood)
        end
    end)
    startBtn:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -4, 4)
    row.startBtn = startBtn

    -- "Why this?" tooltip on the row
    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        if self.method then
            local why = GA:GetWhyText(self.method, activeMood)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(GA.MethodLabels[self.method] or self.method, 1, 0.82, 0, true)
            GameTooltip:AddLine(why, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)

    return row
end

-- ── Refresh recommendations ───────────────────────────────────────────────────

function GA:RefreshRecommendations()
    local panel = GA.RecommendPanel
    if not panel or not panel:IsShown() then return end

    local recs = GA:GetRecommendations(activeMood)

    -- Update market strip
    if not GA.hasAuctionator then
        if GA:GetSetting("auctionatorEnabled") then
            panel.marketLabel:SetText("|cffFF9900Market: Auctionator unavailable — install/scan required|r")
        else
            panel.marketLabel:SetText("|cffFF9900Market: Auctionator integration disabled in settings|r")
        end
    else
        local marketParts = {}
        for _, method in ipairs({ "herbalism", "mining" }) do
            local badge = GA:GetMarketBadge(method)
            table.insert(marketParts, GA.MethodLabels[method] .. ": " .. badge)
        end
        panel.marketLabel:SetText("Market: " .. table.concat(marketParts, "  |  "))
    end

    -- Update rows
    for i = 1, 3 do
        local row = panel.rows[i]
        local rec = recs[i]
        if rec then
            row.method = rec.method
            row.methodLabel:SetText(rec.label)
            local lastSpot = GetLastSpot(rec.method)
            row.spotLabel:SetText(lastSpot and ("Last: " .. lastSpot) or "")
            row.gphLabel:SetText(string.format("~%s GPH", GA:FormatCopper(math.floor(rec.estimatedGPH))))
            row.mktBadge:SetText(GA:GetMarketBadge(rec.method))
            row.startBtn:Enable()
        else
            row.method = nil
            row.methodLabel:SetText("—")
            row.spotLabel:SetText("")
            row.gphLabel:SetText("")
            row.mktBadge:SetText("")
            row.startBtn:Disable()
        end
    end
end
