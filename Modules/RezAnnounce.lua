local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local RezAnnounce = KarQoL:NewModule("RezAnnounce", "AceEvent-3.0")

local REZ_SPELLS = {
    ["Resurrection"] = true,       -- Priest
    ["Redemption"] = true,         -- Paladin
    ["Ancestral Spirit"] = true,   -- Shaman
    ["Rebirth"] = true,            -- Druid (Combat Rez)
    ["Revive"] = true,             -- Druid
}

local defaults = {
    profile = {
        enabled = false,
        useRandomList = true,
        singleMessage = "Resurrecting %t!",
        randomMessages = {
            "Resurrecting %t!",
            "Get back up %t, the floor isn't that comfortable!",
            "Casting %s on %t — try not to stand in that next time!",
            "Bringing %t back from the dead!",
        },
        announceInParty = false,
        announceInRaid = false,
        announceSolo = false,
        useWhisper = false,
        whisperMessage = "Incoming %s!",
    },
}

function RezAnnounce:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("RezAnnounce", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.lastCastTime = 0
    self.lastCastTarget = nil

    KarQoL:RegisterModuleOptions("RezAnnounce", {
        type = "group",
        name = "Rez Announce",
        desc = "Announces resurrection casts in group chat or whispers using a custom or random quote.",
        category = "utilities",
        order = 50,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Rez Announcements",
                desc = "Announce in chat when you cast a resurrection spell on someone.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            channelsHeader = {
                type = "header",
                name = "Where to Announce",
                order = 2,
            },
            announceInParty = {
                type = "toggle",
                name = "Announce in Party",
                desc = "Send announcement to /party when in a 5-player group.",
                order = 3,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.announceInParty end,
                set = function(_, val) self.db.profile.announceInParty = val end,
            },
            announceInRaid = {
                type = "toggle",
                name = "Announce in Raid",
                desc = "Send announcement to /raid when in a raid group.",
                order = 4,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.announceInRaid end,
                set = function(_, val) self.db.profile.announceInRaid = val end,
            },
            announceSolo = {
                type = "toggle",
                name = "Announce in /say When Solo",
                desc = "Send announcement to /say if you resurrect someone outside a group.",
                order = 5,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.announceSolo end,
                set = function(_, val) self.db.profile.announceSolo = val end,
            },
            msgHeader = {
                type = "header",
                name = "Announcement Messages",
                order = 6,
            },
            useRandomList = {
                type = "toggle",
                name = "Pick Randomly From Message List",
                desc = "When enabled, picks a random line from your message list below. When disabled, uses the single message box.",
                order = 7,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.useRandomList end,
                set = function(_, val) self.db.profile.useRandomList = val end,
            },
            singleMessage = {
                type = "input",
                name = "Single Announcement Message",
                desc = "Used when Random Message List is unchecked. Supports %t (target) and %s (spell).",
                order = 8,
                width = "full",
                disabled = function() return not self.db.profile.enabled or self.db.profile.useRandomList end,
                get = function() return self.db.profile.singleMessage end,
                set = function(_, val) self.db.profile.singleMessage = val end,
            },
            randomMessages = {
                type = "input",
                name = "Random Message List (One per line)",
                desc = "Enter one message per line. A random line will be chosen each time you rez someone. Supports %t (target) and %s (spell).",
                multiline = 8,
                width = "full",
                order = 9,
                disabled = function() return not self.db.profile.enabled or not self.db.profile.useRandomList end,
                get = function()
                    return table.concat(self.db.profile.randomMessages, "\n")
                end,
                set = function(_, val)
                    local list = {}
                    for line in val:gmatch("[^\r\n]+") do
                        local trimmed = line:trim()
                        if trimmed ~= "" then
                            table.insert(list, trimmed)
                        end
                    end
                    if #list == 0 then
                        table.insert(list, "Resurrecting %t!")
                    end
                    self.db.profile.randomMessages = list
                end,
            },
            whisperHeader = {
                type = "header",
                name = "Target Whisper",
                order = 10,
            },
            useWhisper = {
                type = "toggle",
                name = "Also Whisper Target",
                desc = "Send a private whisper to the player you are resurrecting.",
                order = 11,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.useWhisper end,
                set = function(_, val) self.db.profile.useWhisper = val end,
            },
            whisperMessage = {
                type = "input",
                name = "Whisper Message",
                desc = "Supports %t (target) and %s (spell).",
                order = 12,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.useWhisper) end,
                get = function() return self.db.profile.whisperMessage end,
                set = function(_, val) self.db.profile.whisperMessage = val end,
            },
        },
    })
end

function RezAnnounce:OnEnable()
    self:RegisterEvent("UNIT_SPELLCAST_SENT")
end

function RezAnnounce:OnDisable()
    self:UnregisterAllEvents()
end

function RezAnnounce:PickTemplate()
    if self.db.profile.useRandomList then
        local list = self.db.profile.randomMessages
        if list and #list > 0 then
            -- Avoid repeating the exact same line twice in a row if there are multiple options
            local idx = math.random(1, #list)
            if #list > 1 and idx == self.lastMsgIndex then
                idx = (idx % #list) + 1
            end
            self.lastMsgIndex = idx
            return list[idx]
        end
    end
    return self.db.profile.singleMessage or "Resurrecting %t!"
end

function RezAnnounce:FormatMessage(template, targetName, spellName)
    local msg = template:gsub("%%t", targetName)
    msg = msg:gsub("%%s", spellName)
    return msg
end

function RezAnnounce:UNIT_SPELLCAST_SENT(event, unit, target, castGUID, spellID)
    if unit ~= "player" then return end

    local spellName = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or GetSpellInfo(spellID)
    if not spellName or not REZ_SPELLS[spellName] then return end

    local targetName = (target and target ~= "" and target) or UnitName("target") or "someone"
    targetName = targetName:match("^([^%-]+)") or targetName

    -- Anti-spam guard: ignore duplicate triggers on the same target within 2 seconds
    local now = GetTime()
    if targetName == self.lastCastTarget and (now - self.lastCastTime) < 2 then
        return
    end
    self.lastCastTime = now
    self.lastCastTarget = targetName

    local template = self:PickTemplate()
    local formatted = self:FormatMessage(template, targetName, spellName)

    local inRaid = IsInRaid()
    local inParty = IsInGroup() and not inRaid

    if inRaid and self.db.profile.announceInRaid then
        SendChatMessage(formatted, "RAID")
    elseif inParty and self.db.profile.announceInParty then
        SendChatMessage(formatted, "PARTY")
    elseif not IsInGroup() and self.db.profile.announceSolo then
        SendChatMessage(formatted, "SAY")
    end

    if self.db.profile.useWhisper and targetName ~= "someone" and targetName ~= UnitName("player") then
        local whisperText = self:FormatMessage(self.db.profile.whisperMessage, targetName, spellName)
        SendChatMessage(whisperText, "WHISPER", nil, target)
    end
end
