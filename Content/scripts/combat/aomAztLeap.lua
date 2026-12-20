-- Leap Attack (Jaguar Pouncer): when it moved before attacking in this action, the enemies around the target take val% of this hit (retaliations and second strikes do not count).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MOVED = "AOM_AZT_LEAP_MOVED"

function Script:onBeforeMove(server, battle, unit, other, payload)
	if not unit:isAlive() or unit:hasBonuses({ type = MOVED }) then return end
	server:addUnitBonus(battle, unit, { type = MOVED, val = 1, valueType = ENUM.BonusValueType.baseNumber,
		duration = ENUM.BonusDuration.nTurns, turns = 1, sourceType = ENUM.BonusSource.other, hidden = true }, false)
end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or payload.isCounter or (payload.attackIndex or 0) > 0 or payload.ranged then return end
	if not unit:hasBonuses({ type = MOVED }) then return end
	local main = payload.targets and payload.targets[1]
	if not main or not main.unit or (main.damage or 0) <= 0 then return end
	local seen, total = { [unit:unitID()] = true }, 0
	for _, t in ipairs(payload.targets) do if t.unit then seen[t.unit:unitID()] = true end end      -- Stacks already hit by this attack do not count again
	local hp = math.max(1, math.floor(main.damage * (self.val or 50) / 100))
	local hexes, hits = main.unit:getSurroundingHexes(), {}
	for i = 1, hexes:size() do
		local v = battle:getUnitByPos(hexes:at(i), true)
		if v and v:isAlive() and not v:isGhost() and battle:isHostile(unit, v) and not seen[v:unitID()] and not v:isInvincible() then
			seen[v:unitID()] = true; hits[#hits + 1] = v
		end
	end
	if #hits > 0 and (not server.describeChanges or server:describeChanges()) then      -- Animation (S12 audit): splashed enemies bleed
		local fx = {}
		for _, v in ipairs(hits) do fx[#fx + 1] = { unit = v } end
		server:showBattleAnimation(battle, fx, "aom/azt/fx/stBleed.json", "", 1.0, true)
	end
	for _, v in ipairs(hits) do
		local d = math.min(hp, v:getAvailableHealth())
		if d > 0 then total = total + (server:damageUnit(battle, v, d) or 0) end      -- 2026-12-13 (QA14): use the actual damage from damageUnit
	end
	if total > 0 then
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_EXTRA.description.4" },
			replaceStrings = { unit:getCreature():getNameTextID(unit:getCount()) }, replaceNumbers = { total } })
	end
end

function Script:onActionFinished(server, battle, unit, other)
	if other == nil or other:unitID() ~= unit:unitID() then return end
	local old = unit:getBonuses({ type = MOVED })
	if old:size() > 0 then server:removeUnitBonuses(battle, unit, old) end
end

return Script
