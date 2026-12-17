local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL", true) or LibStub("AceAddon-3.0"):GetAddon("KarUtils")
local EventAlert = KarQoL:NewModule("EventAlert", "AceEvent-3.0")

local defaults = {
    profile = {
        enabled = false,
        events = {
            auctionSold = {
                enabled = true,
                sound = "auction",
                toast = true,
            },
        },
    },
}

local function BuildAuctionSoldPattern()
    local template = ERR_AUCTION_SOLD_S or "A buyer has been found for your auction of %s."
    local escaped = template:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    escaped = escaped:gsub("%%%%s", "(.+)")
    return "^" .. escaped .. "$"
end

local function SafeMatchAuctionSold(text, soldPattern)
    if type(text) ~= "string" then return nil end
    local ok, match1 = pcall(string.match, text, soldPattern)
    if ok and match1 then
        return match1:gsub("%.$", "")
    end
    local ok2, match2 = pcall(string.match, text, "[Bb]uyer has been found for your auction of (.+)")
    if ok2 and match2 then
        return match2:gsub("%.$", "")
    end
    return nil
end

function EventAlert:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("EventAlert", defaults)
    self:SetEnabledState(self.db.profile.enabled)
    self.soldPattern = BuildAuctionSoldPattern()

    KarQoL:RegisterModuleOptions("EventAlert", {
        type = "group",
        name = "Event Alerts",
        desc = "Triggers sound and toast alerts for specific in-game events (customize toast appearance under UI & Frames -> Toasts & Sounds).",
        category = "utilities",
        order = 85,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable Event Alerts",
                desc = "Enables event detection for configured game alerts.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            auctionHeader = {
                type = "header",
                name = "Auction Sold",
                order = 10,
            },
            auctionSoldEnabled = {
                type = "toggle",
                name = "Alert When an Auction Sells",
                desc = "Triggers when a buyer is found for one of your listed auctions.",
                order = 11,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.events.auctionSold.enabled end,
                set = function(_, val) self.db.profile.events.auctionSold.enabled = val end,
            },
            auctionSoldSound = {
                type = "select",
                name = "Auction Sold Sound",
                desc = "Sound to play when an auction sells.",
                order = 12,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.events.auctionSold.enabled) end,
                values = function() return KarQoL.ToastSoundValues end,
                get = function() return self.db.profile.events.auctionSold.sound end,
                set = function(_, val)
                    self.db.profile.events.auctionSold.sound = val
                    KarQoL:PlaySoundAlert(val)
                end,
            },
            auctionSoldToast = {
                type = "toggle",
                name = "Show Toast Popup",
                desc = "Displays a toast notification with the sold item name.",
                order = 13,
                disabled = function() return not (self.db.profile.enabled and self.db.profile.events.auctionSold.enabled) end,
                get = function() return self.db.profile.events.auctionSold.toast end,
                set = function(_, val) self.db.profile.events.auctionSold.toast = val end,
            },
            auctionSoldTest = {
                type = "execute",
                name = "Test Auction Sold Alert",
                desc = "Preview the sound and toast popup for an auction sale.",
                order = 14,
                disabled = function() return not self.db.profile.enabled end,
                func = function()
                    self:FireEvent("auctionSold", "Auction Sold!", "[Swiftness Potion]", "Interface\\Icons\\INV_Misc_Coin_01")
                end,
            },
        },
    })
end

function EventAlert:FireEvent(eventKey, titleText, bodyText, iconPath)
    local cfg = self.db.profile.events[eventKey]
    if not cfg or not cfg.enabled then return end

    if cfg.toast then
        KarQoL:ShowToast(titleText, bodyText, iconPath, cfg.sound)
    elseif cfg.sound and cfg.sound ~= "none" then
        KarQoL:PlaySoundAlert(cfg.sound)
    end
end

function EventAlert:HandlePotentialAuctionMsg(rawText)
    local itemName = SafeMatchAuctionSold(rawText, self.soldPattern)
    if not itemName then return end

    local now = GetTime()
    if self.lastSoldItem == itemName and self.lastSoldTime and (now - self.lastSoldTime < 1.5) then
        return
    end
    self.lastSoldItem = itemName
    self.lastSoldTime = now

    self:FireEvent("auctionSold", "Auction Sold!", itemName, "Interface\\Icons\\INV_Misc_Coin_01")
end

function EventAlert:OnEnable()
    self:RegisterEvent("CHAT_MSG_SYSTEM", "OnSystemMessage")

    if not self.chatFilterRegistered and ChatFrame_AddMessageEventFilter then
        self.chatFilterFunc = function(_, _, msg)
            if self:IsEnabled() then
                self:HandlePotentialAuctionMsg(msg)
            end
            return false
        end
        ChatFrame_AddMessageEventFilter("CHAT_MSG_SYSTEM", self.chatFilterFunc)
        self.chatFilterRegistered = true
    end

    if not self.addMsgHooked and DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
        hooksecurefunc(DEFAULT_CHAT_FRAME, "AddMessage", function(_, text)
            if self:IsEnabled() then
                self:HandlePotentialAuctionMsg(text)
            end
        end)
        self.addMsgHooked = true
    end
end

function EventAlert:OnDisable()
    self:UnregisterAllEvents()
    if self.chatFilterRegistered and ChatFrame_RemoveMessageEventFilter and self.chatFilterFunc then
        ChatFrame_RemoveMessageEventFilter("CHAT_MSG_SYSTEM", self.chatFilterFunc)
        self.chatFilterRegistered = false
    end
end

function EventAlert:OnSystemMessage(_, msg)
    self:HandlePotentialAuctionMsg(msg)
end