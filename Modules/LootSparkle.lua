local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL", true) or LibStub("AceAddon-3.0"):GetAddon("KarUtils")
local LootSparkle = KarQoL:NewModule("LootSparkle", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        corpseSparkleOutline = false,
        floatingLootIcons = false,
        boostParticleDensity = false,
    },
}

function LootSparkle:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("LootSparkle", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.savedCVars = {}

    KarQoL:RegisterModuleOptions("LootSparkle", {
        type = "group",
        name = "Loot Sparkle",
        desc = "Enhances 3D world outlines, sparkles, and floating icons on lootable corpses.",
        category = "loot",
        order = 35,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable World Loot Sparkle",
                desc = "Master toggle for 3D world corpse/chest sparkles and outlines.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then
                        self:Enable()
                    else
                        self:Disable()
                    end
                end,
            },
            corpseSparkleOutline = {
                type = "toggle",
                name = "3D Corpse & Chest Sparkle / Glow Outline",
                desc = "Forces High Outline Mode (Outline=3, graphicsOutlineMode=2) so lootable corpses, chests, and quest items sparkle and glow brightly in the world.",
                order = 2,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.corpseSparkleOutline end,
                set = function(_, val)
                    self.db.profile.corpseSparkleOutline = val
                    self:ApplyWorldCVars()
                end,
            },
            floatingLootIcons = {
                type = "toggle",
                name = "Floating Sparkle Icons Above Nearby Loot",
                desc = "Automatically highlights nearby lootable corpses and objects in 3D space with floating interact icons as you approach them (SoftTargetInteract=3).",
                order = 3,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.floatingLootIcons end,
                set = function(_, val)
                    self.db.profile.floatingLootIcons = val
                    self:ApplyWorldCVars()
                end,
            },
            boostParticleDensity = {
                type = "toggle",
                name = "Ensure Full Sparkle Particle Density",
                desc = "Sets particleDensity to High (80) so Blizzard's built-in 3D loot sparkle particles never get culled by low graphics settings.",
                order = 4,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.boostParticleDensity end,
                set = function(_, val)
                    self.db.profile.boostParticleDensity = val
                    self:ApplyWorldCVars()
                end,
            },
        },
    })
end

function LootSparkle:OnEnable()
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "ApplyWorldCVars")
    self:ApplyWorldCVars()
end

function LootSparkle:OnDisable()
    self:UnregisterAllEvents()
    self:RestoreWorldCVars()
end

function LootSparkle:SetSafeCVar(name, value)
    if not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return end
    if self.savedCVars[name] == nil then
        local current = C_CVar.GetCVar(name)
        if current ~= nil then
            self.savedCVars[name] = current
        end
    end
    pcall(C_CVar.SetCVar, name, tostring(value))
end

function LootSparkle:RestoreSingleCVar(name)
    if self.savedCVars[name] ~= nil and C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, name, self.savedCVars[name])
        self.savedCVars[name] = nil
    end
end

function LootSparkle:RestoreWorldCVars()
    for name in pairs(self.savedCVars) do
        self:RestoreSingleCVar(name)
    end
end

function LootSparkle:ApplyWorldCVars()
    if not self.db.profile.enabled then
        self:RestoreWorldCVars()
        return
    end

    if self.db.profile.corpseSparkleOutline then
        self:SetSafeCVar("Outline", "3")
        self:SetSafeCVar("graphicsOutlineMode", "2")
    else
        self:RestoreSingleCVar("Outline")
        self:RestoreSingleCVar("graphicsOutlineMode")
    end

    if self.db.profile.floatingLootIcons then
        self:SetSafeCVar("SoftTargetInteract", "3")
        self:SetSafeCVar("SoftTargetInteractRange", "45")
        self:SetSafeCVar("SoftTargetIconInteract", "1")
        self:SetSafeCVar("SoftTargetIconGameObject", "1")
    else
        self:RestoreSingleCVar("SoftTargetInteract")
        self:RestoreSingleCVar("SoftTargetInteractRange")
        self:RestoreSingleCVar("SoftTargetIconInteract")
        self:RestoreSingleCVar("SoftTargetIconGameObject")
    end

    if self.db.profile.boostParticleDensity then
        self:SetSafeCVar("particleDensity", "80")
    else
        self:RestoreSingleCVar("particleDensity")
    end
end