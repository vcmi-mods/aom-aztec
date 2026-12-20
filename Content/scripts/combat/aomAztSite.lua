-- Per-round effect of the sites summoned by Aztec god powers (see spells/aomAztSite.lua). Each site is settled once only, by the stack with the lowest id that carries it:
--   agave    Sacred Agave: friendly stacks within radius hexes each regain val health
--   pillar   Pillar of Tlaloc: hits the nearest enemy with a water strike for val damage
--   nest     Scorpion Nest: a stack of Emperor Scorpions (creature) appears beside the nest, number = val / health of one, for this battle
--   volcano  Mictlan Volcano: throws hits lava bombs at enemies within radius hexes, each landing on a random stack for val damage
--   corrupt  Corrupted Ground: enemies within radius hexes each take val damage; enemies dying in it rise as the side's Ash Wraiths at half their health (S5 summons, vanish after battle)
--   starfall Starfall: enemies within radius hexes each take val damage; chance% chance that a stack of Tzitzimime (creature) climbs out of the crater, total health = val x 2
-- Lasting Sites (hidden AOM_AZT_RELIC 1-3): friendly stacks within two hexes of a site get Defense +1 / +2 / +3 this round, and from Advanced regain 5% / 10% health each round;
--   at Expert, in the round the site vanishes, enemies within two hexes each take val damage once.
-- Rounds left are kept in addInfo.left: minus one after each settlement (the bonus is replaced), removed at 0.
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
-- S14: damage skips invulnerable and ghost stacks; summoned troops' entry animation is deferred, then refreshed; the Tzitzimitl crater chance uses Prediction; the carrier is re-applied with source OTHER
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function myTag(unit, x, y)
	local found = nil
	unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b)
		local s = b:getStacking() or ""
		if s:match("@" .. x .. "," .. y .. "$") then found = s end
		return false
	end)
	return found
end
local function siteHex(battle, x, y)
	for _, o in ipairs(battle:getAllObstacles()) do
		local p = o:getPosition()
		if p:getX() == x and p:getY() == y then return p end
	end
	return nil
end
local function enemiesNear(battle, side, x, y, r)
	return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() ~= side and not u:isTurret() and not u:isInvincible() and Az.unitDistance(u, x, y) <= r end)
end
local function hit(server, battle, u, val)
	local hp = math.min(val, u:getAvailableHealth())
	if hp <= 0 then return 0, 0 end
	local dealt, killed = server:damageUnit(battle, u, hp)      -- 2026-12-13 (QA14): return the actual damage from damageUnit
	return dealt or hp, killed or 0
end
local function spawn(server, battle, side, key, count, x, y, anim)
	if count <= 0 then return end
	local creature = LIBRARY:getCreatureByName(key)
	if creature == nil then return end
	local near = siteHex(battle, x, y)
	local pos = battle:getAvailableHex(creature, side, near)
	if not pos or not pos:isValid() then return end
	server:addUnit(battle, { count = count, type = creature, side = side, position = pos, summoned = true })
	local u = battle:getUnitByPos(pos, true)
	if Az.real(server) and u ~= nil and anim ~= "" then server:showBattleAnimation(battle, { { unit = u } }, anim, "", 1.0, true) end
	server:refreshBattleUnits(battle)
	if Az.real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SITE.description.3" }, replaceStrings = { creature:getNameTextID(count) }, replaceNumbers = { count } }) end
end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local x, y, kind = self.x, self.y, self.kind
	local tag = myTag(unit, x, y)
	if tag == nil then return end
	local side = unit:getSide()
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:unitID() < unit:unitID() end)) do
		if myTag(u, x, y) == tag then return end      -- not the leader
	end
	local val, r, anim, real = self.val or 0, self.radius or 2, self.animation or "", Az.real(server)
	local fx = {}
	if kind == "agave" then
		for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)) do
			if Az.unitDistance(u, x, y) <= r and not u:hasBonuses({ type = "SIEGE_WEAPON" }) and u:getFirstHPleft() < u:getMaxHealth() then
				server:healUnit(battle, u, val, ENUM.HealLevel.heal, ENUM.HealPower.permanent); fx[#fx + 1] = { unit = u }
			end
		end
		if real and #fx > 0 then
			if anim ~= "" then server:showBattleAnimation(battle, fx, anim, "", 1.0, true) end
			server:refreshBattleUnits(battle)
			server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SITE.description.1" }, replaceNumbers = { #fx, val } })
		end
	elseif kind == "pillar" then
		local best, bd = nil, 99
		for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() ~= side and not u:isTurret() and not u:isInvincible() end)) do
			local d = Az.unitDistance(u, x, y)
			if d < bd or (d == bd and best and u:unitID() < best:unitID()) then best, bd = u, d end
		end
		if best then
			local name = best:getCreature():getNameTextID(best:getCount())
			if real and anim ~= "" then server:showBattleAnimation(battle, { { unit = best } }, anim, "", 1.0, true) end
			local hp, killed = hit(server, battle, best, val)
			if real then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SITE.description.2" }, replaceStrings = { name }, replaceNumbers = { hp, killed } }) end
		end
	elseif kind == "nest" then
		local c = LIBRARY:getCreatureByName(self.creature)
		if c then spawn(server, battle, side, self.creature, math.max(1, math.floor(val / math.max(1, c:getMaxHealth()))), x, y, anim) end
	elseif kind == "volcano" then
		for i = 1, (self.hits or 3) do
			local list = enemiesNear(battle, side, x, y, r)
			if #list == 0 then break end
			local u = list[server:rngInt(1, #list)]
			local name = u:getCreature():getNameTextID(u:getCount())
			if real and anim ~= "" then server:showBattleAnimation(battle, { { unit = u } }, anim, "", 1.0, true) end
			local hp, killed = hit(server, battle, u, val)
			if real then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SITE.description.4" }, replaceStrings = { name }, replaceNumbers = { hp, killed } }) end
		end
	elseif kind == "corrupt" or kind == "starfall" then
		local raised = 0
		for _, u in ipairs(enemiesNear(battle, side, x, y, r)) do
			fx[#fx + 1] = { unit = u }
		end
		if real and #fx > 0 and anim ~= "" then server:showBattleAnimation(battle, fx, anim, "", 1.0, true) end
		for _, f in ipairs(fx) do
			local u = f.unit
			local per = u:getMaxHealth()
			local name = u:getCreature():getNameTextID(u:getCount())
			local hp, killed = hit(server, battle, u, val)
			if real then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SITE.description.5" }, replaceStrings = { name }, replaceNumbers = { hp, killed } }) end
			if kind == "corrupt" and killed > 0 and not u:isClone() and not u:copy():isSummoned() then raised = raised + killed * per end
		end
		if kind == "corrupt" and raised > 0 then
			local c = LIBRARY:getCreatureByName(self.creature)
			if c then spawn(server, battle, side, self.creature, math.max(1, math.floor(raised / 2 / math.max(1, c:getMaxHealth()))), x, y, "aom/azt/fx/stAshRise.json") end
		elseif kind == "starfall" and (self.chance or 0) > 0 and server:rngInt(1, 100) <= Az.boosted(unit, self.chance) then
			local c = LIBRARY:getCreatureByName(self.creature)
			if c then spawn(server, battle, side, self.creature, math.max(1, math.floor(val * 2 / math.max(1, c:getMaxHealth()))), x, y, "") end
		end
	end
	-- Lasting Sites
	local relic = Az.relicLevel(battle, side)
	local left = (self.left or 1) - 1
	if relic > 0 then
		local heal = (relic >= 3) and 10 or ((relic >= 2) and 5 or 0)
		for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)) do
			if Az.unitDistance(u, x, y) <= 2 and not u:hasBonuses({ type = "SIEGE_WEAPON" }) then
				server:addUnitBonus(battle, u, { type = "PRIMARY_SKILL", subtype = "defence", val = relic + u:getBonusesValue({ type = "AOM_AZT_RELIC_ARMOR" }),
					duration = ENUM.BonusDuration.nTurns, turns = 1, sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.additiveValue, stacking = "aomAztRelicAura" }, false)
				if heal > 0 and u:getFirstHPleft() < u:getMaxHealth() then
					server:healUnit(battle, u, math.max(1, math.floor(u:getMaxHealth() * heal / 100)), ENUM.HealLevel.heal, ENUM.HealPower.permanent)
				end
			end
		end
		if left <= 0 and relic >= 3 then
			local list = enemiesNear(battle, side, x, y, 2)
			if real and #list > 0 then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SITE.description.6" }, replaceNumbers = { #list, val } }) end
			for _, u in ipairs(list) do hit(server, battle, u, val) end
		end
	end
	-- Rounds left minus one
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:getSide() == side end)) do
		local mine = u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == tag end)
		if mine:size() > 0 then
			local b = mine:getBonus(1)
			server:removeUnitBonuses(battle, u, mine)
			if left > 0 and u:isAlive() then
				server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztSite", val = val, duration = ENUM.BonusDuration.oneBattle, hidden = true,
					sourceType = ENUM.BonusSource.other, stacking = tag,
					addInfo = { kind = kind, x = x, y = y, radius = r, animation = anim, left = left, creature = self.creature or "", hits = self.hits or 1, chance = self.chance or 0 } }, true)
			end
		end
	end
	if real then server:refreshBattleUnits(battle) end
end

return Script
