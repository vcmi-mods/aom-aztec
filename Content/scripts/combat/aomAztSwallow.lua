-- Earth Monster (Coatlicue, S7): stacks swallowed by Tlaltecuhtli carry this script (they cannot act, cannot retaliate, take -100% damage, for one round);
-- at the start of the next round they are spat back where they were, take val damage, and these statuses are removed.
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local all = unit:getBonuses({}):filter(function(b) return b:getStacking() == "aomAztSwallow" end)
	if all:size() > 0 then server:removeUnitBonuses(battle, unit, all) end
	local name = unit:getCreature():getNameTextID(unit:getCount())
	if Az.real(server) then server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/spEarthSpit.json", "", 1.0, true) end
	local hp = unit:isInvincible() and 0 or math.min(self.val or 0, unit:getAvailableHealth())      -- S14: invulnerable stacks take no damage
	local killed = 0
	if hp > 0 then killed = select(2, server:damageUnit(battle, unit, hp)) or 0 end
	if Az.real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SWALLOW.description.1" }, replaceStrings = { name }, replaceNumbers = { hp, killed } }) end
end

return Script
