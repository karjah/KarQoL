local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local ClearRaidMark = KarQoL:NewModule("ClearRaidMark", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        clearSolo = true,
        clearInParty = true,
        clearInRaid = false,
        onlyOutOfCombat = false,
        notifyChat = false,
    },
}

function ClearRaidMark:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("ClearRaidMark", defaults)
    self:SetEnabledState(self.db.profile.enabled)

    KarQoL:RegisterModuleOptions("ClearRaidMark", {
        type = "group",
        name = "Clear Raid Mark",
        order = 40,
        args = {
            enabled = {
                type = "toggle",
                name = "Auto-Remove Raid Marks",
                desc = "Automatically clear any raid target marker placed on your character.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then
                        self:Enable()
                        self:CheckAndClearMark()
                    else
                        self:Disable()
                    end
                end,
            },
            groupHeader = {
                type = "header",
                name = "Group Contexts",
                order = 2,
            },
            clearSolo = {
                type = "toggle",
                name = "Clear When Solo",
                desc = "Remove raid marks placed on you while not in a group.",
                order = 3,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.clearSolo end,
                set = function(_, val)
                    self.db.profile.clearSolo = val
                    self:CheckAndClearMark()
                end,
            },
            clearInParty = {
                type = "toggle",
                name = "Clear in Party",
                desc = "Remove raid marks placed on you while in a 5-player party.",
                order = 4,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.clearInParty end,
                set = function(_, val)
                    self.db.profile.clearInParty = val
                    self:CheckAndClearMark()
                end,
            },
            clearInRaid = {
                type = "toggle",
                name = "Clear in Raid",
                desc = "Remove raid marks placed on you while in a raid group (requires Lead/Assist).",
                order = 5,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.clearInRaid end,
                set = function(_, val)
                    self.db.profile.clearInRaid = val
                    self:CheckAndClearMark()
                end,
            },
            behaviorHeader = {
                type = "header",
                name = "Behavior",
                order = 6,
            },
            onlyOutOfCombat = {
                type = "toggle",
                name = "Only Out of Combat",
                desc = "Keep raid marks during combat and remove them once combat ends.",
                order = 7,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.onlyOutOfCombat end,
                set = function(_, val)
                    self.db.profile.onlyOutOfCombat = val
                    self:CheckAndClearMark()
                end,
            },
            notifyChat = {
                type = "toggle",
                name = "Print Chat Notification",
                desc = "Print a message in chat whenever a raid mark is removed from you.",
                order = 8,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.notifyChat end,
                set = function(_, val) self.db.profile.notifyChat = val end,
            },
        },
    })
end

function ClearRaidMark:OnEnable()
    self:RegisterEvent("RAID_TARGET_UPDATE", "CheckAndClearMark")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "CheckAndClearMark")
    self:RegisterEvent("GROUP_ROSTER_UPDATE", "CheckAndClearMark")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "CheckAndClearMark")
    self:CheckAndClearMark()
end

function ClearRaidMark:OnDisable()
    self:UnregisterAllEvents()
end

function ClearRaidMark:CheckAndClearMark()
    if self.db.profile.onlyOutOfCombat and InCombatLockdown() then
        return
    end

    local inRaid = IsInRaid()
    local inParty = IsInGroup() and not inRaid
    local isSolo = not IsInGroup()

    if isSolo and not self.db.profile.clearSolo then
        return
    elseif inParty and not self.db.profile.clearInParty then
        return
    elseif inRaid and not self.db.profile.clearInRaid then
        return
    end

    local canModify = isSolo
        or inParty
        or UnitIsGroupLeader("player")
        or UnitIsGroupAssistant("player")

    if not canModify then
        return
    end

    -- Prevent infinite loop when our own SetRaidTarget("player", 0) fires RAID_TARGET_UPDATE
    local now = GetTime()
    if self.lastClearTime and (now - self.lastClearTime) < 0.25 then
        return
    end
    self.lastClearTime = now

    -- Defer by 1 frame (0s) so we execute cleanly outside Blizzard's unit-menu taint chain
    C_Timer.After(0, function()
        if not self:IsEnabled() then return end
        if self.db.profile.onlyOutOfCombat and InCombatLockdown() then return end
        SetRaidTarget("player", 0)
    end)
end