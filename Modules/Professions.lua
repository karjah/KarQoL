local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL", true) or LibStub("AceAddon-3.0"):GetAddon("KarUtils")
local Professions = KarQoL:NewModule("Professions", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        capReminder = true,
        capSound = "levelUp",
        capToast = true,
        finalCap = 450,
    },
}

function Professions:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("Professions", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.notifiedCaps = {}

    KarQoL:RegisterModuleOptions("Professions", {
        type = "group",
        name = "Professions",
        desc = "Quality-of-life tools and training alerts for primary and secondary professions.",
        category = "utilities",
        order = 60,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Professions Module",
                desc = "Enables profession tracking and training cap alerts.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            capHeader = {
                type = "header",
                name = "Skill-Cap Training Alerts",
                order = 10,
            },
            capReminder = {
                type = "toggle",
                name = "Alert When Profession Hits Current Max",
                desc = "Notifies you when a primary or secondary profession reaches its current rank cap (e.g., 75/75, 150/150, 225/225, 300/300) so you know to visit a trainer.",
                order = 11,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.capReminder end,
                set = function(_, val) self.db.profile.capReminder = val end,
            },
            capSound = {
                type = "select",
                name = "Alert Sound",
                desc = "Sound to play when a profession hits its current skill cap.",
                order = 12,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.capReminder) end,
                values = function() return KarQoL.ToastSoundValues end,
                get = function() return self.db.profile.capSound end,
                set = function(_, val)
                    self.db.profile.capSound = val
                    if KarQoL.PlaySoundAlert then
                        KarQoL:PlaySoundAlert(val)
                    end
                end,
            },
            capToast = {
                type = "toggle",
                name = "Show Toast Popup",
                desc = "Displays a KarQoL toast banner with the profession icon when training is needed.",
                order = 13,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.capReminder) end,
                get = function() return self.db.profile.capToast end,
                set = function(_, val) self.db.profile.capToast = val end,
            },
            finalCap = {
                type = "range",
                name = "Final Expansion Cap (Ignore Above)",
                desc = "Stops alerting once a profession hits this final cap (300 Classic, 375 TBC, 450 Wrath).",
                order = 14,
                min = 300,
                max = 600,
                step = 75,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.capReminder) end,
                get = function() return self.db.profile.finalCap end,
                set = function(_, val) self.db.profile.finalCap = val end,
            },
            testCapAlert = {
                type = "execute",
                name = "Test Profession Cap Alert",
                desc = "Preview the profession training toast and sound.",
                order = 15,
                disabled = function() return not self.db.profile.enabled end,
                func = function()
                    self:FireCapAlert("Alchemy", 150, 150, "Interface\\Icons\\Trade_Alchemy")
                end,
            },
        },
    })
end

function Professions:OnEnable()
    self.notifiedCaps = self.notifiedCaps or {}
    self:RegisterEvent("SKILL_LINES_CHANGED", "OnSkillUpdate")
    self:RegisterEvent("CHAT_MSG_SKILL", "OnSkillUpdate")

    C_Timer.After(2, function()
        if self:IsEnabled() then
            self:CheckProfessionCaps(false)
        end
    end)
end

function Professions:OnDisable()
    self:UnregisterAllEvents()
end

function Professions:FireCapAlert(profName, rank, maxRank, iconPath)
    local msg = string.format("%s (%d/%d) — Visit a trainer!", profName, rank, maxRank)
    if self.db.profile.capToast and KarQoL.ShowToast then
        KarQoL:ShowToast("Profession Training Needed", msg, iconPath or "Interface\\Icons\\Trade_Engineering", self.db.profile.capSound)
    elseif self.db.profile.capSound and self.db.profile.capSound ~= "none" and KarQoL.PlaySoundAlert then
        KarQoL:PlaySoundAlert(self.db.profile.capSound)
    end
end

function Professions:CheckProfessionCaps(shouldAlert)
    if not self.db.profile.capReminder then return end

    local finalCap = self.db.profile.finalCap or 450
    local found = {}

    if GetProfessions and GetProfessionInfo then
        for _, profIndex in ipairs({ GetProfessions() }) do
            if profIndex then
                local name, icon, rank, maxRank = GetProfessionInfo(profIndex)
                if name and rank and maxRank and maxRank > 0 then
                    table.insert(found, { name = name, icon = icon, rank = rank, maxRank = maxRank })
                end
            end
        end
    elseif GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, _, maxRank = GetSkillLineInfo(i)
            if name and not isHeader and rank and maxRank and maxRank >= 75 and (maxRank % 75 == 0) then
                table.insert(found, { name = name, icon = "Interface\\Icons\\Trade_Engineering", rank = rank, maxRank = maxRank })
            end
        end
    end

    self.notifiedCaps = self.notifiedCaps or {}
    for _, p in ipairs(found) do
        local key = p.name .. ":" .. tostring(p.maxRank)
        if p.rank >= p.maxRank and p.maxRank < finalCap then
            if shouldAlert and not self.notifiedCaps[key] then
                self:FireCapAlert(p.name, p.rank, p.maxRank, p.icon)
            end
            self.notifiedCaps[key] = true
        end
    end
end

function Professions:OnSkillUpdate()
    self:CheckProfessionCaps(true)
end
