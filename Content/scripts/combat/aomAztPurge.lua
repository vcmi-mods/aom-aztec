-- Butterfly Purge (Itzpapalotl, S7): marked enemies carry this script (suspended in the air: cannot act or retaliate); at the start of the next round they are destroyed, up to val health;
-- other enemy stacks of the same creature lose the same ratio, and that also counts toward val.
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local all = unit:getBonuses({}):filter(function(b) return b:getStacking() == "aomAztPurge" end)
	if all:size() > 0 then server:removeUnitBonuses(battle, unit, all) end
	if unit:isInvincible() then return end      -- S14: invulnerable stacks take no damage
	local cap = self.val or 0
	local total = unit:getAvailableHealth()
	if total <= 0 or cap <= 0 then return end
	local ratio = math.min(1, cap / total)
	local key, side = unit:getCreature():getJsonKey(), unit:getSide()
	local real = Az.real(server)
	if real then server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/spPurgeBlast.json", "", 1.0, true) end
	local name = unit:getCreature():getNameTextID(unit:getCount())
	local hp = math.min(cap, total)
	local dealt, killed = server:damageUnit(battle, unit, hp)      -- 2026-12-13 (QA14): lower the cap by the actual damage from damageUnit
	killed = killed or 0
	cap = cap - (dealt or hp)
	if real then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_PURGE.description.1" }, replaceStrings = { name }, replaceNumbers = { killed } }) end
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isInvincible() and u:getSide() == side and u:getCreature():getJsonKey() == key end)) do
		if cap <= 0 then break end
		local h = math.min(cap, math.floor(u:getAvailableHealth() * ratio))
		if h > 0 then
			local n2 = u:getCreature():getNameTextID(u:getCount())
			if real then server:showBattleAnimation(battle, { { unit = u } }, "aom/azt/fx/spPurgeBlast.json", "", 1.0, true) end
			local d2, k2 = server:damageUnit(battle, u, h)      -- 2026-12-13 (QA14): lower the cap by the actual damage
			k2 = k2 or 0
			cap = cap - (d2 or h)
			if real then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_PURGE.description.1" }, replaceStrings = { n2 }, replaceNumbers = { k2 } }) end
		end
	end
end

return Script
