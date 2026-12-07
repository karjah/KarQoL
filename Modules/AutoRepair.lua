local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local AutoRepair = KarQoL:NewModule("AutoRepair", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        useGuildFunds = true,
        printSummary = true,
    },
}

function AutoRepair:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("AutoRepair", defaults)
    self:SetEnabledState(self.db.profile.enabled)

    KarQoL:RegisterModuleOptions("AutoRepair", {
        type = "group",
        name = "Auto-Repair",
        desc = "Automatically repairs damaged gear at vendors using personal or guild bank funds.",
        category = "loot",
        order = 20,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Auto-Repair",
                desc = "Automatically repair all gear when opening a repair-capable vendor.",
                order = 1,
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            useGuildFunds = {
                type = "toggle",
                name = "Use Guild Bank Funds",
                desc = "Attempt to repair using guild funds first when available.",
                order = 2,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.useGuildFunds end,
                set = function(_, val) self.db.profile.useGuildFunds = val end,
            },
            printSummary = {
                type = "toggle",
                name = "Print Repair Cost",
                desc = "Display repair cost and payment source in chat.",
                order = 3,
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

function AutoRepair:OnEnable()
    self:RegisterEvent("MERCHANT_SHOW")
end

function AutoRepair:OnDisable()
    self:UnregisterAllEvents()
end

function AutoRepair:MERCHANT_SHOW()
    if not CanMerchantRepair() then return end

    local repairCost, canRepair = GetRepairAllCost()
    if not canRepair or repairCost <= 0 then return end

    if self.db.profile.useGuildFunds and CanGuildBankRepair and CanGuildBankRepair() then
        local guildWithdrawLimit = GetGuildBankWithdrawMoney()
        local guildBankMoney = GetGuildBankMoney()
        if guildWithdrawLimit == -1 or guildWithdrawLimit >= repairCost then
            if guildBankMoney >= repairCost then
                RepairAllItems(true)
                if self.db.profile.printSummary then
                    KarQoL:Print("Repaired all items using |cff00ff00Guild Funds|r for " .. FormatMoney(repairCost))
                end
                return
            end
        end
    end

    if GetMoney() >= repairCost then
        RepairAllItems(false)
        if self.db.profile.printSummary then
            KarQoL:Print("Repaired all items for " .. FormatMoney(repairCost))
        end
    elseif self.db.profile.printSummary then
        KarQoL:Print("|cffff4444Not enough gold to repair|r (" .. FormatMoney(repairCost) .. " needed).")
    end
end