local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local MuteSounds = KarQoL:NewModule("MuteSounds", "AceEvent-3.0")

local SOUND_GROUPS = {
    -- Pings
    minimapPing = {
        label = "Minimap Ping (Classic)",
        desc = "Mutes the classic minimap click ping sound.",
        ids = { 567416 },
    },
    modernPings = {
        label = "Tactical Pings (Assist, Attack, Warning, On My Way)",
        desc = "Mutes the modern ping wheel alert sounds.",
        ids = { 567482, 2156789, 2156790, 2156791, 2156792, 2156793 },
    },

    -- Warlock Minions
    warlockImp = {
        label = "Imp",
        desc = "Mutes Imp idle chatter, summoning, and combat voice lines.",
        ids = {
            552492, 552493, 552494, 552495, 552496, 552497, 552498, 552499,
            552500, 552501, 552502, 552503, 552504, 552505, 552506, 552507,
        },
    },
    warlockVoidwalker = {
        label = "Voidwalker",
        desc = "Mutes Voidwalker idle chatter, summoning, and combat voice lines.",
        ids = {
            564147, 564148, 564149, 564150, 564151, 564152, 564153, 564154,
            564155, 564156, 564157, 564158, 564159, 564160, 564161, 564162,
        },
    },
    warlockSuccubus = {
        label = "Succubus",
        desc = "Mutes Succubus idle chatter, summoning, and combat voice lines.",
        ids = {
            562624, 562625, 562626, 562627, 562628, 562629, 562630, 562631,
            562632, 562633, 562634, 562635, 562636, 562637, 562638, 562639,
        },
    },
    warlockFelhunter = {
        label = "Felhunter",
        desc = "Mutes Felhunter idle chatter, summoning, and combat voice lines.",
        ids = {
            550918, 550919, 550920, 550921, 550922, 550923, 550924, 550925,
            550926, 550927, 550928, 550929,
        },
    },

    -- Crafting & Gathering Professions
    profBlacksmithing = {
        label = "Blacksmithing (Anvil)",
        desc = "Mutes blacksmithing anvil hammering sounds.",
        ids = { 567397 },
    },
    profEngineering = {
        label = "Engineering",
        desc = "Mutes engineering tinkering and crafting sounds.",
        ids = { 567461 },
    },
    profAlchemy = {
        label = "Alchemy",
        desc = "Mutes alchemy potion brewing sounds.",
        ids = { 567452 },
    },
    profEnchanting = {
        label = "Enchanting",
        desc = "Mutes enchanting spell/crafting sounds.",
        ids = { 567432 },
    },
    profTailoring = {
        label = "Tailoring",
        desc = "Mutes tailoring cloth crafting sounds.",
        ids = { 567441 },
    },
    profLeatherworking = {
        label = "Leatherworking",
        desc = "Mutes leatherworking crafting sounds.",
        ids = { 567445 },
    },
    profFirstAid = {
        label = "First Aid / Bandaging",
        desc = "Mutes bandage wrapping sounds.",
        ids = { 567428 },
    },
    profGathering = {
        label = "Gathering (Mining, Herbalism, Skinning)",
        desc = "Mutes pickaxe strikes, herb picking, and skinning sounds.",
        ids = { 567422, 567419, 567457 },
    },

    -- Mounts & Pets
    mounts = {
        label = "Mounts (Mechanostrider & Mount Loops)",
        desc = "Mutes noisy mechanical mount engines and mount idle loops.",
        ids = { 569593, 569594, 569595 },
    },
    companionPets = {
        label = "Companion Pets",
        desc = "Mutes non-combat companion pet summon whistles and idle noises.",
        ids = { 567489 },
    },
}

local defaults = {
    profile = {
        enabled = false,
        -- Pings
        minimapPing = false,
        modernPings = false,
        -- Warlock Minions
        warlockImp = false,
        warlockVoidwalker = false,
        warlockSuccubus = false,
        warlockFelhunter = false,
        -- Professions
        profBlacksmithing = false,
        profEngineering = false,
        profAlchemy = false,
        profEnchanting = false,
        profTailoring = false,
        profLeatherworking = false,
        profFirstAid = false,
        profGathering = false,
        -- Mounts & Pets
        mounts = false,
        companionPets = false,
        -- Custom
        customIDs = "",
    },
}

function MuteSounds:MakeToggle(key, order, width)
    local group = SOUND_GROUPS[key]
    return {
        type = "toggle",
        name = group.label,
        desc = group.desc,
        order = order,
        width = width or "normal",
        disabled = function() return not self.db.profile.enabled end,
        get = function() return self.db.profile[key] end,
        set = function(_, val)
            self.db.profile[key] = val
            self:ApplyMutes()
        end,
    }
end

function MuteSounds:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("MuteSounds", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.currentlyMuted = {}

    KarQoL:RegisterModuleOptions("MuteSounds", {
        type = "group",
        name = "Mute Sounds",
        desc = "Mutes specific game sounds like pings, warlock demons, professions, and mounts.",
        category = "interface",
        order = 70,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Sound Muting",
                desc = "Master toggle for all sound muting options below.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then
                        self:Enable()
                        self:ApplyMutes()
                    else
                        self:Disable()
                    end
                end,
            },

            -- Pings Section
            pingsHeader = { type = "header", name = "Pings", order = 10 },
            minimapPing = self:MakeToggle("minimapPing", 11, "full"),
            modernPings = self:MakeToggle("modernPings", 12, "full"),

            -- Warlock Minions Section
            minionsHeader = { type = "header", name = "Warlock Minions", order = 20 },
            warlockImp = self:MakeToggle("warlockImp", 21),
            warlockVoidwalker = self:MakeToggle("warlockVoidwalker", 22),
            warlockSuccubus = self:MakeToggle("warlockSuccubus", 23),
            warlockFelhunter = self:MakeToggle("warlockFelhunter", 24),

            -- Professions Section
            profHeader = { type = "header", name = "Professions & Gathering", order = 30 },
            profBlacksmithing = self:MakeToggle("profBlacksmithing", 31),
            profEngineering = self:MakeToggle("profEngineering", 32),
            profAlchemy = self:MakeToggle("profAlchemy", 33),
            profEnchanting = self:MakeToggle("profEnchanting", 34),
            profTailoring = self:MakeToggle("profTailoring", 35),
            profLeatherworking = self:MakeToggle("profLeatherworking", 36),
            profFirstAid = self:MakeToggle("profFirstAid", 37),
            profGathering = self:MakeToggle("profGathering", 38),

            -- Mounts & Pets Section
            mountsPetsHeader = { type = "header", name = "Mounts & Companion Pets", order = 40 },
            mounts = self:MakeToggle("mounts", 41),
            companionPets = self:MakeToggle("companionPets", 42),

            -- Custom IDs Section
            customHeader = { type = "header", name = "Custom Sound FileDataIDs", order = 50 },
            customIDs = {
                type = "input",
                name = "Extra Sound IDs (comma or newline separated)",
                desc = "Enter any numeric WoW Sound FileDataIDs (e.g., 567416, 552492) to mute additional specific sounds.",
                multiline = 4,
                width = "full",
                order = 51,
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.customIDs end,
                set = function(_, val)
                    self.db.profile.customIDs = val
                    self:ApplyMutes()
                end,
            },
        },
    })
end

function MuteSounds:OnEnable()
    self:RegisterEvent("PLAYER_ENTERING_WORLD", "ApplyMutes")
    self:ApplyMutes()
end

function MuteSounds:OnDisable()
    self:UnregisterAllEvents()
    self:UnmuteAll()
end

function MuteSounds:UnmuteAll()
    if not UnmuteSoundFile then return end
    for soundID in pairs(self.currentlyMuted) do
        UnmuteSoundFile(soundID)
    end
    wipe(self.currentlyMuted)
end

function MuteSounds:ApplyMutes()
    if not (MuteSoundFile and UnmuteSoundFile) then return end

    self:UnmuteAll()

    if not self.db.profile.enabled then return end

    for key, group in pairs(SOUND_GROUPS) do
        if self.db.profile[key] then
            for _, soundID in ipairs(group.ids) do
                MuteSoundFile(soundID)
                self.currentlyMuted[soundID] = true
            end
        end
    end

    local raw = self.db.profile.customIDs or ""
    for idStr in raw:gmatch("%d+") do
        local soundID = tonumber(idStr)
        if soundID and soundID > 0 then
            MuteSoundFile(soundID)
            self.currentlyMuted[soundID] = true
        end
    end
end
