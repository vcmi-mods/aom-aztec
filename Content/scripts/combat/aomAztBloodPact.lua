-- Blood Pact god power (Huitzilopochtli, S7): stacks under Blood Pact carry this script, addInfo.left = rounds left; minus one at the start of each round, and at 0 the whole stack dies (as in the original).
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local left = (self.left or 1) - 1
	local mine = unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomAztBloodPact" end)
	if mine:size() > 0 then server:removeUnitBonuses(battle, unit, mine) end
	if left > 0 then
		server:addUnitBonus(battle, unit, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztBloodPact", val = 1, duration = ENUM.BonusDuration.oneBattle, hidden = true,
			sourceType = ENUM.BonusSource.other, stacking = "aomAztBloodPact", addInfo = { left = left } }, false)
		return
	end
	local name = unit:getCreature():getNameTextID(unit:getCount())
	local n = unit:getCount()
	if Az.real(server) then server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/spBloodDeath.json", "", 1.0, true) end
	server:damageUnit(battle, unit, unit:getAvailableHealth())
	if Az.real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_BLOODPACT.description.1" }, replaceStrings = { name }, replaceNumbers = { n } }) end
end

return Script
