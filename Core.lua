local KarQoL = LibStub("AceAddon-3.0"):NewAddon("KarQoL", "AceConsole-3.0", "AceEvent-3.0", "AceComm-3.0")

local getMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
KarQoL.version = getMetadata("KarQoL", "Version") or "Dev"

local defaults = {
    global = {
        lastSeenVersion = nil,
        suppressChangelog = false,
    },
    profile = {
        welcomeMessage = true,
        checkUpdates = true,
        minimap = {
            hide = false,
        },
    },
}

KarQoL.moduleDisplayNames = {}
KarQoL.moduleMeta = {}

KarQoL.options = {
    name = "KarQoL",
    handler = KarQoL,
    type = "group",
    childGroups = "tree",
    args = {
        general = {
            type = "group",
            name = "General",
            order = 1,
            args = {
                header = {
                    type = "header",
                    name = "KarQoL QoL Suite (v" .. KarQoL.version .. ")",
                    order = 1,
                },
                welcomeMessage = {
                    type = "toggle",
                    name = "Login Version Message",
                    desc = "Print the loaded addon version in chat when logging in.",
                    order = 2,
                    width = "full",
                    get = function() return KarQoL.db.profile.welcomeMessage end,
                    set = function(_, val) KarQoL.db.profile.welcomeMessage = val end,
                },
                checkUpdates = {
                    type = "toggle",
                    name = "Check for Addon Updates",
                    desc = "Silently check with nearby, guild, and group players running KarQoL to notify you when a newer version is available.",
                    order = 3,
                    width = "full",
                    get = function() return KarQoL.db.profile.checkUpdates end,
                    set = function(_, val)
                        KarQoL.db.profile.checkUpdates = val
                        if val and KarQoL.BroadcastVersion then
                            KarQoL:BroadcastVersion()
                        end
                    end,
                },
                showMinimap = {
                    type = "toggle",
                    name = "Show Minimap Button",
                    desc = "Toggle the KarQoL minimap icon on or off.",
                    order = 4,
                    width = "full",
                    get = function() return not KarQoL.db.profile.minimap.hide end,
                    set = function(_, val)
                        KarQoL.db.profile.minimap.hide = not val
                        local LDBIcon = LibStub("LibDBIcon-1.0", true)
                        if LDBIcon then
                            if val then
                                LDBIcon:Show("KarQoL")
                            else
                                LDBIcon:Hide("KarQoL")
                            end
                        end
                    end,
                },
                suppressChangelog = {
                    type = "toggle",
                    name = "Don't Show What's New Window on Login",
                    desc = "Suppresses the automatic changelog popup when KarQoL updates to a new version.",
                    order = 4.5,
                    width = "full",
                    get = function() return KarQoL.db.global.suppressChangelog end,
                    set = function(_, val)
                        KarQoL.db.global.suppressChangelog = val
                        if KarQoL.changelogFrame and KarQoL.changelogFrame.suppressCheck then
                            KarQoL.changelogFrame.suppressCheck:SetChecked(val)
                        end
                    end,
                },
                viewChangelog = {
                    type = "execute",
                    name = "View Changelog",
                    desc = "Opens the What's New changelog window.",
                    order = 5,
                    func = function()
                        if KarQoL.ShowChangelogWindow then
                            KarQoL:ShowChangelogWindow()
                        end
                    end,
                },
                modulesHeader = {
                    type = "header",
                    name = "Modules Overview",
                    order = 10,
                },
                modulesDesc = {
                    type = "description",
                    name = "Quickly enable or disable any KarQoL module below, or select its section in the sidebar to configure detailed settings.",
                    order = 11,
                },
            },
        },
        loot = {
            type = "group",
            name = "|cffffd100Loot & Vendors|r",
            order = 10,
            args = {},
        },
        automation = {
            type = "group",
            name = "|cffffd100Automation & Combat|r",
            order = 20,
            args = {},
        },
        interface = {
            type = "group",
            name = "|cffffd100UI, Camera & Audio|r",
            order = 30,
            args = {},
        },
        utilities = {
            type = "group",
            name = "|cffffd100Chat & Utilities|r",
            order = 40,
            args = {},
        },
    },
}

function KarQoL:EnsureDB()
    return self.db
end

function KarQoL:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New("KarQoLDB", defaults, true)

    LibStub("AceConfig-3.0"):RegisterOptionsTable("KarQoL", self.options)
    self.optionsFrame = LibStub("AceConfigDialog-3.0"):AddToBlizOptions("KarQoL", "KarQoL")

    local profiles = LibStub("AceDBOptions-3.0"):GetOptionsTable(self.db)
    self.options.args.profiles = profiles
    self.options.args.profiles.order = 99

    self:SetupMinimapIcon()

    self:RegisterChatCommand("kq", "ToggleOptions")
    self:RegisterChatCommand("KarQoL", "ToggleOptions")
end

function KarQoL:SetupMinimapIcon()
    local LDB = LibStub("LibDataBroker-1.1", true)
    local LDBIcon = LibStub("LibDBIcon-1.0", true)
    if not (LDB and LDBIcon) then return end

    local launcher = LDB:NewDataObject("KarQoL", {
        type = "launcher",
        text = "KarQoL",
        icon = "Interface\\Icons\\INV_Misc_Gear_01",
        OnClick = function(_, button)
            if IsShiftKeyDown() then
                local calc = KarQoL:GetModule("Calculator", true)
                if calc and calc:IsEnabled() and calc.ToggleFrame then
                    calc:ToggleFrame()
                    return
                end
            end

            if button == "LeftButton" or button == "RightButton" then
                KarQoL:ToggleOptions()
            end
        end,
        OnTooltipShow = function(tooltip)
            if not tooltip or not tooltip.AddLine then return end
            tooltip:AddLine("|cff33ff99KarQoL|r |cffffffffv" .. tostring(KarQoL.version) .. "|r")
            tooltip:AddLine(" ")
            tooltip:AddLine("|cffffff00Click|r to toggle settings (/ku)", 1, 1, 1)

            local calc = KarQoL:GetModule("Calculator", true)
            if calc and calc:IsEnabled() then
                tooltip:AddLine("|cffffff00Shift-Click|r to toggle Calculator (/calc)", 1, 1, 1)
            end
        end,
    })

    LDBIcon:Register("KarQoL", launcher, self.db.profile.minimap)
end

function KarQoL:BuildModulesOverview()
    local generalArgs = self.options.args.general.args
    local orderIndex = 20

    local moduleList = {}
    for name, mod in self:IterateModules() do
        local meta = self.moduleMeta[name] or {}
        table.insert(moduleList, {
            key = name,
            module = mod,
            label = meta.name or name,
            desc = meta.desc or "Configure this module in its tab above.",
        })
    end
    table.sort(moduleList, function(a, b) return a.label < b.label end)

    for _, entry in ipairs(moduleList) do
        local mod = entry.module

        generalArgs["modToggle_" .. entry.key] = {
            type = "toggle",
            name = "|cffffd100" .. entry.label .. "|r",
            desc = entry.desc, -- Shown cleanly on mouseover tooltip
            order = orderIndex,
            width = 1.4,
            get = function()
                if mod.db and mod.db.profile then
                    return mod.db.profile.enabled
                end
                return mod:IsEnabled()
            end,
            set = function(_, val)
                if mod.db and mod.db.profile then
                    mod.db.profile.enabled = val
                end
                if val then
                    mod:Enable()
                else
                    mod:Disable()
                end
                LibStub("AceConfigRegistry-3.0"):NotifyChange("KarQoL")
            end,
        }

        orderIndex = orderIndex + 1
    end

    LibStub("AceConfigRegistry-3.0"):NotifyChange("KarQoL")
end

function KarQoL:OnEnable()
    self:BuildModulesOverview()

    C_Timer.After(2, function()
        if self.db and self.db.profile.welcomeMessage then
            local msg = string.format("|cff33ff99[KarQoL]|r |cff00ff00v%s|r loaded! Type |cffffff00/kq|r for options.", tostring(self.version))
            if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
                DEFAULT_CHAT_FRAME:AddMessage(msg)
            else
                print(msg)
            end
        end
    end)

    if self.InitVersionCheck then
        self:InitVersionCheck()
    end

    if self.CheckChangelogPopup then
        self:CheckChangelogPopup()
    end
end

function KarQoL:ToggleOptions()
    local AceConfigDialog = LibStub("AceConfigDialog-3.0")
    if AceConfigDialog.OpenFrames["KarQoL"] then
        AceConfigDialog:Close("KarQoL")
    else
        self:OpenOptions()
    end
end

function KarQoL:OpenOptions()
    local AceConfigDialog = LibStub("AceConfigDialog-3.0")
    AceConfigDialog:Open("KarQoL")

    local widget = AceConfigDialog.OpenFrames["KarQoL"]
    if widget and widget.frame then
        local f = widget.frame

        -- Replace semi-transparent dialog background with an opaque dark backdrop
        if f.SetBackdrop then
            f:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true,
                tileSize = 32,
                edgeSize = 24,
                insets = { left = 6, right = 6, top = 6, bottom = 6 },
            })
            f:SetBackdropColor(0.08, 0.07, 0.06, 1.0) -- Solid, 100% opaque dark background
            f:SetBackdropBorderColor(0.85, 0.52, 0.25, 1.0) -- WoW: Forever copper border
        end

        for _, region in ipairs({ f:GetRegions() }) do
            if region:IsObjectType("Texture") and region:GetDrawLayer() == "BORDER" then
                region:SetVertexColor(0.85, 0.52, 0.25, 1.0)
            end
        end
    end
end

function KarQoL:RegisterModuleOptions(moduleName, optionTable)
    if optionTable then
        self.moduleMeta[moduleName] = {
            name = optionTable.name or moduleName,
            desc = optionTable.desc or "Configure this module in its section.",
        }

        if optionTable.desc and optionTable.args and not optionTable.args._moduleDescBanner then
            optionTable.args._moduleDescBanner = {
                type = "description",
                name = "|cffcccccc" .. optionTable.desc .. "|r\n ",
                order = 0,
                fontSize = "medium",
            }
        end

        -- Read and strip custom 'category' key before AceConfig validates the table
        local catKey = optionTable.category or "utilities"
        optionTable.category = nil

        local targetGroup = self.options.args[catKey]
        if targetGroup and targetGroup.args then
            targetGroup.args[moduleName] = optionTable
        else
            self.options.args[moduleName] = optionTable
        end
    end

    LibStub("AceConfigRegistry-3.0"):NotifyChange("KarQoL")
end