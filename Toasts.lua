local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")

local COPPER_R, COPPER_G, COPPER_B = 0.85, 0.52, 0.25
local ADDON_FOLDER = "Interface\\AddOns\\KarQoL\\Sounds\\"

KarQoL.ToastSounds = {
    none = {
        label = "None (Silent)",
    },
    chaChing = {
        label = "Cash Register (Cha-Ching!)",
        file = ADDON_FOLDER .. "cha-ching.ogg",
        fallbackKitId = (SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND) or 120,
    },
    auction = {
        label = "Auction Window Open (Coin Clink)",
        kitId = (SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN) or 5274,
    },
    auctionClose = {
        label = "Auction Window Close",
        kitId = (SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_CLOSE) or 5275,
    },
    lootCoin = {
        label = "Loot Coin Drop",
        kitId = (SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND) or 120,
    },
    readyCheck = {
        label = "Ready Check Chime",
        kitId = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960,
    },
    levelUp = {
        label = "Quest Complete Fanfare",
        kitId = (SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE) or 878,
    },
    raidWarning = {
        label = "Raid Warning Bell",
        kitId = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959,
    },
}

KarQoL.ToastSoundValues = {
    none         = "None (Silent)",
    chaChing     = "Cash Register (Cha-Ching!)",
    auction      = "Auction Window Open (Coin Clink)",
    auctionClose = "Auction Window Close",
    lootCoin     = "Loot Coin Drop",
    readyCheck   = "Ready Check Chime",
    levelUp      = "Quest Complete Fanfare",
    raidWarning  = "Raid Warning Bell",
}

local toastDefaults = {
    profile = {
        channel = "Master",
        autoDismiss = true,
        toastDuration = 4.0,
        toastScale = 1.0,
        toastOpacity = 0.96,
        anchor = {
            point = "TOP",
            x = 0,
            y = -90,
        },
    },
}

function KarQoL:InitToastSystem()
    if self.toastInitialized then return end
    self.toastInitialized = true

    self.toastDB = self:EnsureDB():RegisterNamespace("Toasts", toastDefaults)
    self.activeToasts = {}

    self:RegisterModuleOptions("ToastSystem", {
        type = "group",
        name = "Toasts & Sounds",
        desc = "Configure the shared popup notification banner, screen anchor position, scale, opacity, and audio channel used across KarQoL modules.",
        category = "utilities",
        order = 5,
        args = {
            channel = {
                type = "select",
                name = "Audio Channel",
                desc = "Master plays even if Sound Effects are muted.",
                order = 1,
                values = {
                    Master   = "Master (Always Audible)",
                    SFX      = "Sound Effects",
                    Dialog   = "Dialog",
                    Ambience = "Ambience",
                },
                get = function() return self.toastDB.profile.channel end,
                set = function(_, val) self.toastDB.profile.channel = val end,
            },
            autoDismiss = {
                type = "toggle",
                name = "Auto-Dismiss Toasts",
                desc = "Automatically fades out toast popups after the timer expires. Uncheck to keep toasts visible until you close them.",
                order = 2,
                width = "full",
                get = function() return self.toastDB.profile.autoDismiss end,
                set = function(_, val) self.toastDB.profile.autoDismiss = val end,
            },
            toastDuration = {
                type = "range",
                name = "Toast Display Duration (Seconds)",
                desc = "How long toast popups stay visible before auto-dismissing.",
                order = 3,
                min = 2,
                max = 15,
                step = 0.5,
                disabled = function() return not self.toastDB.profile.autoDismiss end,
                get = function() return self.toastDB.profile.toastDuration end,
                set = function(_, val) self.toastDB.profile.toastDuration = val end,
            },
            toastScale = {
                type = "range",
                name = "Toast Scale",
                desc = "Adjusts the overall size of toast popups and the anchor box.",
                order = 4,
                min = 0.7,
                max = 1.6,
                step = 0.05,
                isPercent = true,
                get = function() return self.toastDB.profile.toastScale end,
                set = function(_, val)
                    self.toastDB.profile.toastScale = val
                    if self.toastAnchorFrame then
                        self.toastAnchorFrame:SetScale(val)
                    end
                    self:LayoutToasts()
                end,
            },
            toastOpacity = {
                type = "range",
                name = "Background Opacity",
                desc = "Adjusts how solid or transparent the toast background is.",
                order = 5,
                min = 0.2,
                max = 1.0,
                step = 0.05,
                isPercent = true,
                get = function() return self.toastDB.profile.toastOpacity end,
                set = function(_, val)
                    self.toastDB.profile.toastOpacity = val
                    for _, toast in ipairs(self.activeToasts) do
                        if toast.SetBackdropColor then
                            toast:SetBackdropColor(0.08, 0.07, 0.06, val)
                        end
                    end
                end,
            },
            toggleAnchor = {
                type = "execute",
                name = "Move Toast Anchor",
                desc = "Shows a draggable copper anchor frame so you can position where toast popups appear.",
                order = 6,
                func = function() self:ToggleToastAnchor() end,
            },
            resetAnchor = {
                type = "execute",
                name = "Reset Toast Position",
                desc = "Resets the toast anchor back to top-center.",
                order = 7,
                func = function()
                    self.toastDB.profile.anchor = { point = "TOP", x = 0, y = -90 }
                    if self.toastAnchorFrame then
                        self.toastAnchorFrame:ClearAllPoints()
                        self.toastAnchorFrame:SetPoint("TOP", UIParent, "TOP", 0, -90)
                    end
                    self:LayoutToasts()
                end,
            },
            testToast = {
                type = "execute",
                name = "Test Toast Popup",
                desc = "Displays a sample toast using your current layout, scale, and opacity settings.",
                order = 8,
                func = function()
                    self:ShowToast("KarQoL Toast", "Sample notification preview.", "Interface\\Icons\\INV_Misc_Coin_01", "auction")
                end,
            },
        },
    })
end

function KarQoL:PlaySoundAlert(soundKey)
    if not self.toastDB then self:InitToastSystem() end
    local soundEntry = self.ToastSounds[soundKey]
    if not soundEntry then return end

    local channel = self.toastDB.profile.channel or "Master"

    if soundEntry.file and PlaySoundFile then
        local willPlay = PlaySoundFile(soundEntry.file, channel)
        if not willPlay and soundEntry.fallbackKitId and PlaySound then
            PlaySound(soundEntry.fallbackKitId, channel)
        end
    elseif soundEntry.kitId and PlaySound then
        PlaySound(soundEntry.kitId, channel)
    end
end

function KarQoL:GetOrCreateToastAnchor()
    if not self.toastDB then self:InitToastSystem() end
    if self.toastAnchorFrame then
        self.toastAnchorFrame:SetScale(self.toastDB.profile.toastScale or 1.0)
        return self.toastAnchorFrame
    end

    local cfg = self.toastDB.profile.anchor or { point = "TOP", x = 0, y = -90 }
    local f = CreateFrame("Frame", "KarQoLToastAnchorFrame", UIParent, "BackdropTemplate")
    f:SetSize(290, 52)
    f:SetScale(self.toastDB.profile.toastScale or 1.0)
    f:SetPoint(cfg.point or "TOP", UIParent, cfg.point or "TOP", cfg.x or 0, cfg.y or -90)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(120)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 2,
        })
        f:SetBackdropColor(0.14, 0.09, 0.05, 0.90)
        f:SetBackdropBorderColor(COPPER_R, COPPER_G, COPPER_B, 1.0)
    end

    local label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("CENTER", 0, 5)
    label:SetText("|cffd98540KarQoL Toast Anchor|r (Drag to Move)")

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOP", label, "BOTTOM", 0, -2)
    hint:SetText("|cff33ff99Right-Click to Lock & Hide|r")

    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, _, x, y = frame:GetPoint(1)
        self.toastDB.profile.anchor = {
            point = point or "CENTER",
            x = math.floor((x or 0) + 0.5),
            y = math.floor((y or 0) + 0.5),
        }
        self:LayoutToasts()
    end)

    f:SetScript("OnMouseUp", function(frame, button)
        if button == "RightButton" then
            frame:Hide()
        end
    end)

    f:Hide()
    self.toastAnchorFrame = f
    return f
end

function KarQoL:ToggleToastAnchor()
    local f = self:GetOrCreateToastAnchor()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        f:Raise()
    end
end

function KarQoL:LayoutToasts()
    if not self.toastDB then self:InitToastSystem() end

    local anchor = self:GetOrCreateToastAnchor()
    local scale = self.toastDB.profile.toastScale or 1.0
    local _, centerY = anchor:GetCenter()
    local screenMidY = ((UIParent:GetHeight() or 768) / scale) * 0.5
    local growUp = (centerY and centerY < screenMidY)

    local yOffset = 0
    for _, toast in ipairs(self.activeToasts) do
        toast:SetScale(scale)
        toast:ClearAllPoints()
        if growUp then
            toast:SetPoint("BOTTOM", anchor, "BOTTOM", 0, yOffset)
        else
            toast:SetPoint("TOP", anchor, "TOP", 0, -yOffset)
        end
        yOffset = yOffset + toast:GetHeight() + 8
    end
end

function KarQoL:ShowToast(titleText, bodyText, iconPath, soundKey)
    if not self.toastDB then self:InitToastSystem() end

    if soundKey and soundKey ~= "none" then
        self:PlaySoundAlert(soundKey)
    end

    local scale = self.toastDB.profile.toastScale or 1.0
    local opacity = self.toastDB.profile.toastOpacity or 0.96

    local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    f:SetSize(290, 52)
    f:SetScale(scale)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(100)
    f:EnableMouse(true)

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 18,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        f:SetBackdropColor(0.08, 0.07, 0.06, opacity)
        f:SetBackdropBorderColor(COPPER_R, COPPER_G, COPPER_B, 1.0)
    end

    local function DismissToast()
        if f.dismissed then return end
        f.dismissed = true
        for idx, t in ipairs(self.activeToasts) do
            if t == f then
                table.remove(self.activeToasts, idx)
                break
            end
        end
        f:Hide()
        f:SetParent(nil)
        self:LayoutToasts()
    end

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("TOPRIGHT", -2, -2)
    closeBtn:SetScript("OnClick", DismissToast)

    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(32, 32)
    icon:SetPoint("LEFT", 10, 0)
    icon:SetTexture(iconPath or "Interface\\Icons\\INV_Misc_Coin_01")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -2)
    title:SetPoint("RIGHT", closeBtn, "LEFT", -2, 0)
    title:SetJustifyH("LEFT")
    title:SetText("|cffd98540" .. tostring(titleText) .. "|r")

    local body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    body:SetPoint("RIGHT", closeBtn, "LEFT", -2, 0)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(false)
    body:SetText("|cffffd100" .. tostring(bodyText) .. "|r")

    f:SetScript("OnMouseUp", DismissToast)

    table.insert(self.activeToasts, 1, f)
    self:LayoutToasts()
    f:Show()

    if self.toastDB.profile.autoDismiss then
        local duration = self.toastDB.profile.toastDuration or 4.0
        C_Timer.After(duration, DismissToast)
    end
end

if KarQoL.db then
    KarQoL:InitToastSystem()
else
    hooksecurefunc(KarQoL, "OnInitialize", function(self)
        self:InitToastSystem()
    end)
end