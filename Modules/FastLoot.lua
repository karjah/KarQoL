local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local FastLoot = KarQoL:NewModule("FastLoot", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        shiftOverride = true,
    },
}

function FastLoot:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("FastLoot", defaults)
    self:SetEnabledState(self.db.profile.enabled)

    KarQoL:RegisterModuleOptions("FastLoot", {
        type = "group",
        name = "Fast Loot",
        desc = "Removes the loot window delay so items are scooped up instantaneously.",
        category = "loot",
        order = 30,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Fast Loot",
                desc = "Instantly loot all items without waiting for the loot frame animation.",
                order = 1,
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            shiftOverride = {
                type = "toggle",
                name = "Hold Shift to Pause",
                desc = "Skip instant looting while holding Shift so you can manually choose items.",
                order = 2,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.shiftOverride end,
                set = function(_, val) self.db.profile.shiftOverride = val end,
            },
        },
    })
end

function FastLoot:OnEnable()
    self:RegisterEvent("LOOT_READY")
end

function FastLoot:OnDisable()
    self:UnregisterAllEvents()
end

function FastLoot:LOOT_READY(event, autoLoot)
    if self.db.profile.shiftOverride and IsShiftKeyDown() then
        return
    end

    -- Loot only if Blizzard's auto-loot setting or the auto-loot modifier is active
    local autoLootEnabled = (GetCVarBool and GetCVarBool("autoLootDefault")) or (GetCVar("autoLootDefault") == "1")
    if autoLoot or autoLootEnabled then
        local numItems = GetNumLootItems()
        for slot = numItems, 1, -1 do
            LootSlot(slot)
        end
    end
end
