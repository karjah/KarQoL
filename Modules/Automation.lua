local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local Automation = KarQoL:NewModule("Automation", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        -- Summons & Resurrections
        autoSummon = false,
        autoRez = false,
        allowCombatRez = false,
        -- Combat & Loot
        autoReleaseBG = false,
        skipReleaseIfSoulstone = false,
        autoConfirmBoP = false,
        autoConfirmBoPSoloOnly = false,
        -- Quests & Gossip
        autoQuestAccept = false,
        autoQuestTurnIn = false,
        autoGossipSingle = false,
        shiftPauseQuests = false,
        -- Cinematics & Dismount
        skipCinematics = false,
        autoDismount = false,
        autoStand = false,
        -- Social / Invites
        autoAcceptGroupFriendsGuild = false,
        autoDeclineDuels = false,
        whisperInviteEnabled = false,
        whisperInviteKeywords = "inv, invite",
        whisperInviteAutoRaid = false,
    },
}

function Automation:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("Automation", defaults)
    self:SetEnabledState(self.db.profile.enabled)

    KarQoL:RegisterModuleOptions("Automation", {
        type = "group",
        name = "Automation",
        desc = "Automates summons, rezzes, quest accept/turn-in, cinematics, dismounting, and keyword invites.",
        category = "automation",
        order = 90,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Automation Module",
                desc = "Master toggle for all quality-of-life automation options below.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },

            -- Summons & Resurrections
            rezSumHeader = { type = "header", name = "Summons & Resurrections", order = 10 },
            autoSummon = {
                type = "toggle",
                name = "Auto-Accept Warlock / Meeting Stone Summons",
                desc = "Automatically accept incoming summon requests when out of combat.",
                order = 11,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoSummon end,
                set = function(_, val) self.db.profile.autoSummon = val end,
            },
            autoRez = {
                type = "toggle",
                name = "Auto-Accept Resurrections",
                desc = "Automatically accept resurrections from party/raid members.",
                order = 12,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoRez end,
                set = function(_, val) self.db.profile.autoRez = val end,
            },
            allowCombatRez = {
                type = "toggle",
                name = "Also Auto-Accept Combat Resurrections (Rebirth / Soulstone)",
                desc = "When unchecked, combat resurrections wait for you to click Accept manually.",
                order = 13,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.autoRez) end,
                get = function() return self.db.profile.allowCombatRez end,
                set = function(_, val) self.db.profile.allowCombatRez = val end,
            },

            -- Combat & Loot
            combatLootHeader = { type = "header", name = "Death & Loot", order = 15 },
            autoReleaseBG = {
                type = "toggle",
                name = "Auto-Release Spirit in Battlegrounds",
                desc = "Automatically release spirit upon dying inside a Battleground.",
                order = 16,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoReleaseBG end,
                set = function(_, val) self.db.profile.autoReleaseBG = val end,
            },
            skipReleaseIfSoulstone = {
                type = "toggle",
                name = "Do Not Auto-Release if Soulstone / Reincarnation Available",
                desc = "Keeps the death popup visible if you have an active Soulstone or Shaman Reincarnation.",
                order = 17,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.autoReleaseBG) end,
                get = function() return self.db.profile.skipReleaseIfSoulstone end,
                set = function(_, val) self.db.profile.skipReleaseIfSoulstone = val end,
            },
            autoConfirmBoP = {
                type = "toggle",
                name = "Auto-Confirm Bind-on-Pickup (BoP) Loot",
                desc = "Automatically clicks OK on Bind-on-Pickup loot confirmation dialogs.",
                order = 18,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoConfirmBoP end,
                set = function(_, val) self.db.profile.autoConfirmBoP = val end,
            },
            autoConfirmBoPSoloOnly = {
                type = "toggle",
                name = "Only Auto-Confirm BoP When Solo",
                desc = "Only auto-confirm BoP loot when not in a party or raid.",
                order = 19,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.autoConfirmBoP) end,
                get = function() return self.db.profile.autoConfirmBoPSoloOnly end,
                set = function(_, val) self.db.profile.autoConfirmBoPSoloOnly = val end,
            },

            -- Quests & Gossip
            questHeader = { type = "header", name = "Quests & NPC Dialog", order = 20 },
            autoQuestAccept = {
                type = "toggle",
                name = "Auto-Accept Quests",
                desc = "Automatically accept available quests when talking to an NPC.",
                order = 21,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoQuestAccept end,
                set = function(_, val) self.db.profile.autoQuestAccept = val end,
            },
            autoQuestTurnIn = {
                type = "toggle",
                name = "Auto-Turn-In Completed Quests",
                desc = "Automatically complete quests (pauses if a quest requires choosing between multiple item rewards).",
                order = 22,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoQuestTurnIn end,
                set = function(_, val) self.db.profile.autoQuestTurnIn = val end,
            },
            autoGossipSingle = {
                type = "toggle",
                name = "Auto-Select Single Gossip Option",
                desc = "Automatically click through NPC dialog when only one option exists (skips bankers, flight masters, and vendors).",
                order = 23,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoGossipSingle end,
                set = function(_, val) self.db.profile.autoGossipSingle = val end,
            },
            shiftPauseQuests = {
                type = "toggle",
                name = "Hold Shift to Pause Quest/Gossip Automation",
                desc = "Temporarily bypass quest/gossip automation while holding Shift so you can read quest text.",
                order = 24,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.shiftPauseQuests end,
                set = function(_, val) self.db.profile.shiftPauseQuests = val end,
            },

            -- Cinematics & Movement
            miscHeader = { type = "header", name = "Cinematics, Dismount & Standing", order = 30 },
            skipCinematics = {
                type = "toggle",
                name = "Auto-Skip In-Game Cinematics & Movies",
                desc = "Automatically cancel/skip cutscenes and cinematics.",
                order = 31,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.skipCinematics end,
                set = function(_, val) self.db.profile.skipCinematics = val end,
            },
            autoDismount = {
                type = "toggle",
                name = "Auto-Dismount on Error (Grounded Only)",
                desc = "Automatically dismount when attempting an action while mounted on the ground.",
                order = 32,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoDismount end,
                set = function(_, val) self.db.profile.autoDismount = val end,
            },
            autoStand = {
                type = "toggle",
                name = "Auto-Stand on Error",
                desc = "Automatically stand up when trying to cast or attack while sitting.",
                order = 33,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoStand end,
                set = function(_, val) self.db.profile.autoStand = val end,
            },

            -- Social & Invites
            socialHeader = { type = "header", name = "Invites & Duels", order = 40 },
            whisperInviteEnabled = {
                type = "toggle",
                name = "Auto-Invite on Whisper Keyword",
                desc = "Automatically invite players who whisper you one of your configured keywords.",
                order = 41,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.whisperInviteEnabled end,
                set = function(_, val) self.db.profile.whisperInviteEnabled = val end,
            },
            whisperInviteKeywords = {
                type = "input",
                name = "Invite Keywords (comma-separated, case-insensitive)",
                desc = "Players whispering any exact keyword listed here (e.g. inv, invite, 123) will be invited automatically.",
                order = 42,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.whisperInviteEnabled) end,
                get = function() return self.db.profile.whisperInviteKeywords end,
                set = function(_, val) self.db.profile.whisperInviteKeywords = val end,
            },
            whisperInviteAutoRaid = {
                type = "toggle",
                name = "Auto-Convert Party to Raid Above 5 Players",
                desc = "If your 5-player party is full and you are party leader, automatically convert to a raid before inviting.",
                order = 43,
                width = "full",
                disabled = function() return not (self.db.profile.enabled and self.db.profile.whisperInviteEnabled) end,
                get = function() return self.db.profile.whisperInviteAutoRaid end,
                set = function(_, val) self.db.profile.whisperInviteAutoRaid = val end,
            },
            autoAcceptGroupFriendsGuild = {
                type = "toggle",
                name = "Auto-Accept Group Invites (Friends & Guild Only)",
                desc = "Automatically accept party invites from Battle.net friends, character friends, or guildmates.",
                order = 44,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoAcceptGroupFriendsGuild end,
                set = function(_, val) self.db.profile.autoAcceptGroupFriendsGuild = val end,
            },
            autoDeclineDuels = {
                type = "toggle",
                name = "Auto-Decline Duels",
                desc = "Automatically decline incoming duel requests.",
                order = 45,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.autoDeclineDuels end,
                set = function(_, val) self.db.profile.autoDeclineDuels = val end,
            },
        },
    })
end

function Automation:OnEnable()
    -- Summon & Rez
    self:RegisterEvent("CONFIRM_SUMMON")
    self:RegisterEvent("RESURRECT_REQUEST")

    -- Death & BoP Loot
    self:RegisterEvent("PLAYER_DEAD")
    self:RegisterEvent("LOOT_BIND_CONFIRM")
    self:RegisterEvent("CONFIRM_LOOT_ROLL")

    -- Quests & Gossip
    self:RegisterEvent("QUEST_GREETING")
    self:RegisterEvent("GOSSIP_SHOW")
    self:RegisterEvent("QUEST_DETAIL")
    self:RegisterEvent("QUEST_PROGRESS")
    self:RegisterEvent("QUEST_COMPLETE")

    -- Cinematics & Movies
    self:RegisterEvent("CINEMATIC_START")
    self:RegisterEvent("PLAY_MOVIE")

    -- Dismount / Stand UI Errors
    self:RegisterEvent("UI_ERROR_MESSAGE")

    -- Social & Whisper Invites
    self:RegisterEvent("PARTY_INVITE_REQUEST")
    self:RegisterEvent("DUEL_REQUESTED")
    self:RegisterEvent("CHAT_MSG_WHISPER")
    self:RegisterEvent("CHAT_MSG_BN_WHISPER")
end

function Automation:OnDisable()
    self:UnregisterAllEvents()
end

function Automation:IsQuestPaused()
    return self.db.profile.shiftPauseQuests and IsShiftKeyDown()
end

-- 1. Summons & Resurrections
function Automation:CONFIRM_SUMMON()
    if not self.db.profile.autoSummon or InCombatLockdown() then return end
    if C_SummonInfo and C_SummonInfo.ConfirmSummon then
        C_SummonInfo.ConfirmSummon()
    elseif ConfirmSummon then
        ConfirmSummon()
    end
    StaticPopup_Hide("CONFIRM_SUMMON")
end

function Automation:RESURRECT_REQUEST(event, casterName)
    if not self.db.profile.autoRez then return end

    local inCombat = InCombatLockdown() or UnitAffectingCombat("player")
    if not inCombat and IsInGroup() then
        local prefix = IsInRaid() and "raid" or "party"
        local count = GetNumGroupMembers()
        for i = 1, count do
            if UnitAffectingCombat(prefix .. i) then
                inCombat = true
                break
            end
        end
    end

    if inCombat and not self.db.profile.allowCombatRez then
        return
    end

    AcceptResurrect()
    StaticPopup_Hide("RESURRECT")
    StaticPopup_Hide("RESURRECT_NO_SICKNESS")
    StaticPopup_Hide("RESURRECT_NO_TIMER")
end

-- 2. Battleground Auto-Release & BoP Loot Confirm
function Automation:PLAYER_DEAD()
    if not self.db.profile.autoReleaseBG then return end

    local inInstance, instanceType = IsInInstance()
    if not (inInstance and instanceType == "pvp") then
        return
    end

    if self.db.profile.skipReleaseIfSoulstone then
        local hasSelfRez = (C_DeathInfo and C_DeathInfo.GetSelfResurrectOptions and #C_DeathInfo.GetSelfResurrectOptions() > 0)
            or (HasSoulstone and HasSoulstone())
        if hasSelfRez then
            return
        end
    end

    RepopMe()
end

function Automation:LOOT_BIND_CONFIRM(event, lootSlot)
    if not self.db.profile.autoConfirmBoP then return end
    if self.db.profile.autoConfirmBoPSoloOnly and IsInGroup() then return end

    ConfirmLootSlot(lootSlot)
    StaticPopup_Hide("LOOT_BIND")
    StaticPopup_Hide("LOOT_BIND_CONFIRM")
end

function Automation:CONFIRM_LOOT_ROLL(event, rollID, rollType)
    if not self.db.profile.autoConfirmBoP then return end
    if self.db.profile.autoConfirmBoPSoloOnly and IsInGroup() then return end

    ConfirmLootRoll(rollID, rollType)
    StaticPopup_Hide("CONFIRM_LOOT_ROLL")
end

-- 3. Quests & Gossip
function Automation:QUEST_GREETING()
    if self:IsQuestPaused() then return end

    if self.db.profile.autoQuestTurnIn then
        local numActive = GetNumActiveQuests()
        for i = 1, numActive do
            local _, isComplete = GetActiveQuestTitle(i)
            if isComplete then
                SelectActiveQuest(i)
                return
            end
        end
    end

    if self.db.profile.autoQuestAccept then
        local numAvailable = GetNumAvailableQuests()
        if numAvailable > 0 then
            SelectAvailableQuest(1)
        end
    end
end

function Automation:GOSSIP_SHOW()
    if self:IsQuestPaused() then return end

    if self.db.profile.autoQuestTurnIn and C_GossipInfo and C_GossipInfo.GetActiveQuests then
        local activeQuests = C_GossipInfo.GetActiveQuests()
        for _, quest in ipairs(activeQuests) do
            if quest.isComplete then
                C_GossipInfo.SelectActiveQuest(quest.questID)
                return
            end
        end
    end

    if self.db.profile.autoQuestAccept and C_GossipInfo and C_GossipInfo.GetAvailableQuests then
        local availableQuests = C_GossipInfo.GetAvailableQuests()
        if #availableQuests > 0 then
            C_GossipInfo.SelectAvailableQuest(availableQuests[1].questID)
            return
        end
    end

    if self.db.profile.autoGossipSingle and C_GossipInfo and C_GossipInfo.GetOptions then
        local options = C_GossipInfo.GetOptions()
        local activeCount = C_GossipInfo.GetActiveQuests and #C_GossipInfo.GetActiveQuests() or 0
        local availCount = C_GossipInfo.GetAvailableQuests and #C_GossipInfo.GetAvailableQuests() or 0
        if #options == 1 and activeCount == 0 and availCount == 0 then
            local opt = options[1]
            if opt.type == "gossip" or opt.icon == 132053 then
                C_GossipInfo.SelectOption(opt.gossipOptionID)
            end
        end
    end
end

function Automation:QUEST_DETAIL()
    if not self.db.profile.autoQuestAccept or self:IsQuestPaused() then return end
    AcceptQuest()
end

function Automation:QUEST_PROGRESS()
    if not self.db.profile.autoQuestTurnIn or self:IsQuestPaused() then return end
    if IsQuestCompletable() then
        CompleteQuest()
    end
end

function Automation:QUEST_COMPLETE()
    if not self.db.profile.autoQuestTurnIn or self:IsQuestPaused() then return end
    local numChoices = GetNumQuestChoices()
    if numChoices <= 1 then
        GetQuestReward(numChoices)
    end
end

-- 4. Cinematics & Movies
function Automation:CINEMATIC_START()
    if self.db.profile.skipCinematics then
        CinematicFrame_CancelCinematic()
    end
end

function Automation:PLAY_MOVIE(event, movieID)
    if self.db.profile.skipCinematics and MovieFrame and MovieFrame:IsShown() then
        MovieFrame_StopMovie(MovieFrame)
    end
end

-- 5. Dismount & Stand on Error
local DISMOUNT_ERRORS = {
    [ERR_ATTACK_MOUNTED] = true,
    [ERR_NOT_WHILE_MOUNTED] = true,
    [ERR_TAXIPLAYERALREADYMOUNTED] = true,
    [SPELL_FAILED_NOT_MOUNTED] = true,
}

local STAND_ERRORS = {
    [ERR_CANTATTACK_NOTSTANDING] = true,
    [ERR_LOOT_NOTSTANDING] = true,
    [SPELL_FAILED_NOT_STANDING] = true,
}

function Automation:UI_ERROR_MESSAGE(event, errorType, message)
    if self.db.profile.autoDismount and IsMounted() then
        local isFlying = IsFlying and IsFlying()
        if not isFlying and DISMOUNT_ERRORS[message] then
            Dismount()
            UIErrorsFrame:Clear()
            return
        end
    end

    if self.db.profile.autoStand and STAND_ERRORS[message] then
        DoEmote("STAND")
        UIErrorsFrame:Clear()
    end
end

-- 6. Whisper Keyword Auto-Invite
function Automation:MatchesInviteKeyword(text)
    if not text or text == "" then return false end
    local cleanMsg = text:trim():lower()
    if cleanMsg == "" then return false end

    local rawKeywords = self.db.profile.whisperInviteKeywords or ""
    for kw in rawKeywords:gmatch("[^,]+") do
        local trimmedKw = kw:trim():lower()
        if trimmedKw ~= "" and cleanMsg == trimmedKw then
            return true
        end
    end
    return false
end

function Automation:TryInvitePlayer(targetName)
    if not targetName or targetName == "" then return end

    if IsInGroup() and not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        return
    end

    if not IsInRaid() and IsInGroup() and GetNumGroupMembers() >= 5 then
        if self.db.profile.whisperInviteAutoRaid and UnitIsGroupLeader("player") then
            if C_PartyInfo and C_PartyInfo.ConvertToRaid then
                C_PartyInfo.ConvertToRaid()
            elseif ConvertToRaid then
                ConvertToRaid()
            end
        else
            return
        end
    end

    if C_PartyInfo and C_PartyInfo.InviteUnit then
        C_PartyInfo.InviteUnit(targetName)
    elseif InviteUnit then
        InviteUnit(targetName)
    end
end

function Automation:CHAT_MSG_WHISPER(event, msg, sender)
    if not self.db.profile.whisperInviteEnabled then return end
    if self:MatchesInviteKeyword(msg) then
        self:TryInvitePlayer(sender)
    end
end

function Automation:CHAT_MSG_BN_WHISPER(event, msg, _, _, _, _, _, _, _, _, _, _, _, bnSenderID)
    if not self.db.profile.whisperInviteEnabled then return end
    if not self:MatchesInviteKeyword(msg) then return end

    if C_BattleNet and C_BattleNet.GetAccountInfoByID and bnSenderID then
        local acctInfo = C_BattleNet.GetAccountInfoByID(bnSenderID)
        local gameAcct = acctInfo and acctInfo.gameAccountInfo
        if gameAcct and gameAcct.characterName and gameAcct.clientProgram == BNET_CLIENT_WOW then
            local fullName = gameAcct.characterName
            if gameAcct.realmName and gameAcct.realmName ~= "" then
                fullName = fullName .. "-" .. gameAcct.realmName:gsub("%s+", "")
            end
            self:TryInvitePlayer(fullName)
        end
    end
end

-- 7. Group Invites & Duels
function Automation:PARTY_INVITE_REQUEST(event, sender)
    if not self.db.profile.autoAcceptGroupFriendsGuild then return end

    local cleanName = sender and sender:match("^([^%-]+)") or sender
    local isTrusted = false

    if C_FriendList and C_FriendList.GetFriendInfo and cleanName then
        if C_FriendList.GetFriendInfo(cleanName) then
            isTrusted = true
        end
    end

    if not isTrusted and C_BattleNet and C_BattleNet.GetFriendAccountInfo then
        local numBNet = BNGetNumFriends and BNGetNumFriends() or 0
        for i = 1, numBNet do
            local acctInfo = C_BattleNet.GetFriendAccountInfo(i)
            if acctInfo and acctInfo.gameAccountInfo and acctInfo.gameAccountInfo.characterName == cleanName then
                isTrusted = true
                break
            end
        end
    end

    if not isTrusted and IsInGuild() and cleanName then
        local numMembers = GetNumGuildMembers()
        for i = 1, numMembers do
            local name = GetGuildRosterInfo(i)
            if name and (name:match("^([^%-]+)") == cleanName) then
                isTrusted = true
                break
            end
        end
    end

    if isTrusted then
        AcceptGroup()
        StaticPopup_Hide("PARTY_INVITE")
    end
end

function Automation:DUEL_REQUESTED()
    if self.db.profile.autoDeclineDuels then
        CancelDuel()
        StaticPopup_Hide("DUEL_REQUESTED")
    end
end