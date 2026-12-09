local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL", true) or LibStub("AceAddon-3.0"):GetAddon("KarUtils")
local BulkBuy = KarQoL:NewModule("BulkBuy", "AceEvent-3.0", "AceHook-3.0")

local COPPER_R, COPPER_G, COPPER_B = 0.85, 0.52, 0.25

local defaults = {
    profile = {
        enabled = false,
        requireAlt = false,
    },
}

local function FormatMoney(copper)
    if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then
        return C_CurrencyInfo.GetCoinTextureString(copper)
    elseif GetCoinTextureString then
        return GetCoinTextureString(copper)
    end
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    local c = copper % 100
    return string.format("%dg %ds %dc", g, s, c)
end

local function FetchMerchantItemInfo(slotIndex)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local info = C_MerchantFrame.GetItemInfo(slotIndex)
        if info then
            return info.name, info.texture, info.price, info.stackCount, info.numAvailable, info.isPurchasable, info.isUsable, info.hasExtendedCost
        end
    elseif GetMerchantItemInfo then
        return GetMerchantItemInfo(slotIndex)
    end
end

function BulkBuy:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("BulkBuy", defaults)
    self:SetEnabledState(self.db.profile.enabled)

    KarQoL:RegisterModuleOptions("BulkBuy", {
        type = "group",
        name = "Bulk Vendor Buy",
        desc = "Opens a bulk-purchase popup when Shift-clicking vendor items to buy full stacks, max affordable, or a custom quantity.",
        category = "loot",
        order = 15,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Bulk Vendor Buy",
                desc = "Intercepts Shift-clicks on merchant items to open a multi-stack purchase window.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            requireAlt = {
                type = "toggle",
                name = "Use Alt-Click Instead of Shift-Click",
                desc = "Uses Alt-Click to open the Bulk Buy popup so Blizzard's default Shift-Click split stack stays untouched.",
                order = 2,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.requireAlt end,
                set = function(_, val) self.db.profile.requireAlt = val end,
            },
        },
    })
end

function BulkBuy:OnEnable()
    self:RegisterEvent("MERCHANT_CLOSED", "ClosePopup")
    if MerchantItemButton_OnModifiedClick then
        self:RawHook("MerchantItemButton_OnModifiedClick", "OnMerchantModifiedClick", true)
    end
end

function BulkBuy:OnDisable()
    self:UnregisterAllEvents()
    self:UnhookAll()
    self:ClosePopup()
end

function BulkBuy:ClosePopup()
    if self.popup then
        self.popup:Hide()
    end
end

function BulkBuy:GetMaxAffordableAndSpace(slotIndex, price, batchSize, maxStack, numAvailable)
    local byGold = (price and price > 0) and (math.floor((GetMoney() or 0) / price) * batchSize) or 9999

    local freeSlots = 0
    local GetFree = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    if GetFree then
        for bag = 0, (NUM_BAG_SLOTS or 4) do
            local slots, bagType = GetFree(bag)
            if slots and bagType == 0 then
                freeSlots = freeSlots + slots
            end
        end
    end

    local effectiveStack = math.max(1, maxStack or 1)
    local bySpace = (freeSlots > 0) and (freeSlots * effectiveStack) or effectiveStack

    local maxQty = math.min(byGold, bySpace)
    if numAvailable and numAvailable > 0 then
        maxQty = math.min(maxQty, numAvailable * batchSize)
    end

    return math.max(batchSize, maxQty)
end

function BulkBuy:ExecutePurchase(slotIndex, totalQty, batchSize, maxStack)
    if totalQty <= 0 then return end

    local remaining = totalQty
    local stepMax = math.max(batchSize, maxStack or batchSize)

    while remaining > 0 do
        local chunk = math.min(remaining, stepMax)
        if batchSize > 1 then
            chunk = math.max(batchSize, math.floor(chunk / batchSize) * batchSize)
        end
        BuyMerchantItem(slotIndex, chunk)
        remaining = remaining - chunk
    end
end

function BulkBuy:OnMerchantModifiedClick(buttonFrame, mouseButton)
    local modifierMatch = self.db.profile.requireAlt and IsAltKeyDown() or (not self.db.profile.requireAlt and IsShiftKeyDown())

    if self.db.profile.enabled and modifierMatch and not IsControlKeyDown() then
        local slotIndex = buttonFrame:GetID()
        local name, texture, price, batchSize, numAvailable, isPurchasable, isUsable, extendedCost = FetchMerchantItemInfo(slotIndex)
        local maxStack = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(slotIndex)) or batchSize or 1

        if name and not extendedCost and (maxStack > 1 or batchSize > 1) then
            self:OpenBuyPopup(slotIndex, name, texture, price or 0, batchSize or 1, maxStack, numAvailable or -1)
            return
        end
    end

    return self.hooks["MerchantItemButton_OnModifiedClick"](buttonFrame, mouseButton)
end

function BulkBuy:CreatePopupFrame()
    local f = CreateFrame("Frame", "KarQoLBulkBuyFrame", UIParent, "BackdropTemplate")
    f:SetSize(256, 162)
    f:SetPoint("CENTER")
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(100)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)

    tinsert(UISpecialFrames, "KarQoLBulkBuyFrame")

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = 20,
            insets = { left = 5, right = 5, top = 5, bottom = 5 },
        })
        f:SetBackdropColor(0.07, 0.06, 0.05, 1.0) -- Solid opaque dark background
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
    title:SetPoint("LEFT", headerBg, "LEFT", 8, 0)
    title:SetText("|cffd98540KarQoL|r Bulk Buy")

    local closeBtn = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    closeBtn:SetSize(22, 22)
    closeBtn:SetPoint("TOPRIGHT", -3, -3)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    -- Item Icon + Name
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("TOPLEFT", 14, -38)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon = icon

    local itemName = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    itemName:SetPoint("LEFT", icon, "RIGHT", 8, 5)
    itemName:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    itemName:SetJustifyH("LEFT")
    itemName:SetWordWrap(false)
    f.itemName = itemName

    local costText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    costText:SetPoint("TOPLEFT", itemName, "BOTTOMLEFT", 0, -2)
    costText:SetPoint("RIGHT", f, "RIGHT", -12, 0)
    costText:SetJustifyH("LEFT")
    f.costText = costText

    -- Compact Quantity EditBox
    local ebBg = CreateFrame("Frame", nil, f, "BackdropTemplate")
    ebBg:SetSize(228, 26)
    ebBg:SetPoint("TOP", 0, -76)
    if ebBg.SetBackdrop then
        ebBg:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        ebBg:SetBackdropColor(0.02, 0.02, 0.02, 1.0)
        ebBg:SetBackdropBorderColor(COPPER_R * 0.8, COPPER_G * 0.8, COPPER_B * 0.8, 1.0)
    end

    local eb = CreateFrame("EditBox", nil, ebBg)
    eb:SetPoint("TOPLEFT", 6, -2)
    eb:SetPoint("BOTTOMRIGHT", -6, 2)
    eb:SetNumeric(true)
    eb:SetAutoFocus(false)
    eb:SetJustifyH("CENTER")
    eb:SetFontObject("GameFontHighlight")
    f.qtyBox = eb

    -- Bottom Action Row: [ 1 Stack ]  [ Max ]  [ Buy ]
    local btnW = 73
    local stackBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    stackBtn:SetSize(btnW, 24)
    stackBtn:SetPoint("BOTTOMLEFT", 14, 14)
    f.stackBtn = stackBtn

    local maxBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    maxBtn:SetSize(btnW, 24)
    maxBtn:SetPoint("LEFT", stackBtn, "RIGHT", 4, 0)
    f.maxBtn = maxBtn

    local buyBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    buyBtn:SetSize(btnW, 24)
    buyBtn:SetPoint("LEFT", maxBtn, "RIGHT", 4, 0)
    buyBtn:SetText("|cff33ff99Buy|r")
    f.buyBtn = buyBtn

    f:Hide()
    self.popup = f
    return f
end

function BulkBuy:OpenBuyPopup(slotIndex, name, texture, price, batchSize, maxStack, numAvailable)
    local f = self.popup or self:CreatePopupFrame()

    f.icon:SetTexture(texture)
    f.itemName:SetText("|cffffd100" .. name .. "|r")

    local defaultQty = math.max(batchSize, maxStack)
    local maxQty = self:GetMaxAffordableAndSpace(slotIndex, price, batchSize, maxStack, numAvailable)

    f.stackBtn:SetText("Stack (" .. maxStack .. ")")
    f.maxBtn:SetText("Max (" .. maxQty .. ")")

        local function UpdateCost()
        local qty = tonumber(((f.qtyBox:GetText() or ""):gsub("%s+", ""))) or 0
        local batches = math.ceil(qty / math.max(1, batchSize))
        f.costText:SetText("Cost: " .. FormatMoney(batches * price))
    end

    local function ConfirmBuy()
        local qty = tonumber(((f.qtyBox:GetText() or ""):gsub("%s+", ""))) or 0
        if qty > 0 then
            self:ExecutePurchase(slotIndex, qty, batchSize, maxStack)
        end
        f:Hide()
    end

    f.qtyBox:SetText(tostring(defaultQty))
    UpdateCost()

    f.qtyBox:SetScript("OnTextChanged", UpdateCost)
    f.qtyBox:SetScript("OnEnterPressed", ConfirmBuy)
    f.qtyBox:SetScript("OnEscapePressed", function() f:Hide() end)

    f.stackBtn:SetScript("OnClick", function()
        f.qtyBox:SetText(tostring(maxStack))
        UpdateCost()
    end)

    f.maxBtn:SetScript("OnClick", function()
        local freshMax = self:GetMaxAffordableAndSpace(slotIndex, price, batchSize, maxStack, numAvailable)
        f.qtyBox:SetText(tostring(freshMax))
        UpdateCost()
    end)

    f.buyBtn:SetScript("OnClick", ConfirmBuy)

    f:Show()
    f:Raise()
end