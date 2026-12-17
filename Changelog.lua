local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")

local COPPER_R, COPPER_G, COPPER_B = 0.85, 0.52, 0.25

local CATEGORY_COLORS = {
    Added   = "|cff33ff99",
    Changed = "|cffffd100",
    Fixed   = "|cff66ccff",
    Removed = "|cffff5555",
}

-- Update these sections whenever you bump ## Version in KarQoL.toc
KarQoL.LatestChangelog = {
    {
        category = "Added",
        items = {
            "Toasts for the modules to use.",
            "Toast alers when profession is maxed out. No more wasted crafts!",
            "Toasts when your class buffs expire.",
            "Added a helper to find herbs. Helpful when your graphics has a lot of ground clutter."
        },
    },
    {
        category = "Changed",
        items = {},
    },
    {
        category = "Fixed",
        items = {
            "Lua error in the update checker.",
        },
    },
    {
        category = "Removed",
        items = {},
    },
}

function KarQoL:CheckChangelogPopup()
    if not (self.db and self.db.global) then return end
    if self.db.global.suppressChangelog then return end

    local currentVer = tostring(self.version or "Dev")
    local lastSeen = self.db.global.lastSeenVersion

    if currentVer ~= "Dev" and lastSeen ~= currentVer then
        C_Timer.After(3, function()
            self:ShowChangelogWindow()
        end)
    end
end

function KarQoL:CreateChangelogFrame()
    local f = CreateFrame("Frame", "KarQoLChangelogFrame", UIParent, "BackdropTemplate")
    f:SetSize(390, 260)
    f:SetPoint("CENTER")
    f:SetFrameStrata("TOOLTIP")
    f:SetFrameLevel(100)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)

    tinsert(UISpecialFrames, "KarQoLChangelogFrame")

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 20,
            insets = { left = 5, right = 5, top = 5, bottom = 5 },
        })
        f:SetBackdropColor(0.08, 0.07, 0.06, 1.0)
        f:SetBackdropBorderColor(COPPER_R, COPPER_G, COPPER_B, 1.0)
    end

    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)

    -- Header Bar
    local headerBg = f:CreateTexture(nil, "ARTWORK")
    headerBg:SetColorTexture(0.14, 0.10, 0.07, 1.0)
    headerBg:SetPoint("TOPLEFT", 6, -6)
    headerBg:SetPoint("TOPRIGHT", -6, -6)
    headerBg:SetHeight(24)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("LEFT", headerBg, "LEFT", 10, 0)
    title:SetText("|cffd98540KarQoL|r — What's New (|cff33ff99v" .. tostring(self.version) .. "|r)")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetSize(22, 22)
    closeBtn:SetPoint("TOPRIGHT", -3, -3)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- ScrollFrame for Categorized Bullet List
    local scrollFrame = CreateFrame("ScrollFrame", "KarQoLChangelogScroll", f, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 16, -38)
    scrollFrame:SetPoint("BOTTOMRIGHT", -28, 40)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(340, 1)
    scrollFrame:SetScrollChild(content)

    local yOffset = 2
    for secIdx, section in ipairs(self.LatestChangelog) do
        if section.items and #section.items > 0 then
            if secIdx > 1 then
                yOffset = yOffset + 4
            end

            local catColor = CATEGORY_COLORS[section.category] or "|cffd98540"
            local catHeader = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            catHeader:SetPoint("TOPLEFT", 2, -yOffset)
            catHeader:SetText(catColor .. section.category .. "|r")
            yOffset = yOffset + math.max(14, catHeader:GetStringHeight()) + 4

            for _, lineText in ipairs(section.items) do
                local bullet = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                bullet:SetPoint("TOPLEFT", 8, -yOffset)
                bullet:SetText("|cffd98540•|r")

                local text = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                text:SetPoint("TOPLEFT", 20, -yOffset)
                text:SetWidth(316)
                text:SetJustifyH("LEFT")
                text:SetSpacing(2)
                text:SetText("|cffe6e6e6" .. lineText .. "|r")

                local lineHeight = math.max(14, text:GetStringHeight())
                yOffset = yOffset + lineHeight + 5
            end
        end
    end

    content:SetHeight(math.max(1, yOffset))

    local desiredHeight = math.min(360, math.max(150, yOffset + 84))
    f:SetHeight(desiredHeight)

    -- Bottom-Left Checkbox: Don't show again on login
    local suppressCheck = CreateFrame("CheckButton", "KarQoLSuppressChangelogCheck", f, "UICheckButtonTemplate")
    suppressCheck:SetSize(22, 22)
    suppressCheck:SetPoint("BOTTOMLEFT", 12, 9)
    suppressCheck:SetScript("OnClick", function(cb)
        if KarQoL.db and KarQoL.db.global then
            KarQoL.db.global.suppressChangelog = cb:GetChecked() and true or false
            LibStub("AceConfigRegistry-3.0"):NotifyChange("KarQoL")
        end
    end)
    f.suppressCheck = suppressCheck

    local suppressLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    suppressLabel:SetPoint("LEFT", suppressCheck, "RIGHT", 2, 0)
    suppressLabel:SetText("|cffccccccDon't show again on login|r")

    -- Bottom-Right Button: Got It
    local okBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    okBtn:SetSize(86, 22)
    okBtn:SetPoint("BOTTOMRIGHT", -14, 10)
    okBtn:SetText("Got It")
    okBtn:SetScript("OnClick", function()
        if KarQoL.db and KarQoL.db.global then
            KarQoL.db.global.lastSeenVersion = tostring(KarQoL.version or "Dev")
        end
        f:Hide()
    end)

    f:Hide()
    self.changelogFrame = f
    return f
end

function KarQoL:ShowChangelogWindow()
    local f = self.changelogFrame or self:CreateChangelogFrame()
    if f.suppressCheck and self.db and self.db.global then
        f.suppressCheck:SetChecked(self.db.global.suppressChangelog or false)
    end
    f:Show()
    f:Raise()
end