local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")

local COMM_PREFIX = "KarQoLVer"

local function ParseVersion(verStr)
    if not verStr then return 0 end
    local major, minor, patch = verStr:match("^(%d+)%.(%d+)%.(%d+)")
    if major then
        return (tonumber(major) * 1000000) + (tonumber(minor) * 1000) + tonumber(patch)
    end
    return 0
end

function KarQoL:InitVersionCheck()
    self.notifiedUpdate = false
    self.highestSeenVersion = self.version

    self:RegisterComm(COMM_PREFIX, "OnVersionCommReceived")
    self:RegisterEvent("GROUP_ROSTER_UPDATE", "BroadcastVersion")
    self:RegisterEvent("GUILD_ROSTER_UPDATE", "BroadcastVersion")

    C_Timer.After(3, function()
        self:BroadcastVersion()
    end)
end

function KarQoL:BroadcastVersion()
    if not (self.db and self.db.profile.checkUpdates) then return end
    local ver = tostring(self.version)

    self:SendCommMessage(COMM_PREFIX, ver, "YELL")

    if IsInGuild() then
        self:SendCommMessage(COMM_PREFIX, ver, "GUILD")
    end

    if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        self:SendCommMessage(COMM_PREFIX, ver, "INSTANCE_CHAT")
    elseif IsInRaid() then
        self:SendCommMessage(COMM_PREFIX, ver, "RAID")
    elseif IsInGroup() then
        self:SendCommMessage(COMM_PREFIX, ver, "PARTY")
    end
end

function KarQoL:OnVersionCommReceived(prefix, message, distribution, sender)
    if prefix ~= COMM_PREFIX or not (self.db and self.db.profile.checkUpdates) then return end

    local remoteScore = ParseVersion(message)
    local localScore = ParseVersion(self.highestSeenVersion)

    if remoteScore > localScore then
        self.highestSeenVersion = message
        if not self.notifiedUpdate then
            self.notifiedUpdate = true
            local msg = string.format(
                "|cff33ff99[%s]|r A newer version (|cff00ff00v%s|r) is available! You are running |cffffff00v%s|r. Please update on CurseForge.",
                self.name or "KarQoL",
                tostring(message):gsub("^[vV]", ""),
                tostring(self.version):gsub("^[vV]", "")
            )
            if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
                DEFAULT_CHAT_FRAME:AddMessage(msg)
            else
                print(msg)
            end
        end
    elseif remoteScore < localScore then
        self:SendCommMessage(COMM_PREFIX, tostring(self.version), "WHISPER", sender)
    end
end