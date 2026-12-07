local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL")
local Calculator = KarQoL:NewModule("Calculator", "AceConsole-3.0")
local AceGUI = LibStub("AceGUI-3.0")

local COPPER_R, COPPER_G, COPPER_B = 0.85, 0.52, 0.25

local defaults = {
    profile = {
        enabled = false,
        formatGold = false,
    },
}

function Calculator:OnInitialize()
    self.db = KarQoL:EnsureDB():RegisterNamespace("Calculator", defaults)
    self:SetEnabledState(self.db.profile.enabled)

    KarQoL:RegisterModuleOptions("Calculator", {
        type = "group",
        name = "Calculator",
        desc = "Adds a /calc command and copper-themed calculator with WoW coin and Auction House support.",
        category = "utilities",
        order = 95,
        args = {
            enabled = {
                type = "toggle",
                name = "Enable In-Game Calculator",
                desc = "Enables the /calc command and interactive calculator window.",
                order = 1,
                width = "full",
                get = function() return self.db.profile.enabled end,
                set = function(_, val)
                    self.db.profile.enabled = val
                    if val then self:Enable() else self:Disable() end
                end,
            },
            openBtn = {
                type = "execute",
                name = "Open Calculator Window",
                desc = "Opens the calculator window (or type /calc in chat).",
                order = 2,
                disabled = function() return not self.db.profile.enabled end,
                func = function() self:ToggleFrame() end,
            },
            formatGold = {
                type = "toggle",
                name = "Also Show Result as Gold / Silver / Copper",
                desc = "Treats whole numbers as gold (e.g., 12.5 displays as 12g 50s 00c alongside the raw number).",
                order = 3,
                width = "full",
                disabled = function() return not self.db.profile.enabled end,
                get = function() return self.db.profile.formatGold end,
                set = function(_, val) self.db.profile.formatGold = val end,
            },
        },
    })
end

function Calculator:OnEnable()
    self:RegisterChatCommand("calc", "HandleSlashCommand")
end

function Calculator:OnDisable()
    self:UnregisterChatCommand("calc")
    if self.window then
        self.window:Release()
        self.window = nil
    end
end

function Calculator:HandleSlashCommand(input)
    local expr = input and input:trim() or ""
    if expr == "" then
        self:ToggleFrame()
        return
    end

    local result, err = self:EvaluateExpression(expr)
    if result then
        local out = tostring(result)
        if self.db.profile.formatGold and result >= 0 then
            out = out .. " (" .. self:FormatAsGold(result) .. ")"
        end
        KarQoL:Printf("%s = |cff00ff00%s|r", expr, out)
    else
        KarQoL:Printf("|cffff4444Invalid expression:|r %s", err or "Error")
    end
end

function Calculator:FormatAsGold(goldAmount)
    local totalCopper = math.floor((goldAmount * 10000) + 0.5)
    local g = math.floor(totalCopper / 10000)
    local s = math.floor((totalCopper % 10000) / 100)
    local c = totalCopper % 100
    return string.format("|cffffd700%dg|r |cffc7c7cf%ds|r |cffeda55f%dc|r", g, s, c)
end

-- Supports both "1g + 12s" AND combined "1g 12s" / "1g12s50c" cleanly
function Calculator:ExpandCurrencyUnits(str)
    local s = str:lower()
    -- Insert '+' between adjacent currency units (e.g. "1g12s" -> "1g+12s", "12s50c" -> "12s+50c")
    s = s:gsub("([gsc])(%d)", "%1+%2")
    s = s:gsub("(%d+%.?%d*)g", "(%1)")
    s = s:gsub("(%d+%.?%d*)s", "(%1*0.01)")
    s = s:gsub("(%d+%.?%d*)c", "(%1*0.0001)")
    return s
end

function Calculator:EvaluateExpression(expr)
    if not expr or expr == "" then return nil, "Empty" end

    local clean = expr:gsub("[%s,]", "")
    clean = self:ExpandCurrencyUnits(clean)

    if clean:find("[^0-9%.%+%-%*/%%%^%(%)]") then
        return nil, "Invalid characters"
    end

    local loader = loadstring or load
    local fn = loader("return (" .. clean .. ")")
    if not fn then
        return nil, "Syntax error"
    end

    if setfenv then
        setfenv(fn, {})
    end

    local ok, res = pcall(fn)
    if not ok or type(res) ~= "number" or res ~= res or res == math.huge or res == -math.huge then
        return nil, "Math error"
    end

    res = math.floor(res * 1000000 + 0.5) / 1000000
    return res
end

function Calculator:SkinCopperFrame(f, isInner)
    if not f then return end
    if f.SetBackdrop then
        f:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true, tileSize = 32, edgeSize = isInner and 16 or 24,
            insets = { left = 5, right = 5, top = 5, bottom = 5 },
        })
        if isInner then
            f:SetBackdropColor(0.04, 0.035, 0.03, 1.0)
            f:SetBackdropBorderColor(COPPER_R * 0.85, COPPER_G * 0.85, COPPER_B * 0.85, 1.0)
        else
            f:SetBackdropColor(0.09, 0.075, 0.06, 1.0)
            f:SetBackdropBorderColor(COPPER_R, COPPER_G, COPPER_B, 1.0)
        end
    end
    for _, region in ipairs({ f:GetRegions() }) do
        if region:IsObjectType("Texture") then
            local layer = region:GetDrawLayer()
            if layer == "BORDER" or layer == "ARTWORK" then
                region:SetVertexColor(COPPER_R, COPPER_G, COPPER_B, 1.0)
            end
        end
    end
end

function Calculator:ToggleFrame()
    if self.window then
        self.window:Release()
        self.window = nil
        return
    end

    local win = AceGUI:Create("Window")
    win:SetTitle("|cffd98540KarQoL|r Calculator")
    win:SetWidth(315)
    win:SetHeight(530)
    win:EnableResize(false)
    win:SetLayout("Flow")

    if win.frame then
        win.frame:SetFrameStrata("FULLSCREEN_DIALOG")
        win.frame:Raise()
        self:SkinCopperFrame(win.frame, false)
    end

    win:SetCallback("OnClose", function(widget)
        AceGUI:Release(widget)
        Calculator.window = nil
    end)

    -- 1. Two-Row Display Container
    local displayGroup = AceGUI:Create("InlineGroup")
    displayGroup:SetFullWidth(true)
    displayGroup:SetLayout("List")
    if displayGroup.frame then
        self:SkinCopperFrame(displayGroup.frame, true)
    end
    win:AddChild(displayGroup)

    local formulaBox = AceGUI:Create("EditBox")
    formulaBox:SetFullWidth(true)
    formulaBox:DisableButton(true)
    formulaBox:SetText("")
    if formulaBox.editbox then
        local eb = formulaBox.editbox
        eb:SetJustifyH("RIGHT")
        eb:SetFontObject("GameFontHighlight")
        eb:SetTextColor(0.85, 0.75, 0.65, 1.0)
        eb:SetTextInsets(8, 12, 0, 0)
        hooksecurefunc(eb, "SetTextInsets", function(self, l, r, t, b)
            if r < 12 then
                self:SetTextInsets(8, 12, t or 0, b or 0)
            end
        end)
    end
    displayGroup:AddChild(formulaBox)

    local resultLabel = AceGUI:Create("Label")
    resultLabel:SetFullWidth(true)
    resultLabel:SetText("0 ")
    if resultLabel.label then
        resultLabel.label:SetJustifyH("RIGHT")
        resultLabel.label:SetFontObject("GameFontNormalHuge")
        resultLabel.label:SetTextColor(1.0, 0.85, 0.45, 1.0)
    end
    displayGroup:AddChild(resultLabel)

    local subLabel = AceGUI:Create("Label")
    subLabel:SetFullWidth(true)
    subLabel:SetText(" ")
    if subLabel.label then
        subLabel.label:SetJustifyH("RIGHT")
        subLabel.label:SetFontObject("GameFontHighlightSmall")
    end
    displayGroup:AddChild(subLabel)

    local lastResult = nil
    local justEvaluated = false

    local function CalculateNow()
        local expr = formulaBox:GetText() or ""
        local res, err = self:EvaluateExpression(expr)
        if res then
            lastResult = res
            justEvaluated = true
            resultLabel:SetText(tostring(res) .. " ")
            if self.db.profile.formatGold and res >= 0 then
                subLabel:SetText(self:FormatAsGold(res))
            else
                subLabel:SetText(" ")
            end
        else
            subLabel:SetText("|cffff5555" .. (err or "Error") .. "|r")
        end
    end

    formulaBox:SetCallback("OnEnterPressed", function()
        CalculateNow()
        if formulaBox.editbox then
            formulaBox.editbox:ClearFocus()
        end
    end)

    formulaBox:SetCallback("OnTextChanged", function()
        if justEvaluated then
            justEvaluated = false
        end
    end)

    -- 2. Coin Builder Bar ([ Gold ] [ Silver ] [ Copper ] -> [ Add Coin ])
    local coinGroup = AceGUI:Create("InlineGroup")
    coinGroup:SetFullWidth(true)
    coinGroup:SetLayout("Flow")
    if coinGroup.frame then
        self:SkinCopperFrame(coinGroup.frame, true)
    end
    win:AddChild(coinGroup)

    local function MakeCoinInput(labelText, relWidth)
        local box = AceGUI:Create("EditBox")
        box:SetLabel(labelText)
        box:SetRelativeWidth(relWidth)
        box:DisableButton(true)
        if box.editbox then
            box.editbox:SetNumeric(true)
            box.editbox:SetJustifyH("CENTER")
        end
        return box
    end

    local goldInput = MakeCoinInput("|cffffd700Gold|r", 0.24)
    local silverInput = MakeCoinInput("|cffc7c7cfSilver|r", 0.24)
    local copperInput = MakeCoinInput("|cffeda55fCopper|r", 0.24)
    coinGroup:AddChild(goldInput)
    coinGroup:AddChild(silverInput)
    coinGroup:AddChild(copperInput)

    local insertCoinBtn = AceGUI:Create("Button")
    insertCoinBtn:SetText("Insert")
    insertCoinBtn:SetRelativeWidth(0.28)
    insertCoinBtn:SetHeight(26)
    insertCoinBtn:SetCallback("OnClick", function()
        local g = tonumber(goldInput.editbox and goldInput.editbox:GetText()) or 0
        local s = tonumber(silverInput.editbox and silverInput.editbox:GetText()) or 0
        local c = tonumber(copperInput.editbox and copperInput.editbox:GetText()) or 0

        local parts = {}
        if g > 0 then table.insert(parts, g .. "g") end
        if s > 0 then table.insert(parts, s .. "s") end
        if c > 0 then table.insert(parts, c .. "c") end
        if #parts == 0 then return end

        local token = table.concat(parts, " ")
        if #parts > 1 then
            token = "(" .. token .. ")"
        end

        local cur = formulaBox:GetText() or ""
        if justEvaluated then
            formulaBox:SetText(token)
            resultLabel:SetText("0 ")
            subLabel:SetText(" ")
            lastResult = nil
            justEvaluated = false
        else
            formulaBox:SetText(cur .. token)
        end

        goldInput:SetText("")
        silverInput:SetText("")
        copperInput:SetText("")
        if goldInput.editbox then goldInput.editbox:ClearFocus() end
        if silverInput.editbox then silverInput.editbox:ClearFocus() end
        if copperInput.editbox then copperInput.editbox:ClearFocus() end
    end)
    coinGroup:AddChild(insertCoinBtn)

    -- 3. WoW Utility Shortcut Row (-5% AH, x20, Paste to Chat)
    local utilButtons = {
        { label = "-5% AH", action = "ah" },
        { label = "x20",    action = "x20" },
        { label = "Chat",   action = "chat" },
    }

    for _, util in ipairs(utilButtons) do
        local uBtn = AceGUI:Create("Button")
        uBtn:SetText("|cff33ff99" .. util.label .. "|r")
        uBtn:SetRelativeWidth(0.333)
        uBtn:SetHeight(28)
        uBtn:SetCallback("OnClick", function()
            local cur = formulaBox:GetText() or ""
            if util.action == "ah" then
                if justEvaluated and lastResult then
                    formulaBox:SetText(tostring(lastResult) .. "*0.95")
                elseif cur ~= "" then
                    formulaBox:SetText("(" .. cur .. ")*0.95")
                end
                justEvaluated = false
                CalculateNow()
            elseif util.action == "x20" then
                if justEvaluated and lastResult then
                    formulaBox:SetText(tostring(lastResult) .. "*20")
                elseif cur ~= "" then
                    formulaBox:SetText("(" .. cur .. ")*20")
                end
                justEvaluated = false
                CalculateNow()
            elseif util.action == "chat" then
                local outVal = lastResult and tostring(lastResult) or cur
                if outVal ~= "" then
                    ChatFrame_OpenChat(outVal)
                end
            end
        end)
        win:AddChild(uBtn)
    end

    -- 4. Standard Keypad Buttons + g / s / c keys
    local isOperator = {
        ["C"] = true, ["("] = true, [")"] = true,
        ["/"] = true, ["*"] = true, ["-"] = true,
        ["+"] = true, ["<-"] = true, ["="] = true,
    }

    local buttons = {
        { "C", "(", ")", "/" },
        { "7", "8", "9", "*" },
        { "4", "5", "6", "-" },
        { "1", "2", "3", "+" },
        { "0", ".", "<-", "=" }
    }

    for _, row in ipairs(buttons) do
        for _, label in ipairs(row) do
            local btn = AceGUI:Create("Button")
            if label == "g" then
                btn:SetText("|cffffd700g|r")
            elseif label == "s" then
                btn:SetText("|cffc7c7cfs|r")
            elseif label == "c" then
                btn:SetText("|cffeda55fc|r")
            elseif isOperator[label] then
                btn:SetText("|cffeda55f" .. label .. "|r")
            else
                btn:SetText(label)
            end
            btn:SetRelativeWidth(0.25)
            btn:SetHeight(34)

            if btn.frame then
                local textObj = btn.frame:GetFontString()
                if textObj then
                    textObj:SetFontObject("GameFontNormalLarge")
                end
            end

            btn:SetCallback("OnClick", function()
                local cur = formulaBox:GetText() or ""
                if label == "C" then
                    formulaBox:SetText("")
                    resultLabel:SetText("0 ")
                    subLabel:SetText(" ")
                    lastResult = nil
                    justEvaluated = false
                elseif label == "<-" then
                    justEvaluated = false
                    formulaBox:SetText(cur:sub(1, math.max(0, #cur - 1)))
                elseif label == "=" then
                    CalculateNow()
                else
                    local isMathOp = (label == "+" or label == "-" or label == "*" or label == "/")
                    if justEvaluated then
                        justEvaluated = false
                        if isMathOp and lastResult then
                            formulaBox:SetText(tostring(lastResult) .. label)
                        else
                            formulaBox:SetText(label)
                            resultLabel:SetText("0 ")
                            subLabel:SetText(" ")
                            lastResult = nil
                        end
                    else
                        formulaBox:SetText(cur .. label)
                    end
                end
            end)
            win:AddChild(btn)
        end
    end

    self.window = win
end
