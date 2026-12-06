-- Damage over time of Aztec god powers: the battle script put on by the effect of the spell aomAztSpellDot. Takes val damage at the start of each round (addInfo.school is the element; stacks immune to that school take none).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local P = require("lib/kadAiProxy")
-- S14: immunity checked by the checklist (school, negative effect, invulnerable, P.immune), same as aomAztExtra
local function immune(u, school) return P.immune(u, { school = school, negative = true }) end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() or unit:isGhost() then return end
	local school = self.school or "fire"
	if immune(unit, school) then return end
	local hp = math.min(self.val or 0, unit:getAvailableHealth())
	if hp <= 0 then return end
	local name = unit:getCreature():getNameTextID(unit:getCount())
	if (not server.describeChanges or server:describeChanges()) then      -- Animation (S12 audit): fire uses the lava hit, others use the corruption hit
		server:showBattleAnimation(battle, { { unit = unit } }, school == "fire" and "aom/azt/fx/spLavaHit.json" or "aom/azt/fx/spCorruptHit.json", "", 1.0, true)
	end
	local _, killed = server:damageUnit(battle, unit, hp)
	if not server.describeChanges or server:describeChanges() then
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SPELLDOT.description." .. (school == "fire" and "1" or "2") }, replaceStrings = { name }, replaceNumbers = { hp, killed or 0 } })
	end
end

return Script
