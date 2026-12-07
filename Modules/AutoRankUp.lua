local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local AutoRankUp = KarQoL:NewModule("AutoRankUp", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        printSummary = true,
        scanOnLogin = true,
    },
}

function AutoRankUp:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("AutoRankUp", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.pendingScan = false

    KarQoL:RegisterModuleOptions("AutoRankUp", {
        type = "group",
        name = "Auto Rank-Up Bars",
        desc = "Automatically replaces lower-rank spells on your action bars when you learn a higher rank.",
        category = "automation",
        order = 80,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Auto Spell Rank-Up",
                desc = "Automatically replace lower-rank spells on your action bars with the highest learned rank when you train or learn a new spell.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then
                        self:Enable()
                        self:QueueBarUpdate()
                    else
                        self:Disable()
                    end
                end,
            },
            printSummary = {
                type = "toggle",
                name = "Print Upgraded Spells in Chat",
                desc = "Show a chat message listing which action bar spells were upgraded.",
                order = 2,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.printSummary end,
                set = function(_, val) self.db.profile.printSummary = val end,
            },
            scanOnLogin = {
                type = "toggle",
                name = "Check Bars on Login / Reload",
                desc = "Scan action bars for outdated spell ranks when entering the world.",
                order = 3,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.scanOnLogin end,
                set = function(_, val) self.db.profile.scanOnLogin = val end,
            },
            manualScan = {
                type = "execute",
                name = "Upgrade Action Bars Now",
                desc = "Immediately scan all action bar slots and upgrade any lower-rank spells.",
                order = 4,
                disabled = function() return not self.db.profile.enabled end,
                func = function()
                    self:UpgradeActionBars(true)
                end,
            },
        },
    })
end

function AutoRankUp:OnEnable()
    self:RegisterEvent("SPELLS_CHANGED", "QueueBarUpdate")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnCombatEnd")

    if self.db.profile.scanOnLogin then
        C_Timer.After(2, function()
            if self:IsEnabled() then
                self:UpgradeActionBars(false)
            end
        end)
    end
end

function AutoRankUp:OnDisable()
    self:UnregisterAllEvents()
    self.pendingScan = false
end

function AutoRankUp:OnCombatEnd()
    if self.pendingScan then
        self.pendingScan = false
        self:UpgradeActionBars(false)
    end
end

function AutoRankUp:QueueBarUpdate()
    if not self.db.profile.enabled then return end
    if InCombatLockdown() then
        self.pendingScan = true
        return
    end

    -- Slight debounce so buying 5 ranks at a trainer only runs one clean pass
    if self.debounceTimer then
        self.debounceTimer:Cancel()
    end
    self.debounceTimer = C_Timer.NewTimer(0.4, function()
        self.debounceTimer = nil
        if self:IsEnabled() then
            self:UpgradeActionBars(false)
        end
    end)
end

-- Builds a map of [SpellName] = highestLearnedSpellID from the player's spellbook
function AutoRankUp:BuildHighestRankMap()
    local highestByName = {}

    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        local numLines = C_SpellBook.GetNumSpellBookSkillLines()
        for line = 1, numLines do
            local lineInfo = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if lineInfo and not lineInfo.offSpecID then
                local offset = lineInfo.itemIndexOffset
                local numSlots = lineInfo.numSpellBookItems
                for slot = offset + 1, offset + numSlots do
                    local itemInfo = C_SpellBook.GetSpellBookItemInfo(slot, Enum.SpellBookSpellBank.Player)
                    if itemInfo and itemInfo.itemType == Enum.SpellBookItemType.Spell and not itemInfo.isPassive and itemInfo.spellID then
                        local name = C_Spell.GetSpellName(itemInfo.spellID)
                        if name then
                            -- Spellbook lists higher ranks later in the tab; store the latest/highest learned ID
                            highestByName[name] = itemInfo.spellID
                        end
                    end
                end
            end
        end
    else
        -- Fallback for Classic spellbook tab API
        local numTabs = GetNumSpellTabs()
        for tab = 1, numTabs do
            local _, _, offset, numSlots = GetSpellTabInfo(tab)
            for slot = offset + 1, offset + numSlots do
                local skillType, spellID = GetSpellBookItemInfo(slot, BOOKTYPE_SPELL)
                if skillType == "SPELL" and spellID and not IsPassiveSpell(spellID) then
                    local name = GetSpellInfo(spellID)
                    if name then
                        highestByName[name] = spellID
                    end
                end
            end
        end
    end

    return highestByName
end

function AutoRankUp:UpgradeActionBars(manualTrigger)
    if InCombatLockdown() then
        self.pendingScan = true
        if manualTrigger then
            KarQoL:Print("In combat — action bars will upgrade as soon as combat ends.")
        end
        return
    end

    local highestByName = self:BuildHighestRankMap()
    local upgradedNames = {}
    local upgradedCount = 0

    -- Scan all 120 standard action bar slots (bars 1-10, including stances/forms/stealth bars)
    for slot = 1, 120 do
        local actionType, id = GetActionInfo(slot)
        if actionType == "spell" and id then
            local spellName = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or GetSpellInfo(id)
            local bestSpellID = spellName and highestByName[spellName]

            if bestSpellID and bestSpellID ~= id then
                ClearCursor()
                if C_Spell and C_Spell.PickupSpell then
                    C_Spell.PickupSpell(bestSpellID)
                else
                    PickupSpell(bestSpellID)
                end

                if GetCursorInfo() == "spell" then
                    PlaceAction(slot)
                    ClearCursor()
                    upgradedCount = upgradedCount + 1
                    if not upgradedNames[spellName] then
                        upgradedNames[spellName] = true
                    end
                end
            end
        end
    end

    if upgradedCount > 0 and self.db.profile.printSummary then
        local namesList = {}
        for name in pairs(upgradedNames) do
            table.insert(namesList, name)
        end
        table.sort(namesList)
        KarQoL:Printf("Upgraded %d action bar slot(s): |cff00ff00%s|r", upgradedCount, table.concat(namesList, ", "))
    elseif manualTrigger then
        KarQoL:Print("All action bar spells are already at their highest learned rank.")
    end
end
