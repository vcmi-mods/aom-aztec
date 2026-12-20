-- Trail of Corruption (Ash Wraith): after moving, each enemy stack next to where it stops takes val x the stack's number in damage.
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterMove(server, battle, unit, other, payload)
	if not unit:isAlive() then return end
	local seen, total, hit = {}, 0, {}
	local dmg = (self.val or 2) * unit:getCount()
	local hexes = unit:getSurroundingHexes()
	for i = 1, hexes:size() do
		local v = battle:getUnitByPos(hexes:at(i), true)
		if v and v:isAlive() and not v:isGhost() and battle:isHostile(unit, v) and not seen[v:unitID()] and not v:isInvincible() then
			seen[v:unitID()] = true hit[#hit + 1] = v
		end
	end
	if #hit == 0 then return end
	if not server.describeChanges or server:describeChanges() then
		local fx = {}
		for _, v in ipairs(hit) do fx[#fx + 1] = { unit = v } end
		server:showBattleAnimation(battle, fx, "aom/azt/fx/stSpread.json", "", 1.0, true)
	end
	for _, v in ipairs(hit) do
		local d = math.min(dmg, v:getAvailableHealth())
		if d > 0 then total = total + (server:damageUnit(battle, v, d) or 0) end      -- 2026-12-13 (QA14): use the actual damage from damageUnit
	end
	if total > 0 then      -- 2026-12-13 (QA14): no battle log line for 0 damage
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_EXTRA.description.7" },
			replaceStrings = { unit:getCreature():getNameTextID(unit:getCount()) }, replaceNumbers = { total } })
	end
end

return Script
