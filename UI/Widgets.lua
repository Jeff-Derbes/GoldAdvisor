-- UI/Widgets.lua
-- Shared UI helper constructors: buttons, labels, separators, tabs, tooltips.

local GA = GoldAdvisor

-- ── Button ────────────────────────────────────────────────────────────────────

function GA:CreateButton(parent, text, width, height, onClick)
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width or 120, height or 22)
    btn:SetText(text)
    if onClick then btn:SetScript("OnClick", onClick) end
    return btn
end

-- ── Label (FontString) ────────────────────────────────────────────────────────

function GA:CreateLabel(parent, text, fontSize, justify)
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetText(text or "")
    label:SetJustifyH(justify or "LEFT")
    if fontSize then
        label:SetFont(label:GetFont(), fontSize)
    end
    return label
end

-- ── Horizontal separator ──────────────────────────────────────────────────────

function GA:CreateSeparator(parent, width)
    local sep = parent:CreateTexture(nil, "ARTWORK")
    sep:SetHeight(1)
    sep:SetWidth(width or 300)
    sep:SetColorTexture(0.3, 0.3, 0.3, 0.8)
    return sep
end

-- ── Tab button ────────────────────────────────────────────────────────────────

function GA:CreateTab(parent, text, onClick)
    local tab = CreateFrame("Button", nil, parent)
    tab:SetSize(80, 24)

    local bg = tab:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(tab)
    bg:SetColorTexture(0.15, 0.15, 0.15, 0.9)
    tab.bg = bg

    local label = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetAllPoints(tab)
    label:SetJustifyH("CENTER")
    label:SetText(text)
    tab.label = label

    tab:SetScript("OnClick", onClick)

    tab.SetActive = function(self, active)
        if active then
            self.bg:SetColorTexture(0.25, 0.18, 0.05, 0.95)
            self.label:SetTextColor(1, 0.82, 0, 1)   -- gold
        else
            self.bg:SetColorTexture(0.15, 0.15, 0.15, 0.9)
            self.label:SetTextColor(0.8, 0.8, 0.8, 1)
        end
    end

    tab:SetActive(false)
    return tab
end

-- ── Mood filter button ────────────────────────────────────────────────────────

function GA:CreateMoodButton(parent, moodKey, moodLabel, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(70, 20)
    btn.moodKey = moodKey

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(btn)
    bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
    btn.bg = bg

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetAllPoints(btn)
    label:SetJustifyH("CENTER")
    label:SetText(moodLabel)
    btn.label = label

    btn:SetScript("OnClick", function(self) onClick(self.moodKey) end)

    btn.SetActive = function(self, active)
        if active then
            self.bg:SetColorTexture(0.6, 0.4, 0.0, 0.9)
            self.label:SetTextColor(1, 1, 1, 1)
        else
            self.bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
            self.label:SetTextColor(0.7, 0.7, 0.7, 1)
        end
    end

    btn:SetActive(false)
    return btn
end

-- ── Tooltip helper ────────────────────────────────────────────────────────────

function GA:AttachTooltip(frame, title, bodyText)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0, true)
        if bodyText then
            GameTooltip:AddLine(bodyText, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

-- ── Backdrop helper ───────────────────────────────────────────────────────────

function GA:SetFrameBackdrop(frame, r, g, b, a)
    if not frame.SetBackdrop then return end  -- pre-Shadowlands check
    frame:SetBackdrop({
        bgFile   = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets   = { left=3, right=3, top=3, bottom=3 },
    })
    frame:SetBackdropColor(r or 0.05, g or 0.05, b or 0.05, a or 0.92)
    frame:SetBackdropBorderColor(0.3, 0.25, 0.1, 1)
end
