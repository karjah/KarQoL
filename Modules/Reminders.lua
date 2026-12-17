local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local Reminders = KarQoL:NewModule("Reminders", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        showBanner = true,
        playSound = true,
        printChat = false,
        hideInCombat = true,
        bannerScale = 1.0,
        bannerPoint = "TOP",
        bannerX = 0,
        bannerY = -140,

        checkAmmo = true,
        ammoThreshold = 200,
        checkTalents = true,
        checkDurability = true,
        durabilityThreshold = 25,

        buffExpired = true,
        buffExpiredSound = "readyCheck",
        buffExpiredToast = true,
        buffMinDuration = 120,
    },
}

local AMMO_WEAPON_SUBTYPES = {
    ["Bows"] = "Arrow",
    ["Crossbows"] = "Arrow",
    ["Guns"] = "Bullet",
}

function Reminders:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("Reminders", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.lastSoundTime = 0
    self.activeAlerts = {}
    self.currentLines = {}
    self.isTesting = false

    self:CreateBannerFrame()

    KarQoL:RegisterModuleOptions("Reminders", {
        type = "group",
        name = "Reminders",
        desc = "Displays a draggable on-screen alert banner for low ammo, unspent talents, or low durability.",
        category = "interface",
        order = 85,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Reminders",
                desc = "Show alerts when ammo is low, talent points are unspent, or gear is damaged.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then
                        self:Enable()
                        self:EvaluateAll(true)
                    else
                        self:Disable()
                    end
                end,
            },
            testBanner = {
                type = "execute",
                name = "Test / Toggle Preview Banner",
                desc = "Show a sample banner so you can see and drag it into position.",
                order = 2,
                disabled = function() return not self.db.profile.enabled end,
                func = function()
                    self.isTesting = not self.isTesting
                    self:EvaluateAll(false)
                end,
            },

            checksHeader = { type = "header", name = "What to Remind About", order = 10 },
            checkAmmo = {
                type = "toggle",
                name = "Low Ammo Warning",
                desc = "Warn when using a Bow, Crossbow, or Gun and total matching arrows/bullets drop below your threshold.",
                order = 11,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.checkAmmo end,
                set = function(_, val)
                    self.db.profile.checkAmmo = val
                    self:EvaluateAll(false)
                end,
            },
            ammoThreshold = {
                type = "range",
                name = "Low Ammo Threshold",
                desc = "Trigger warning when total arrows or bullets drop below this count.",
                min = 20, max = 1000, step = 20,
                order = 12,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.checkAmmo) end,
                get = function() return self.db.profile.ammoThreshold end,
                set = function(_, val)
                    self.db.profile.ammoThreshold = val
                    self:EvaluateAll(false)
                end,
            },
            checkTalents = {
                type = "toggle",
                name = "Unspent Class Talent Points",
                desc = "Warn whenever you have unspent class talent points available.",
                order = 13,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.checkTalents end,
                set = function(_, val)
                    self.db.profile.checkTalents = val
                    self:EvaluateAll(false)
                end,
            },
            checkDurability = {
                type = "toggle",
                name = "Low Gear Durability",
                desc = "Warn when your lowest equipped item drops below your durability threshold.",
                order = 14,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.checkDurability end,
                set = function(_, val)
                    self.db.profile.checkDurability = val
                    self:EvaluateAll(false)
                end,
            },
            durabilityThreshold = {
                type = "range",
                name = "Durability Warning %",
                desc = "Warn when any equipped item falls below this durability percentage.",
                min = 5, max = 75, step = 5,
                order = 15,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.checkDurability) end,
                get = function() return self.db.profile.durabilityThreshold end,
                set = function(_, val)
                    self.db.profile.durabilityThreshold = val
                    self:EvaluateAll(false)
                end,
            },
            displayHeader = { type = "header", name = "Alert Display & Behavior", order = 30 },
            showBanner = {
                type = "toggle",
                name = "Show On-Screen Banner (Draggable)",
                desc = "Displays a clean reminder banner on screen. Drag it with your mouse to reposition.",
                order = 31,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.showBanner end,
                set = function(_, val)
                    self.db.profile.showBanner = val
                    self:EvaluateAll(false)
                end,
            },
            hideInCombat = {
                type = "toggle",
                name = "Hide Banner During Combat",
                desc = "Temporarily hides the reminder banner while in combat.",
                order = 32,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.hideInCombat end,
                set = function(_, val)
                    self.db.profile.hideInCombat = val
                    self:EvaluateAll(false)
                end,
            },
            playSound = {
                type = "toggle",
                name = "Play Alert Sound",
                desc = "Plays a subtle sound when a new reminder appears.",
                order = 33,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.playSound end,
                set = function(_, val) self.db.profile.playSound = val end,
            },
            printChat = {
                type = "toggle",
                name = "Also Print in Chat",
                desc = "Prints reminder warnings into your chat window when triggered.",
                order = 34,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.printChat end,
                set = function(_, val) self.db.profile.printChat = val end,
            },
            bannerScale = {
                type = "range",
                name = "Banner Scale",
                min = 0.7, max = 1.6, step = 0.05,
                order = 35,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.showBanner) end,
                get = function() return self.db.profile.bannerScale end,
                set = function(_, val)
                    self.db.profile.bannerScale = val
                    if self.banner then self.banner:SetScale(val) end
                end,
            },
            resetPos = {
                type = "execute",
                name = "Reset Banner Position",
                order = 36,
                disabled = function() return not self.db.profile.enabled end,
                func = function()
                    self.db.profile.bannerPoint = "TOP"
                    self.db.profile.bannerX = 0
                    self.db.profile.bannerY = -140
                    self:ApplyBannerPosition()
                end,
            },
                        buffHeader = {
                type = "header",
                name = "Buff Expiration Alerts",
                order = 50,
            },
                        buffHeader = {
                type = "header",
                name = "Self-Buff Expiration Alerts",
                order = 50,
            },
            buffExpired = {
                type = "toggle",
                name = "Alert When My Buffs Run Out",
                desc = "Plays a sound and shows a toast popup only when a timed buff cast by you expires.",
                order = 51,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.buffExpired end,
                set = function(_, val)
                    self.db.profile.buffExpired = val
                    if val then self:SnapshotPlayerBuffs(false) end
                end,
            },
            buffExpiredSound = {
                type = "select",
                name = "Buff Expired Sound",
                desc = "Sound to play when one of your buffs fades.",
                order = 52,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.buffExpired) end,
                values = function() return KarQoL.ToastSoundValues end,
                get = function() return self.db.profile.buffExpiredSound end,
                set = function(_, val)
                    self.db.profile.buffExpiredSound = val
                    if KarQoL.PlaySoundAlert then
                        KarQoL:PlaySoundAlert(val)
                    end
                end,
            },
            buffExpiredToast = {
                type = "toggle",
                name = "Show Toast Popup",
                desc = "Displays a KarQoL toast banner with the expired buff icon.",
                order = 53,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.buffExpired) end,
                get = function() return self.db.profile.buffExpiredToast end,
                set = function(_, val) self.db.profile.buffExpiredToast = val end,
            },
            buffMinDuration = {
                type = "range",
                name = "Minimum Buff Duration (Seconds)",
                desc = "Ignores short combat procs (like Clearcasting or trinkets) shorter than this duration.",
                order = 54,
                min = 30,
                max = 1800,
                step = 30,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.buffExpired) end,
                get = function() return self.db.profile.buffMinDuration end,
                set = function(_, val)
                    self.db.profile.buffMinDuration = val
                    self:SnapshotPlayerBuffs(false)
                end,
            },
            testBuffAlert = {
                type = "execute",
                name = "Test Buff Expired Alert",
                desc = "Preview the toast and sound when one of your buffs runs out.",
                order = 55,
                disabled = function() return not self.db.profile.enabled end,
                func = function()
                    self:FireBuffExpired("Arcane Intellect", "Interface\\Icons\\Spell_Holy_MagicalSentry")
                end,
            },
        },
    })
end

function Reminders:CreateBannerFrame()
    local f = CreateFrame("Frame", "KarQoLRemindersBanner", UIParent, "BackdropTemplate")
    f:SetSize(380, 60)
    f:SetFrameStrata("HIGH")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)

    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        f:SetBackdropColor(0.08, 0.08, 0.1, 0.85)
        f:SetBackdropBorderColor(0.9, 0.65, 0.1, 0.9)
    end

    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint()
        Reminders.db.profile.bannerPoint = point
        Reminders.db.profile.bannerX = x
        Reminders.db.profile.bannerY = y
    end)

    local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    text:SetPoint("CENTER", 0, 0)
    text:SetJustifyH("CENTER")
    f.text = text

    f:Hide()
    self.banner = f
    self:ApplyBannerPosition()
end

function Reminders:ApplyBannerPosition()
    if not self.banner then return end
    self.banner:ClearAllPoints()
    self.banner:SetPoint(
        self.db.profile.bannerPoint or "TOP",
        UIParent,
        self.db.profile.bannerPoint or "TOP",
        self.db.profile.bannerX or 0,
        self.db.profile.bannerY or -140
    )
    self.banner:SetScale(self.db.profile.bannerScale or 1.0)
end

function Reminders:OnEnable()
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEventTrigger")
    self:RegisterEvent("BAG_UPDATE_DELAYED", "OnEventTrigger")
    self:RegisterEvent("UNIT_INVENTORY_CHANGED", "OnInventoryChanged")
    self:RegisterEvent("CHARACTER_POINTS_CHANGED", "OnEventTrigger")
    self:RegisterEvent("PLAYER_LEVEL_UP", "OnEventTrigger")
    self:RegisterEvent("PLAYER_TALENT_UPDATE", "OnEventTrigger")
    self:RegisterEvent("UPDATE_INVENTORY_DURABILITY", "OnEventTrigger")
    self:RegisterEvent("PLAYER_REGEN_DISABLED", "UpdateBannerVisibility")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnEventTrigger")
    self.trackedBuffs = {}
    self:RegisterEvent("UNIT_AURA", "OnPlayerAura")
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnZoneSeedBuffs")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "OnZoneSeedBuffs")

    C_Timer.After(2, function()
        if self:IsEnabled() then
            self:EvaluateAll(true)
            self:SnapshotPlayerBuffs(false)
        end
    end)
end

function Reminders:OnDisable()
    self:UnregisterAllEvents()
    self.isTesting = false
    if self.banner then
        self.banner:Hide()
    end
    wipe(self.activeAlerts)
    wipe(self.currentLines)
end

function Reminders:OnInventoryChanged(event, unit)
    if unit == "player" then
        self:EvaluateAll(false)
    end
end

function Reminders:OnEventTrigger()
    self:EvaluateAll(false)
end

function Reminders:GetLowAmmoMessage()
    if not self.db.profile.checkAmmo then return nil end

    local rangedItemID = GetInventoryItemID("player", INVSLOT_RANGED)
    if not rangedItemID then return nil end

    local itemSubType = select(7, C_Item.GetItemInfo(rangedItemID))
    local neededAmmoSubType = itemSubType and AMMO_WEAPON_SUBTYPES[itemSubType]
    if not neededAmmoSubType then return nil end

    local totalAmmo = 0

    local equippedAmmoID = GetInventoryItemID("player", INVSLOT_AMMO)
    if equippedAmmoID then
        local ammoSubType = select(7, C_Item.GetItemInfo(equippedAmmoID))
        if ammoSubType == neededAmmoSubType then
            totalAmmo = totalAmmo + (GetInventoryItemCount("player", INVSLOT_AMMO) or 0)
        end
    end

    for bag = 0, NUM_BAG_SLOTS do
        local numSlots = C_Container.GetContainerNumSlots(bag)
        for slot = 1, numSlots do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                local subType = select(7, C_Item.GetItemInfo(info.itemID))
                if subType == neededAmmoSubType then
                    totalAmmo = totalAmmo + (info.stackCount or 1)
                end
            end
        end
    end

    if totalAmmo < self.db.profile.ammoThreshold then
        if totalAmmo == 0 then
            return string.format("|cffff3333OUT OF AMMO! (0 %ss)|r", neededAmmoSubType)
        else
            return string.format("|cffffaa00Low Ammo: %d %ss left|r", totalAmmo, neededAmmoSubType)
        end
    end

    return nil
end

function Reminders:GetUnspentTalentsMessage()
    if not self.db.profile.checkTalents then return nil end

    local unspent = 0
    if UnitCharacterPoints then
        unspent = UnitCharacterPoints("player") or 0
    elseif C_ClassTalents and C_ClassTalents.GetUnspentTalentPoints then
        unspent = C_ClassTalents.GetUnspentTalentPoints() or 0
    end

    if unspent > 0 then
        return string.format("|cff00ff66Unspent Talent Points: %d|r", unspent)
    end
    return nil
end

function Reminders:GetLowDurabilityMessage()
    if not self.db.profile.checkDurability then return nil end

    local lowestPct = 100
    for slot = 1, 18 do
        local current, maximum = GetInventoryItemDurability(slot)
        if current and maximum and maximum > 0 then
            local pct = math.floor((current / maximum) * 100)
            if pct < lowestPct then
                lowestPct = pct
            end
        end
    end

    if lowestPct < self.db.profile.durabilityThreshold then
        return string.format("|cffff6633Low Gear Durability: %d%%|r", lowestPct)
    end
    return nil
end

function Reminders:UpdateBannerVisibility()
    if not self.banner then return end

    if not (self.db.profile.enabled and self.db.profile.showBanner) then
        self.banner:Hide()
        return
    end

    if self.db.profile.hideInCombat and InCombatLockdown() then
        self.banner:Hide()
        return
    end

    if self.currentLines and #self.currentLines > 0 then
        self.banner.text:SetText(table.concat(self.currentLines, "\n"))
        self.banner:SetHeight(math.max(38, (#self.currentLines * 20) + 18))
        self.banner:Show()
    else
        self.banner:Hide()
    end
end

function Reminders:EvaluateAll(isInitial)
    if not self.db.profile.enabled then return end

    local lines = {}
    local newAlertTriggered = false

    local checks = {
        { key = "ammo",       msg = self:GetLowAmmoMessage() },
        { key = "talents",    msg = self:GetUnspentTalentsMessage() },
        { key = "durability", msg = self:GetLowDurabilityMessage() },
    }

    for _, item in ipairs(checks) do
        if item.msg then
            table.insert(lines, item.msg)
            if not self.activeAlerts[item.key] then
                self.activeAlerts[item.key] = true
                newAlertTriggered = true
                if self.db.profile.printChat then
                    KarQoL:Print(item.msg)
                end
            end
        else
            self.activeAlerts[item.key] = nil
        end
    end

    if self.isTesting and #lines == 0 then
        table.insert(lines, "|cffffcc00[Preview]|r KarQoL Reminder Banner (Drag me!)")
    end

    self.currentLines = lines
    self:UpdateBannerVisibility()

    if newAlertTriggered and self.db.profile.playSound then
        local now = GetTime()
        if (now - self.lastSoundTime) > 3 then
            self.lastSoundTime = now
            PlaySound(SOUNDKIT.RAID_WARNING or 8959)
        end
    end
end

function Reminders:FireBuffExpired(buffName, iconPath)
    if self.db.profile.buffExpiredToast and KarQoL.ShowToast then
        KarQoL:ShowToast("Buff Expired", buffName .. " has run out!", iconPath or "Interface\\Icons\\Spell_Holy_MagicalSentry", self.db.profile.buffExpiredSound)
    elseif self.db.profile.buffExpiredSound and self.db.profile.buffExpiredSound ~= "none" and KarQoL.PlaySoundAlert then
        KarQoL:PlaySoundAlert(self.db.profile.buffExpiredSound)
    end
end

function Reminders:ParseBuffWatchList()
    local raw = self.db.profile.buffWatchList
    if not raw or raw:trim() == "" then return nil end

    local list = {}
    for entry in raw:gmatch("([^,]+)") do
        local cleaned = entry:trim():lower()
        if cleaned ~= "" then
            list[cleaned] = true
        end
    end
    return next(list) and list or nil
end

local function IsKnownClassSpell(spellId, spellName)
    if spellId and not (issecretvalue and issecretvalue(spellId)) then
        if C_SpellBook and C_SpellBook.IsSpellInSpellBook then
            local ok, known = pcall(C_SpellBook.IsSpellInSpellBook, spellId)
            if ok and known then return true end
        end
        if IsPlayerSpell then
            local ok, known = pcall(IsPlayerSpell, spellId)
            if ok and known then return true end
        end
        if IsSpellKnown then
            local ok, known = pcall(IsSpellKnown, spellId)
            if ok and known then return true end
        end
    end

    -- Fallback by spell name (handles rank differences where buff aura ID differs from cast spell ID)
    if spellName and not (issecretvalue and issecretvalue(spellName)) then
        if C_Spell and C_Spell.GetSpellInfo then
            local ok, info = pcall(C_Spell.GetSpellInfo, spellName)
            if ok and info and info.spellID then
                if C_SpellBook and C_SpellBook.IsSpellInSpellBook then
                    local ok2, known = pcall(C_SpellBook.IsSpellInSpellBook, info.spellID)
                    if ok2 and known then return true end
                end
                if IsPlayerSpell and IsPlayerSpell(info.spellID) then return true end
                if IsSpellKnown and IsSpellKnown(info.spellID) then return true end
            end
        elseif GetSpellInfo then
            local _, _, _, _, _, _, resolvedId = GetSpellInfo(spellName)
            if resolvedId then
                if IsPlayerSpell and IsPlayerSpell(resolvedId) then return true end
                if IsSpellKnown and IsSpellKnown(resolvedId) then return true end
            end
        end
    end

    return false
end

function Reminders:SnapshotPlayerBuffs(shouldAlert)
    if not self.db.profile.buffExpired then return end
    if InCombatLockdown() then return end
    if C_Secrets and C_Secrets.ShouldUnitAuraBeSecret and C_Secrets.ShouldUnitAuraBeSecret("player") then
        return
    end

    local minDur = self.db.profile.buffMinDuration or 120
    local current = {}

    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok or not aura then break end
            if issecretvalue and (issecretvalue(aura) or issecretvalue(aura.name)) then
                return
            end

            local name = aura.name
            local dur = (aura.duration and not (issecretvalue and issecretvalue(aura.duration))) and aura.duration or 0
            local icon = (aura.icon and not (issecretvalue and issecretvalue(aura.icon))) and aura.icon or nil
            local source = (aura.sourceUnit and not (issecretvalue and issecretvalue(aura.sourceUnit))) and aura.sourceUnit or nil
            local spellId = (aura.spellId and not (issecretvalue and issecretvalue(aura.spellId))) and aura.spellId or nil

            -- Strictly class spells from your spellbook cast by YOU with duration >= minDur
            if name and source == "player" and dur >= minDur and IsKnownClassSpell(spellId, name) then
                current[name] = { icon = icon }
            end
        end
    elseif UnitBuff then
        for i = 1, 40 do
            local ok, name, icon, _, _, dur, _, source, _, _, spellId = pcall(UnitBuff, "player", i)
            if not ok or not name then break end
            if issecretvalue and issecretvalue(name) then return end

            dur = (dur and not (issecretvalue and issecretvalue(dur))) and dur or 0
            if source == "player" and dur >= minDur and IsKnownClassSpell(spellId, name) then
                current[name] = { icon = icon }
            end
        end
    end

    if shouldAlert and self.trackedBuffs and not UnitIsDeadOrGhost("player") then
        for oldName, info in pairs(self.trackedBuffs) do
            if not current[oldName] then
                self:FireBuffExpired(oldName, info.icon)
            end
        end
    end

    self.trackedBuffs = current
end

function Reminders:OnPlayerAura(_, unit)
    if unit == "player" then
        self:SnapshotPlayerBuffs(true)
    end
end

function Reminders:OnZoneSeedBuffs()
    self:SnapshotPlayerBuffs(false)
end