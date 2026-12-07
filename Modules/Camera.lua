local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL", true) or LibStub("AceAddon-3.0"):GetAddon("KarUtils")
local Camera = KarQoL:NewModule("Camera", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        maxZoomFactor = 2.6,
    },
}

function Camera:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("Camera", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.savedZoomFactor = nil

    KarQoL:RegisterModuleOptions("Camera", {
        type = "group",
        name = "Camera",
        desc = "Increases the maximum camera zoom distance beyond Blizzard's default interface slider.",
        category = "interface",
        order = 45,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Max Camera Zoom",
                desc = "Overrides cameraDistanceMaxZoomFactor so you can zoom out much farther.",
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
            maxZoomFactor = {
                type = "range",
                name = "Max Zoom Multiplier",
                desc = "Blizzard's default UI caps at 1.9. Set up to 2.6 (or 3.34) for maximum field of view.",
                min = 1.9,
                max = 3.4,
                step = 0.1,
                order = 2,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.maxZoomFactor end,
                set = function(_, val)
                    self.db.profile.maxZoomFactor = val
                    self:ApplyCameraCVar()
                end,
            },
        },
    })
end

function Camera:OnEnable()
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "ApplyCameraCVar")
    self:ApplyCameraCVar()
end

function Camera:OnDisable()
    self:UnregisterAllEvents()
    if self.savedZoomFactor ~= nil and C_CVar and C_CVar.SetCVar then
        pcall(C_CVar.SetCVar, "cameraDistanceMaxZoomFactor", self.savedZoomFactor)
        self.savedZoomFactor = nil
    end
end

function Camera:ApplyCameraCVar()
    if not (self.db.profile.enabled and C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return end

    if self.savedZoomFactor == nil then
        self.savedZoomFactor = C_CVar.GetCVar("cameraDistanceMaxZoomFactor")
    end

    pcall(C_CVar.SetCVar, "cameraDistanceMaxZoomFactor", tostring(self.db.profile.maxZoomFactor or 2.6))
end
