-- Escorted Captives (basic skill of the Aztec commander Kamina, Yu 2026-11-25): at battle start, for every per (10) captives in the army, all troops get Defense +1, up to +max (3).
-- Captives (aom-aztec:aomAztCaptive) go into battle with the hero, so the captives on the field at battle start are counted; war machines get nothing.
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SHOW = "AOM_AZT_ESCORT"
local function real(server) return not server.describeChanges or server:describeChanges() end

function Script:onBattleStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local side, n = unit:getSide(), 0
	local units = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)
	for _, u in ipairs(units) do
		local key = u:getCreature():getJsonKey()
		if key:match("aomAztCaptive$") then n = n + u:getCount() end
	end
	local lv = math.min(self.max or 3, math.floor(n / math.max(1, self.per or 10)))
	if lv <= 0 then return end
	local fx = {}
	for _, u in ipairs(units) do
		if not u:hasBonuses({ type = "SIEGE_WEAPON" }) then
			fx[#fx + 1] = { unit = u }
			server:addUnitBonus(battle, u, { type = "PRIMARY_SKILL", subtype = "primarySkill.defence", val = lv, valueType = ENUM.BonusValueType.baseNumber,
				duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, stacking = "aomAztEscort", hidden = true }, false)
			server:addUnitBonus(battle, u, { type = SHOW, val = lv, valueType = ENUM.BonusValueType.baseNumber,
				duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, stacking = "aomAztEscortShow" }, false)
		end
	end
	if real(server) then
		if #fx > 0 then server:showBattleAnimation(battle, fx, "aom/azt/fx/stDevotion.json", "", 1.0, true) end      -- The original teixiptla devotion (Fire of Devotion)
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus." .. SHOW .. ".description.100001" }, replaceNumbers = { n, lv } })
	end
end

return Script
