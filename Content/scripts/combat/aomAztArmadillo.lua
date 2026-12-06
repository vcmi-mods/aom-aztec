-- Siege Armadillo (S8, Yu 2026-11-24: a special summon of the heroized forms): ability on the four heroized forms.
-- In sieges (the town has walls and this stack attacks), at battle start each heroized stack summons val Siege Armadillos beside it (summoned, leave after battle), which ram the walls with their own breaching ability.
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onBattleStart(server, battle, unit, other)
	if not unit:isAlive() or unit:copy():isSummoned() or unit:isClone() then return end
	if not battle:hasFortifications() or unit:getSide() ~= ENUM.BattleSide.attacker then return end
	local c = LIBRARY:getCreatureByName("aom-aztec:aomAztAyotochtli")
	if c == nil then return end
	local pos = battle:getAvailableHex(c, unit:getSide(), unit:getPosition())
	if not pos or not pos:isValid() then return end
	local n = math.max(1, self.val or 1)
	server:addUnit(battle, { count = n, type = c, side = unit:getSide(), position = pos, summoned = true })
	if Az.real(server) then
		local a = battle:getUnitByPos(pos, true)
		if a then server:showBattleAnimation(battle, { { unit = a } }, "aom/azt/fx/spSnakeIn.json", "", 1.0, true) end
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_PROMO.description.2" }, replaceStrings = { unit:getCreature():getNameTextID(2), c:getNameTextID(n) }, replaceNumbers = { n } })
	end
end

return Script
