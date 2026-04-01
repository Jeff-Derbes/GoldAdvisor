-- UI/HistoryPanel.lua
-- History tab: session timeline (reverse-chronological) and by-method stats.
-- Phase 2 content: timeline list. Phase 5 will add by-method and trend views.

local GA = GoldAdvisor

local VIEW_TIMELINE = 1
local VIEW_BYMETHOD = 2

function GA:BuildHistoryPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints(parent)
    panel:Hide()
    GA.HistoryPanel = panel

    -- ── Sub-tab bar ───────────────────────────────────────────────────────────
    local subTabBar = CreateFrame("Frame", nil, panel)
    subTabBar:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, -2)
    subTabBar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, -2)
    subTabBar:SetHeight(22)

    local subTabs = {}
    local function MakeSubTab(label, view, xOffset)
        local tab = CreateFrame("Button", nil, subTabBar)
        tab:SetSize(100, 22)
        tab:SetPoint("LEFT", subTabBar, "LEFT", xOffset, 0)

        local bg = tab:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(tab)
        bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
        tab.bg = bg

        local lbl = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetAllPoints(tab)
        lbl:SetJustifyH("CENTER")
        lbl:SetText(label)
        tab.lbl = lbl

        tab:SetScript("OnClick", function()
            panel.activeView = view
            for _, st in pairs(subTabs) do
                st.bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
                st.lbl:SetTextColor(0.7, 0.7, 0.7, 1)
            end
            tab.bg:SetColorTexture(0.25, 0.18, 0.05, 0.95)
            tab.lbl:SetTextColor(1, 0.82, 0, 1)
            GA:RefreshHistoryPanel()
        end)

        subTabs[view] = tab
        return tab
    end

    MakeSubTab("Timeline",   VIEW_TIMELINE, 0)
    MakeSubTab("By Method",  VIEW_BYMETHOD, 102)

    -- Activate Timeline by default
    panel.activeView = VIEW_TIMELINE
    subTabs[VIEW_TIMELINE].bg:SetColorTexture(0.25, 0.18, 0.05, 0.95)
    subTabs[VIEW_TIMELINE].lbl:SetTextColor(1, 0.82, 0, 1)
    panel.subTabs = subTabs

    -- ── Scroll frame (shared by both views) ───────────────────────────────────
    -- Using plain ScrollFrame + manual Slider to avoid the deprecated
    -- UIPanelScrollFrameTemplate (deprecated since 10.1.0).
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", subTabBar, "BOTTOMLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -18, 4)
    panel.scroll = scroll

    local scrollChild = CreateFrame("Frame", nil, scroll)
    scrollChild:SetHeight(1)  -- grows dynamically
    scroll:SetScrollChild(scrollChild)
    panel.scrollChild = scrollChild

    -- Scrollbar
    local scrollBar = CreateFrame("Slider", nil, panel)
    scrollBar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 2, -16)
    scrollBar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 2, 16)
    scrollBar:SetWidth(8)
    scrollBar:SetOrientation("VERTICAL")
    scrollBar:SetValueStep(1)
    scrollBar:SetObeyStepOnDrag(true)
    scrollBar:SetMinMaxValues(0, 0)
    scrollBar:SetValue(0)

    local thumb = scrollBar:CreateTexture(nil, "THUMB")
    thumb:SetSize(8, 30)
    thumb:SetColorTexture(0.5, 0.42, 0.12, 0.85)
    scrollBar:SetThumbTexture(thumb)

    scrollBar:SetScript("OnValueChanged", function(self, value)
        scroll:SetVerticalScroll(value)
    end)
    scroll:SetScript("OnScrollRangeChanged", function(self, _, yRange)
        local range = math.max(0, yRange)
        scrollBar:SetMinMaxValues(0, range)
        scrollBar:SetValue(math.min(scrollBar:GetValue(), range))
        scrollBar:SetShown(range > 0)
    end)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local cur = scrollBar:GetValue()
        local min, max = scrollBar:GetMinMaxValues()
        scrollBar:SetValue(math.max(min, math.min(max, cur - delta * 40)))
    end)
    scroll:SetScript("OnSizeChanged", function(self)
        scrollChild:SetWidth(self:GetWidth())
    end)

    -- Refresh when panel is shown
    panel:SetScript("OnShow", function() GA:RefreshHistoryPanel() end)
end

-- ── Refresh ───────────────────────────────────────────────────────────────────

function GA:RefreshHistoryPanel()
    local panel = GA.HistoryPanel
    if not panel or not panel:IsShown() then return end

    -- Hide all previously created children before rebuilding
    local child = panel.scrollChild
    for _, v in pairs({ child:GetChildren() }) do
        v:Hide()
    end
    for _, fs in pairs({ child:GetRegions() }) do
        fs:Hide()
    end

    if panel.activeView == 1 then
        GA:BuildTimelineView(child)
    else
        GA:BuildByMethodView(child)
    end
end

-- ── Timeline view ─────────────────────────────────────────────────────────────

function GA:BuildTimelineView(parent)
    local sessions = GA:GetSessions()
    local y = 0

    if #sessions == 0 then
        local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -10)
        lbl:SetText("No sessions recorded yet. Start your first session!")
        parent:SetHeight(30)
        return
    end

    -- Reverse-chronological
    for i = #sessions, 1, -1 do
        local s = sessions[i]
        y = y - GA:BuildSessionRow(parent, s, y) - 4
    end

    parent:SetHeight(math.abs(y) + 10)
end

function GA:BuildSessionRow(parent, s, yOffset)
    local ROW_HEIGHT = 52

    local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, yOffset)
    row:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    row:SetHeight(ROW_HEIGHT)
    GA:SetFrameBackdrop(row, 0.07, 0.06, 0.03, 0.75)

    -- Method + spot
    local methodLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    methodLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -6)
    local spotStr = s.spot ~= "" and (" — " .. s.spot) or ""
    methodLbl:SetText((GA.MethodLabels[s.method] or s.method) .. spotStr)

    -- Gold earned
    local delta = (s.endGold or 0) - (s.startGold or 0)
    local goldLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    goldLbl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -6)
    goldLbl:SetJustifyH("RIGHT")
    local sign = delta >= 0 and "+" or ""
    goldLbl:SetText(sign .. GA:FormatCopper(delta))
    goldLbl:SetTextColor(delta >= 0 and 0 or 1, delta >= 0 and 1 or 0, 0, 1)

    -- GPH
    local gphLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gphLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -24)
    gphLbl:SetText("GPH: " .. (s.gph and GA:FormatCopper(s.gph) or "—"))
    gphLbl:SetTextColor(0.8, 0.8, 0.8, 1)

    -- Date
    local dateLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dateLbl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -24)
    dateLbl:SetJustifyH("RIGHT")
    local dateStr = s.startTime and date("%Y-%m-%d %H:%M", s.startTime) or "—"
    dateLbl:SetText(dateStr)
    dateLbl:SetTextColor(0.6, 0.6, 0.6, 1)

    -- Note (if any)
    if s.note and s.note ~= "" then
        local noteLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        noteLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -38)
        noteLbl:SetText("Note: " .. s.note)
        noteLbl:SetTextColor(0.6, 0.6, 0.6, 1)
    end

    return ROW_HEIGHT
end

-- ── By Method view ────────────────────────────────────────────────────────────

function GA:BuildByMethodView(parent)
    local stats = GoldAdvisorDB.methodStats
    local y = 0

    local hasData = false
    for _ in pairs(stats) do hasData = true break end

    if not hasData then
        local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -10)
        lbl:SetText("No data yet. Complete sessions to see stats by method.")
        parent:SetHeight(30)
        return
    end

    for _, method in ipairs(GA.Methods) do
        local s = stats[method]
        if s and s.sessions > 0 then
            y = y - GA:BuildMethodStatRow(parent, method, s, y) - 4
        end
    end

    parent:SetHeight(math.abs(y) + 10)
end

function GA:BuildMethodStatRow(parent, method, stats, yOffset)
    local ROW_HEIGHT = 62

    local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, yOffset)
    row:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    row:SetHeight(ROW_HEIGHT)
    GA:SetFrameBackdrop(row, 0.07, 0.06, 0.03, 0.75)

    local methodLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    methodLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -6)
    methodLbl:SetText(GA.MethodLabels[method] or method)
    methodLbl:SetTextColor(1, 0.82, 0, 1)

    local sessionsLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sessionsLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -22)
    sessionsLbl:SetText(string.format("Sessions: %d", stats.sessions))

    local avgLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    avgLbl:SetPoint("TOPLEFT", row, "TOPLEFT", 6, -36)
    avgLbl:SetText("Avg GPH: " .. GA:FormatCopper(stats.avgGPH))

    local bestLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bestLbl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -22)
    bestLbl:SetJustifyH("RIGHT")
    bestLbl:SetText("Best: " .. GA:FormatCopper(stats.bestGPH))

    local totalLbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    totalLbl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -36)
    totalLbl:SetJustifyH("RIGHT")
    totalLbl:SetText("Total: " .. GA:FormatCopper(stats.totalGold))

    return ROW_HEIGHT
end
