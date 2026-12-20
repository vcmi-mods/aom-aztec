-- The "power" part of sites summoned by Aztec god powers (S7): the look and blocking of the site are placed separately by aomAztObstacle; here the place and values are recorded.
-- Puts a hidden battle script combat/aomAztSite on every stack of the casting side (one stacking per cast); at each round start the stack with the lowest id settles it once (kinds: see there).
-- val = spell value (Spell Power x power + levelPower, with major-god affinity) x "factor"; lasts "turns" rounds, one more with major-god affinity, and 1 / 1 / 2 more with Lasting Sites (consistent with the obstacle).
local Base = require("spells/spellEffect")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:applicableGeneral(mechanics, problem) return true end
function Script:applicableTarget(mechanics, problem, target) return true end

function Script:apply(mechanics, server, target)
	local hex = nil
	for _, dest in ipairs(target) do
		if dest.hex and dest.hex:isValid() then hex = dest.hex break end
	end
	if hex == nil then return end
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local val = math.floor(mechanics:applySpecificSpellBonus(mechanics:getEffectValue()) * (self.factor or 1))
	if val <= 0 then return end
	local turns = (self.turns or mechanics:getEffectDuration()) + (Az.favoured(self, mechanics) and (self.extraTurns or 1) or 0) + Az.relicExtra(battle, side, self.earth)
	if not server:describeChanges() then
		-- AI trial: with only the script put on, the value would not change and it would never be cast; here "roughly what it is worth" is converted into one equivalent change (never kept on the real battlefield)
		local times = math.max(1, math.floor(turns / 2))
		local best, bd = nil, 99
		for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() ~= side and not u:isTurret() end)) do
			local d = Az.unitDistance(u, hex:getX(), hex:getY())
			if d < bd then best, bd = u, d end
		end
		if self.kind == "agave" then
			for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)) do
				if Az.unitDistance(u, hex:getX(), hex:getY()) <= (self.radius or 2) then server:healUnit(battle, u, val * times, ENUM.HealLevel.heal, ENUM.HealPower.permanent) end
			end
		elseif best then
			server:damageUnit(battle, best, math.min(val * times, best:getAvailableHealth()))
		end
		return
	end
	local tag = mechanics:getSpell():getJsonKey() .. "@" .. hex:getX() .. "," .. hex:getY()
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)) do
		server:addUnitBonus(battle, u, {
			type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztSite", val = val,
			duration = ENUM.BonusDuration.oneBattle, hidden = true,
			sourceType = ENUM.BonusSource.other, stacking = tag,      -- S14: source OTHER (with a spell source without a level, right-clicking the stack reads the level name out of range)
			addInfo = { kind = self.kind, x = hex:getX(), y = hex:getY(), radius = self.radius or 2, animation = self.animation or "",
				left = turns, creature = self.creature or "", hits = self.hits or 1, chance = self.chance or 0 }
		}, true)
	end
end

return Script
