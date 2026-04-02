-- UI/MainFrame.lua
-- Primary addon window: draggable frame, tab controller, close/minimize.

local GA = GoldAdvisor

local FRAME_WIDTH  = 360
local FRAME_HEIGHT = 420
local TAB_NAMES    = { "Recommend", "History", "Settings" }

function GA:BuildMainFrame()
    if GA.MainFrame then return end

    -- ── Root frame ────────────────────────────────────────────────────────────
    local f = CreateFrame("Frame", "GoldAdvisorFrame", UIParent, "BackdropTemplate")
    f:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        -- Persist position
        local x, y = self:GetLeft(), self:GetTop()
        GA:SetSetting("windowX", x)
        GA:SetSetting("windowY", y)
    end)

    GA:SetFrameBackdrop(f)

    -- Default position: bottom-right
    local savedX = GA:GetSetting("windowX")
    local savedY = GA:GetSetting("windowY")
    if savedX and savedY then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", savedX, savedY)
    else
        f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 120)
    end

    -- ── Title bar ─────────────────────────────────────────────────────────────
    local titleBar = CreateFrame("Frame", nil, f, "BackdropTemplate")
    titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    titleBar:SetHeight(24)
    GA:SetFrameBackdrop(titleBar, 0.08, 0.06, 0.01, 0.98)

    local title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", titleBar, "LEFT", 8, 0)
    title:SetText("|cffFFD100GoldAdvisor|r")

    -- Close button
    local closeBtn = CreateFrame("Button", nil, titleBar, "UIPanelCloseButton")
    closeBtn:SetPoint("RIGHT", titleBar, "RIGHT", 2, 0)
    closeBtn:SetSize(20, 20)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- ── Tab bar ───────────────────────────────────────────────────────────────
    local tabBar = CreateFrame("Frame", nil, f)
    tabBar:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0)
    tabBar:SetPoint("TOPRIGHT", titleBar, "BOTTOMRIGHT", 0, 0)
    tabBar:SetHeight(26)

    local tabs = {}
    local tabWidth = math.floor(FRAME_WIDTH / #TAB_NAMES)

    for i, name in ipairs(TAB_NAMES) do
        local tab = GA:CreateTab(tabBar, name, function()
            GA:SelectTab(i)
        end)
        tab:SetWidth(tabWidth)
        if i == 1 then
            tab:SetPoint("LEFT", tabBar, "LEFT", 0, 0)
        else
            tab:SetPoint("LEFT", tabs[i-1], "RIGHT", 0, 0)
        end
        tab:SetPoint("TOP", tabBar, "TOP", 0, 0)
        tab:SetPoint("BOTTOM", tabBar, "BOTTOM", 0, 0)
        tabs[i] = tab
    end

    -- ── Content area ──────────────────────────────────────────────────────────
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", tabBar, "BOTTOMLEFT", 0, -2)
    content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)

    -- ── Store refs ────────────────────────────────────────────────────────────
    f.tabs    = tabs
    f.content = content
    GA.MainFrame = f

    -- Build sub-panels (they attach to content)
    GA:BuildRecommendPanel(content)
    GA:BuildHistoryPanel(content)
    GA:BuildSettingsPanel(content)

    -- Select default tab
    GA:SelectTab(1)

    f:Show()
end

-- ── Tab switching ─────────────────────────────────────────────────────────────

local PANELS = { "RecommendPanel", "HistoryPanel", "SettingsPanel" }

function GA:SelectTab(index)
    local f = GA.MainFrame
    if not f then return end

    for i, tabName in ipairs(PANELS) do
        local panel = GA[tabName]
        if panel then
            if i == index then panel:Show() else panel:Hide() end
        end
        if f.tabs[i] then
            f.tabs[i]:SetActive(i == index)
        end
    end

    GA.activeTab = index
end

-- ── Toggle ────────────────────────────────────────────────────────────────────

function GA:ToggleMainFrame()
    if not GA.MainFrame then
        GA:BuildMainFrame()
    else
        if GA.MainFrame:IsShown() then
            GA.MainFrame:Hide()
        else
            GA.MainFrame:Show()
        end
    end
end

-- ── Stub for settings panel (built here to keep MainFrame self-contained) ─────

function GA:BuildSettingsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints(parent)
    panel:Hide()
    GA.SettingsPanel = panel

    local y = -10

    local function AddToggle(label, settingKey)
        local row = CreateFrame("Frame", nil, panel)
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, y)
        row:SetSize(330, 22)
        y = y - 26

        local lbl = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lbl:SetPoint("LEFT", row, "LEFT", 0, 0)
        lbl:SetText(label)

        local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetPoint("RIGHT", row, "RIGHT", 0, 0)
        cb:SetSize(20, 20)
        cb:SetChecked(GA:GetSetting(settingKey))
        cb:SetScript("OnClick", function(self)
            GA:SetSetting(settingKey, self:GetChecked())
            if settingKey == "auctionatorEnabled" or settingKey == "tsmEnabled" then
                GA:CheckDependencies()
                GA:RefreshRecommendations()
                GA:RefreshDailyBriefing()
            end
        end)

        return cb
    end

    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, y)
    title:SetText("Settings")
    y = y - 30

    AddToggle("Enable Auctionator integration", "auctionatorEnabled")
    AddToggle("Enable TSM integration",         "tsmEnabled")
    AddToggle("Show Daily Briefing on login",   "showDailyBriefing")
end
