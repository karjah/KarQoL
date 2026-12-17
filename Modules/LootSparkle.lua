local KarQoL = LibStub("AceAddon-3.0"):GetAddon("KarQoL", true) or LibStub("AceAddon-3.0"):GetAddon("KarUtils")
local LootSparkle = KarQoL:NewModule("LootSparkle", "AceEvent-3.0")

local defaults = {
	profile = {
		enabled = false,
		corpseSparkleOutline = false,
		floatingLootIcons = false,
		boostParticleDensity = false,
	},
}

local STARS = {
	{ x = 0, y = 4, sz = 36, dur = 2.6, pDur = 0.65 },
	{ x = -14, y = -6, sz = 24, dur = 3.2, pDur = 0.85 },
	{ x = 15, y = -4, sz = 26, dur = 2.9, pDur = 0.70 },
	{ x = 3, y = -15, sz = 20, dur = 3.5, pDur = 0.90 },
}

local STARS = {
	{ x = 0, y = 4, sz = 36, dur = 2.6, pDur = 0.65 },
	{ x = -14, y = -6, sz = 24, dur = 3.2, pDur = 0.85 },
	{ x = 15, y = -4, sz = 26, dur = 2.9, pDur = 0.70 },
	{ x = 3, y = -15, sz = 20, dur = 3.5, pDur = 0.90 },
}

local function UpdateSparkle(unit, show)
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)

	if not plate then return end
    	local uf = plate.UnitFrame
	if uf and uf.SoftTargetFrame then
		uf.SoftTargetFrame:SetAlpha(0)
	end

	if not show then
		if plate.karSparkle then plate.karSparkle:Hide() end
		return
	end

	if not plate.karSparkle then
		local f = CreateFrame("Frame", nil, plate)
		f:SetSize(64, 64)
		f:SetPoint("CENTER", 0, -25)
		plate.karAnims = {}
		for i, s in ipairs(STARS) do
			local tex = f:CreateTexture(nil, "OVERLAY")
			tex:SetSize(s.sz, s.sz)
			tex:SetPoint("CENTER", s.x, s.y)
			tex:SetTexture("Interface\\Cooldown\\star4")
			tex:SetBlendMode("ADD")
			tex:SetVertexColor(1, 0.85, 0.2, 1)
			local ag = tex:CreateAnimationGroup()
			ag:SetLooping("REPEAT")
			local rot = ag:CreateAnimation("Rotation")
			rot:SetDegrees(i % 2 == 0 and 360 or -360)
			rot:SetDuration(s.dur)
			local pOut = ag:CreateAnimation("Alpha")
			pOut:SetOrder(1)
			pOut:SetFromAlpha(1)
			pOut:SetToAlpha(0.15)
			pOut:SetDuration(s.pDur)
			local pIn = ag:CreateAnimation("Alpha")
			pIn:SetOrder(2)
			pIn:SetFromAlpha(0.15)
			pIn:SetToAlpha(1)
			pIn:SetDuration(s.pDur)
			plate.karAnims[i] = ag
		end
		plate.karSparkle = f
	end
	plate.karSparkle:Show()
	for _, ag in ipairs(plate.karAnims) do ag:Play() end
end

function LootSparkle:OnInitialize()
	self.db = KarQoL:EnsureDB():RegisterNamespace("LootSparkle", defaults)
	self:SetEnabledState(self.db.profile.enabled)
	self.savedCVars = {}
	KarQoL:RegisterModuleOptions("LootSparkle", {
		type = "group",
		name = "Loot Sparkle",
		desc = "Highlights nearby herbs, chests, and corpses with 2D sparkles and soft-target icons.",
		category = "loot",
		order = 35,
		args = {
			enabled = {
				type = "toggle",
				name = "Enable Loot Sparkle",
				order = 1,
				width = "full",
				get = function() return self.db.profile.enabled end,
				set = function(_, v) self.db.profile.enabled = v; if v then self:Enable() else self:Disable() end end,
			},
			floatingLootIcons = {
				type = "toggle",
				name = "Floating Herb & Loot Sparkles",
				order = 2,
				width = "full",
				disabled = function() return not self.db.profile.enabled end,
				get = function() return self.db.profile.floatingLootIcons end,
				set = function(_, v) self.db.profile.floatingLootIcons = v; self:ApplyWorldCVars() end,
			},
			boostParticleDensity = {
				type = "toggle",
				name = "High Particle Density",
				order = 3,
				width = "full",
				disabled = function() return not self.db.profile.enabled end,
				get = function() return self.db.profile.boostParticleDensity end,
				set = function(_, v) self.db.profile.boostParticleDensity = v; self:ApplyWorldCVars() end,
			},
		},
	})
end

function LootSparkle:OnEnable()
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "ApplyWorldCVars")
	self:RegisterEvent("NAME_PLATE_UNIT_ADDED")
	self:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
	self:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED")
	self:ApplyWorldCVars()
end

function LootSparkle:OnDisable()
	self:UnregisterAllEvents()
	self:RestoreWorldCVars()
end

function LootSparkle:NAME_PLATE_UNIT_ADDED(_, unit)
	if self.db.profile.enabled and unit and UnitCanAttack("player", unit) == false then
		UpdateSparkle(unit, true)
	end
end

function LootSparkle:NAME_PLATE_UNIT_REMOVED(_, unit)
	UpdateSparkle(unit, false)
end

function LootSparkle:PLAYER_SOFT_INTERACT_CHANGED()
	UpdateSparkle("softinteract", self.db.profile.enabled)
end

local ICON_CVARS = {
	SoftTargetInteract = "3",
	SoftTargetInteractRange = "45",
	SoftTargetIconInteract = "1",
	SoftTargetIconGameObject = "1",
	SoftTargetNameplateInteract = "1",
}

function LootSparkle:SetSafeCVar(name, value)
	if not (C_CVar and C_CVar.SetCVar) then return end
	if self.savedCVars[name] == nil then
		self.savedCVars[name] = C_CVar.GetCVar(name)
	end
	pcall(C_CVar.SetCVar, name, tostring(value))
end

function LootSparkle:RestoreSingleCVar(name)
	if self.savedCVars[name] ~= nil and C_CVar and C_CVar.SetCVar then
		pcall(C_CVar.SetCVar, name, self.savedCVars[name])
		self.savedCVars[name] = nil
	end
end

function LootSparkle:RestoreWorldCVars()
	for name in pairs(self.savedCVars) do
		self:RestoreSingleCVar(name)
	end
end

function LootSparkle:ApplyWorldCVars()
	local cfg = self.db.profile
	if not cfg.enabled then
		self:RestoreWorldCVars()
		return
	end
	for k, v in pairs(ICON_CVARS) do
		if cfg.floatingLootIcons then
			self:SetSafeCVar(k, v)
		else
			self:RestoreSingleCVar(k)
		end
	end
	if cfg.boostParticleDensity then
		self:SetSafeCVar("particleDensity", "80")
	else
		self:RestoreSingleCVar("particleDensity")
	end
end