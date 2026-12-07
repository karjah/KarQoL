local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local AutoVendor = KarQoL:NewModule("AutoVendor", "AceEvent-3.0")

local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local GetItemInfoBySlot = (C_Container and C_Container.GetContainerItemInfo) or GetContainerItemInfo
local UseBagItem = (C_Container and C_Container.UseContainerItem) or UseContainerItem
local FetchItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo

local defaults = {
    profile = {
        enabled = false,
        printSummary = true,
    },
}

function AutoVendor:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("AutoVendor", defaults)
    self:SetEnabledState(self.db.profile.enabled)

    KarQoL:RegisterModuleOptions("AutoVendor", {
        type = "group",
        name = "Auto-Sell Junk",
        desc = "Automatically sells poor-quality (gray) junk items when opening a merchant.",
        category = "loot",
        order = 10,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Auto-Sell",
                desc = "Automatically sell poor-quality (gray) items when opening a vendor.",
                order = 1,
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            printSummary = {
                type = "toggle",
                name = "Print Gold Summary",
                desc = "Show total copper/silver/gold earned in chat.",
                order = 2,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.printSummary end,
                set = function(_, val) self.db.profile.printSummary = val end,
            },
        },
    })
end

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


function AutoVendor:OnEnable()
    self:RegisterEvent("MERCHANT_SHOW")
end

function AutoVendor:OnDisable()
    self:UnregisterAllEvents()
end

function AutoVendor:MERCHANT_SHOW()
    if not (GetNumSlots and GetItemInfoBySlot and UseBagItem and FetchItemInfo) then return end

    local totalEarned = 0
    local maxBags = NUM_BAG_SLOTS or 4

    for bag = 0, maxBags do
        local numSlots = GetNumSlots(bag) or 0
        for slot = 1, numSlots do
            local info = GetItemInfoBySlot(bag, slot)
            -- Support both modern table return (C_Container) and Classic multi-return
            if type(info) == "table" then
                if info.quality == Enum.ItemQuality.Poor and not info.hasNoValue and info.hyperlink then
                    local itemSellPrice = select(11, FetchItemInfo(info.hyperlink))
                    if itemSellPrice and itemSellPrice > 0 then
                        totalEarned = totalEarned + (itemSellPrice * (info.stackCount or 1))
                        UseBagItem(bag, slot)
                    end
                end
            elseif info then
                local _, count, _, quality, _, _, link = GetItemInfoBySlot(bag, slot)
                if quality == 0 and link then
                    local itemSellPrice = select(11, FetchItemInfo(link))
                    if itemSellPrice and itemSellPrice > 0 then
                        totalEarned = totalEarned + (itemSellPrice * (count or 1))
                        UseBagItem(bag, slot)
                    end
                end
            end
        end
    end

    if totalEarned > 0 and self.db.profile.printSummary then
        KarQoL:Print("Sold junk for " .. FormatMoney(totalEarned))
    end
end