-- Coyote Lullaby (Huehuecoyotl, S7): sleeping stacks carry this script; being attacked wakes them (removes every bonus with stacking aomAztSleep).
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function wake(server, battle, unit)
	local all = unit:getBonuses({}):filter(function(b) return b:getStacking() == "aomAztSleep" end)
	if all:size() == 0 then return end
	server:removeUnitBonuses(battle, unit, all)
	if Az.real(server) then      -- Animation (S12 audit): woken up, stars over the head
		server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/stStun.json", "", 1.0, true)
		server:refreshBattleUnits(battle)
	end
	if Az.real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SLEEP.description.1" }, replaceStrings = { unit:getCreature():getNameTextID(unit:getCount()) } }) end
end
function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	if unit:isAlive() then wake(server, battle, unit) end
end
function Script:onSpellHit(server, battle, unit, caster, payload)
	if unit:isAlive() and payload.spell and payload.spell:isDamage() then wake(server, battle, unit) end
end

return Script
