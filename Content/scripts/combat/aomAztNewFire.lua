-- New Fire Ceremony (skill of the Aztec commander Kamina after Magic Empowerment, Yu 2026-11-25): once per battle, after the side's first stack is wiped out, at the start of the next round every other stack regains val% health (val% of the stack's full total health, no resurrection).
-- Written like Twilight Valor (the Norse Rune Smith): at round start, counts the side's stacks wiped out (not summoned stacks, clones or war machines); if more than at battle start, the fire is lit; once lit, it is recorded on the commander (AOM_AZT_NEWFIRE).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local FIRE, SEEN = "AOM_AZT_NEWFIRE", "AOM_AZT_NEWFIRE_SEEN"
local function real(server) return not server.describeChanges or server:describeChanges() end
local function fallen(battle, side)
	return battle:getUnitsIf(function(u)
		return u:getSide() == side and u:isDead() and not u:isTurret() and not u:copy():isSummoned() and not u:isClone() and not u:hasBonuses({ type = "SIEGE_WEAPON" })
	end)
end

function Script:onBattleStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	server:addUnitBonus(battle, unit, { type = SEEN, val = #fallen(battle, unit:getSide()) + 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
		sourceType = ENUM.BonusSource.other, stacking = "aomAztNewFireSeen", hidden = true }, false)
end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() or unit:hasBonuses({ type = FIRE }) then return end
	local side = unit:getSide()
	local dead = fallen(battle, side)
	if #dead + 1 <= unit:getBonusesValue({ type = SEEN }) then return end
	server:addUnitBonus(battle, unit, { type = FIRE, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
		sourceType = ENUM.BonusSource.other, hidden = true }, false)
	local pct, targets = self.val or 20, {}
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:hasBonuses({ type = "SIEGE_WEAPON" }) and not u:isTurret() end)) do
		local amount = math.floor(u:getMaxHealth() * u:getCount() * pct / 100)
		if amount > 0 then
			local restored = server:healUnit(battle, u, amount, ENUM.HealLevel.heal, ENUM.HealPower.permanent) or 0      -- 2026-12-13 (QA14): no animation for stacks at full health
			if restored > 0 then targets[#targets + 1] = { unit = u } end
		end
	end
	if real(server) and #targets > 0 then
		server:showBattleAnimation(battle, targets, "aom/azt/fx/spAgaveHeal.json", "PRAYER", 1.0, true)
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus." .. FIRE .. ".description.1" }, replaceStrings = { dead[#dead]:getCreature():getNameTextID(2) }, replaceNumbers = { pct } })
	end
end

return Script
