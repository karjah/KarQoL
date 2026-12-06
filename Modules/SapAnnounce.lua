local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local SapAnnounce = KarQoL:NewModule("SapAnnounce", "AceEvent-3.0")

local SAP_SPELL_IDS = { 6770, 2070, 11297 }
local SAP_SPELL_LOOKUP = {
    [6770] = true,  -- Sap (Rank 1)
    [2070] = true,  -- Sap (Rank 2)
    [11297] = true, -- Sap (Rank 3)
}

local defaults = {
    profile = {
        enabled = false,
        message = "Sapped!",
        includeRogueName = false,
        channel = "SAY",
        inOpenWorld = false,
        inBattlegrounds = false,
        inArenas = false,
        inDungeonsRaids = false,
    },
}

local function IsSecret(val)
    return issecretvalue and issecretvalue(val)
end

function SapAnnounce:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("SapAnnounce", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.lastSapTime = 0

    KarQoL:RegisterModuleOptions("SapAnnounce", {
        type = "group",
        name = "Sap Announce",
        desc = "Announces in chat whenever your character gets Sapped by a Rogue.",
        order = 60,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Sap Announcements",
                desc = "Announce in chat whenever you get Sapped by a Rogue.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            msgHeader = {
                type = "header",
                name = "Message & Channel",
                order = 2,
            },
            message = {
                type = "input",
                name = "Announcement Message",
                desc = "Text to send when Sapped. Use %r to insert the Rogue's name if known.",
                order = 3,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.message end,
                set = function(_, val) self.db.profile.message = val end,
            },
            includeRogueName = {
                type = "toggle",
                name = "Append Rogue's Name (if detected)",
                desc = "Appends '(by RogueName)' when the aura source unit is visible.",
                order = 4,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.includeRogueName end,
                set = function(_, val) self.db.profile.includeRogueName = val end,
            },
            channel = {
                type = "select",
                name = "Output Channel",
                desc = "Choose which chat channel to send the Sap alert to. (Note: Blizzard blocks automated /say and /yell inside Battlegrounds/Instances, so those automatically fall back to /instance chat inside BGs).",
                order = 5,
                width = 2,
                disabled = function() return not self.db.profile.enabled end,
                values = {
                    SAY = "/say (Auto-routes to /instance inside BGs)",
                    YELL = "/yell (Auto-routes to /instance inside BGs)",
                    AUTO_GROUP = "Auto Group (/instance in BG, /raid in Raid, /party in Party)",
                    PARTY = "/party",
                    RAID = "/raid",
                    INSTANCE_CHAT = "/instance (Battleground / Instance chat)",
                    SELF = "Self Only (Local chat window)",
                },
                get = function() return self.db.profile.channel end,
                set = function(_, val) self.db.profile.channel = val end,
            },
            zonesHeader = {
                type = "header",
                name = "Where to Announce",
                order = 6,
            },
            inOpenWorld = {
                type = "toggle",
                name = "Open World",
                desc = "Announce when Sapped outdoors (not inside an instance).",
                order = 7,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.inOpenWorld end,
                set = function(_, val) self.db.profile.inOpenWorld = val end,
            },
            inBattlegrounds = {
                type = "toggle",
                name = "Battlegrounds",
                desc = "Announce when Sapped inside Battlegrounds (WSG, AB, AV, etc.).",
                order = 8,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.inBattlegrounds end,
                set = function(_, val) self.db.profile.inBattlegrounds = val end,
            },
            inArenas = {
                type = "toggle",
                name = "Arenas",
                desc = "Announce when Sapped inside an Arena match.",
                order = 9,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.inArenas end,
                set = function(_, val) self.db.profile.inArenas = val end,
            },
            inDungeonsRaids = {
                type = "toggle",
                name = "Dungeons & Raids",
                desc = "Announce when Sapped inside PvE dungeons or raids.",
                order = 10,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.inDungeonsRaids end,
                set = function(_, val) self.db.profile.inDungeonsRaids = val end,
            },
        },
    })
end

function SapAnnounce:OnEnable()
    self.isCurrentlySapped = false
    self:RegisterEvent("LOSS_OF_CONTROL_ADDED")
    self:RegisterEvent("LOSS_OF_CONTROL_UPDATE")
    self:RegisterEvent("UNIT_AURA")
end

function SapAnnounce:OnDisable()
    self:UnregisterAllEvents()
    self.isCurrentlySapped = false
end

function SapAnnounce:IsAllowedInCurrentZone()
    local inInstance, instanceType = IsInInstance()

    if not inInstance or instanceType == "none" then
        return self.db.profile.inOpenWorld
    elseif instanceType == "pvp" then
        return self.db.profile.inBattlegrounds
    elseif instanceType == "arena" then
        return self.db.profile.inArenas
    elseif instanceType == "party" or instanceType == "raid" then
        return self.db.profile.inDungeonsRaids
    end

    return false
end

function SapAnnounce:SendAlert(text)
    local channel = self.db.profile.channel
    local inInstance = IsInInstance()

    if channel == "SELF" then
        KarQoL:Print("|cffff5555" .. text .. "|r")
        return
    end

    -- Blizzard blocks automated SAY/YELL inside instances/BGs without a keypress; route to group/instance chat
    if inInstance and (channel == "SAY" or channel == "YELL") then
        channel = "AUTO_GROUP"
    end

    if channel == "AUTO_GROUP" then
        if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
            SendChatMessage(text, "INSTANCE_CHAT")
        elseif IsInRaid() then
            SendChatMessage(text, "RAID")
        elseif IsInGroup() then
            SendChatMessage(text, "PARTY")
        else
            KarQoL:Print("|cffff5555" .. text .. "|r")
        end
        return
    end

    if channel == "PARTY" and not IsInGroup() then
        SendChatMessage(text, "SAY")
    elseif channel == "RAID" and not IsInRaid() then
        SendChatMessage(text, IsInGroup() and "PARTY" or "SAY")
    elseif channel == "INSTANCE_CHAT" and not IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        SendChatMessage(text, IsInGroup() and "PARTY" or "SAY")
    else
        SendChatMessage(text, channel)
    end
end

function SapAnnounce:TriggerSapAlert(rogueName)
    if not self:IsAllowedInCurrentZone() then return end

    -- Lock until Sap ends so it only ever announces ONCE per Sap
    if self.isCurrentlySapped then
        return
    end
    self.isCurrentlySapped = true

    local cleanRogue = (rogueName and rogueName ~= "" and rogueName) or "Unknown Rogue"
    local text = (self.db.profile.message or "Sapped!"):gsub("%%r", cleanRogue)

    if self.db.profile.includeRogueName and rogueName and rogueName ~= "" and not self.db.profile.message:find("%%r") then
        text = text .. " (by " .. cleanRogue .. ")"
    end

    self:SendAlert(text)
end

function SapAnnounce:LOSS_OF_CONTROL_UPDATE()
    -- Reset the lock only after all Loss of Control effects have completely ended
    if C_LossOfControl and C_LossOfControl.GetActiveLossOfControlDataCount then
        if C_LossOfControl.GetActiveLossOfControlDataCount() == 0 then
            self.isCurrentlySapped = false
        end
    end
end

function SapAnnounce:LOSS_OF_CONTROL_ADDED(event, eventIndex)
    if self.isCurrentlySapped or not self:IsAllowedInCurrentZone() then return end
    if not (C_LossOfControl and C_LossOfControl.GetActiveLossOfControlData) then return end

    local ok, data = pcall(C_LossOfControl.GetActiveLossOfControlData, eventIndex)
    if not ok or not data then return end

    if IsSecret(data) or IsSecret(data.spellID) or IsSecret(data.displayText) then
        if not UnitAffectingCombat("player") then
            self:TriggerSapAlert(nil)
        end
        return
    end

    if (data.spellID and SAP_SPELL_LOOKUP[data.spellID]) or data.displayText == "Sap" or data.displayText == "Sapped" then
        self:TriggerSapAlert(nil)
    end
end

function SapAnnounce:UNIT_AURA(event, unit)
    if unit ~= "player" or not C_UnitAuras then return end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return end

    if C_UnitAuras.GetPlayerAuraBySpellID then
        for _, spellID in ipairs(SAP_SPELL_IDS) do
            local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
            if ok and aura and not IsSecret(aura) then
                local sourceUnit = not IsSecret(aura.sourceUnit) and aura.sourceUnit or nil
                local rawName = sourceUnit and UnitName(sourceUnit)
                if IsSecret(rawName) then rawName = nil end
                local rogueName = rawName and rawName:match("^([^%-]+)")
                self:TriggerSapAlert(rogueName)
                return
            end
        end
    end

    -- Clear lock if Sap aura is no longer on player
    self.isCurrentlySapped = false
end