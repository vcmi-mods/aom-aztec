-- Idol (Idol Chaneque): if it did not move during the previous round, ranged damage +val% this round. Active from battle start; lost on moving, and restored only after standing still for a whole round.
-- The visible marker AOM_AZT_IDOL only displays it; the bonus is a hidden PERCENTAGE_DAMAGE_BOOST (ranged, stacking group aomAztIdol).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MOVED, SHOW, STACK = "AOM_AZT_IDOL_MOVED", "AOM_AZT_IDOL", "aomAztIdol"

local function mine(unit)
	return unit:getBonuses({ type = "PERCENTAGE_DAMAGE_BOOST" }):filter(function(b) return b:getStacking() == STACK end)
end

function Script:root(server, battle, unit)
	if not unit:isAlive() or unit:hasBonuses({ type = SHOW }) then return end
	local d = ENUM.BonusDuration.oneBattle
	server:addUnitBonus(battle, unit, { type = "PERCENTAGE_DAMAGE_BOOST", subtype = "damageTypeRanged", val = self.val or 30,
		duration = d, sourceType = ENUM.BonusSource.other, stacking = STACK, hidden = true }, false)
	server:addUnitBonus(battle, unit, { type = SHOW, val = self.val or 30, valueType = ENUM.BonusValueType.baseNumber,
		duration = d, sourceType = ENUM.BonusSource.other }, false)
	if not server.describeChanges or server:describeChanges() then      -- S12 audit: animation and battle log when standing still takes effect
		server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/stHeroize.json", "", 1.0, true)
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus." .. SHOW .. ".description.100001" }, replaceStrings = { unit:getCreature():getNameTextID(unit:getCount()) }, replaceNumbers = { self.val or 30 } })
	end
end

function Script:unroot(server, battle, unit)
	local b = mine(unit)
	if b:size() > 0 then server:removeUnitBonuses(battle, unit, b) end
	local s = unit:getBonuses({ type = SHOW })
	if s:size() > 0 then server:removeUnitBonuses(battle, unit, s) end
end

function Script:onBattleStart(server, battle, unit) self:root(server, battle, unit) end

function Script:onBeforeMove(server, battle, unit)
	self:unroot(server, battle, unit)
	if not unit:hasBonuses({ type = MOVED }) then
		server:addUnitBonus(battle, unit, { type = MOVED, val = 1, valueType = ENUM.BonusValueType.baseNumber,
			duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, hidden = true }, false)
	end
end

function Script:onRoundStart(server, battle, unit)
	local m = unit:getBonuses({ type = MOVED })
	if m:size() > 0 then server:removeUnitBonuses(battle, unit, m) return end      -- Moved during the previous round: no bonus this round
	self:root(server, battle, unit)
end

return Script
