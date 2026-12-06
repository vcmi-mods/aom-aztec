-- Corruption (put on the target by the Soul Guide's Abyssal Torch, see aomAztHex; hidden): when these enemies die from attacks, val% of the lost health is recorded as "ash",
-- on every living stack of the corrupting side (the other side) (hidden counter AOM_AZT_ASH, not lost whoever dies); at the end of this action,
-- for every full Ash Wraith's health of ash, one Ash Wraith joins that side: merged into the Ash Wraiths that side already summoned, or a new stack. Summoned, vanish after battle.
-- Summoning happens in onActionFinished (checklist: addUnit and removeUnit cannot run in the middle of an attack).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local ASH = "AOM_AZT_ASH"
local ASH_CREATURE = "aom-aztec:aomAztAsh"
local ASH_FX = "aom/azt/fx/stAshRise.json"

local function real(server) return not server.describeChanges or server:describeChanges() end
local function other(side) return side == 0 and 1 or 0 end

local function sideUnits(battle, side)
	return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)
end

local function stored(units)
	local v = 0
	for _, u in ipairs(units) do v = math.max(v, u:getBonusesValue({ type = ASH })) end
	return v
end

local function store(server, battle, units, value)
	for _, u in ipairs(units) do
		local old = u:getBonuses({ type = ASH })
		if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
		if value > 0 then
			server:addUnitBonus(battle, u, { type = ASH, val = value, valueType = ENUM.BonusValueType.baseNumber,
				duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, hidden = true }, false)
		end
	end
end

function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	local e = self:ownEntry(unit, payload)
	if e == nil or (e.killed or 0) <= 0 or unit:isClone() or unit:copy():isSummoned() then return end
	local side = other(unit:getSide())
	local units = sideUnits(battle, side)
	if #units == 0 then return end
	local gain = math.floor(e.killed * unit:getMaxHealth() * (self.val or 30) / 100)
	if gain > 0 then store(server, battle, units, stored(units) + gain) end
end

function Script:onActionFinished(server, battle, unit, actor)
	local side = other(unit:getSide())
	local units = sideUnits(battle, side)
	local have = stored(units)
	if have <= 0 then return end
	local creature = LIBRARY:getCreatureByName(ASH_CREATURE)
	if creature == nil then return end
	local n = math.floor(have / creature:getMaxHealth())
	if n < 1 then return end
	store(server, battle, units, have - n * creature:getMaxHealth())
	-- Ash Wraiths summoned by that side are still on the field: merge them into one stack (remove the old one and place the combined number on the spot)
	local key = creature:getJsonKey()
	local old = battle:getUnitsIf(function(u)
		return u:isAlive() and u:getSide() == side and u:getCreature():getJsonKey() == key and u:copy():isSummoned()
	end)
	local pos, count = nil, n
	if #old > 0 then
		pos, count = old[1]:getPosition(), n + old[1]:getCount()
		server:removeUnit(battle, old[1])
	else
		pos = battle:getAvailableHex(creature, side)
		if not pos or not pos:isValid() then return end
	end
	server:addUnit(battle, { count = count, type = creature, side = side, position = pos, summoned = true })
	local u = battle:getUnitByPos(pos, true)
	if real(server) and u ~= nil then server:showBattleAnimation(battle, { { unit = u } }, ASH_FX, "", 1.0, true) end
	server:refreshBattleUnits(battle)
	server:appendLog(battle, { append = { "core.bonus.AOM_AZT_CORRUPT.description.100002" }, replaceStrings = { creature:getNameTextID(n) }, replaceNumbers = { n } })
end

return Script
