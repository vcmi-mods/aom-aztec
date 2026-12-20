-- Rising Serpents (S7, under Coatlicue): anacondas burst out of empty hexes next to enemies, each one a separate stack (aom-aztec:aomAztAnaconda, summoned, gone after battle).
--   Number of anacondas = 2 + Spell Power / 6 (at most "maxStacks", default 5), placed first beside enemy ranged stacks, then beside the enemies nearest to the own side;
--   number in each = Spell Power x "perPower" (2 at Basic, 3 at Expert); lasts "turns" rounds (+1 with major-god affinity).
--   Anacondas do not move and only bite adjacent enemies; when attacked or hurt by a spell the whole stack vanishes (combat/aomAztSnake.lua).
local Base = require("spells/spellEffect")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function freeHexNear(battle, unit, creature, side, used)
	local around = unit:getSurroundingHexes()
	for i = 1, around:size() do
		local h = around:at(i)
		local k = h:getX() .. "," .. h:getY()
		if h:isValid() and not used[k] and battle:isAccessibleForNewUnit(h, creature, side) then used[k] = true return h end
	end
	return nil
end

function Script:applicableGeneral(mechanics, problem) return true end
function Script:applicableTarget(mechanics, problem, target) return true end

function Script:apply(mechanics, server, target)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local creature = LIBRARY:getCreatureByName(self.creature or "aom-aztec:aomAztAnaconda")
	if creature == nil then return end
	local power = math.max(1, mechanics:getEffectPower())
	local stacks = math.min(self.maxStacks or 5, 2 + math.floor(power / 6) + (Az.favoured(self, mechanics) and 1 or 0))
	local count = math.max(1, math.floor(mechanics:applySpecificSpellBonus(power * (self.perPower or 2))))
	local turns = (self.turns or 3) + (Az.favoured(self, mechanics) and 1 or 0)
	local enemies = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() ~= side and not u:isTurret() end)
	table.sort(enemies, function(a, b)
		local sa, sb = a:isShooter() and 1 or 0, b:isShooter() and 1 or 0
		if sa ~= sb then return sa > sb end
		return a:unitID() < b:unitID()
	end)
	local used, placed = {}, {}
	local real = Az.real(server)
	for _, e in ipairs(enemies) do
		if #placed >= stacks then break end
		local h = freeHexNear(battle, e, creature, side, used)
		if h then
			server:addUnit(battle, { count = count, type = creature, side = side, position = h, summoned = true })
			local u = battle:getUnitByPos(h, true)
			if u then
				server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztSnake", val = 1, duration = ENUM.BonusDuration.oneBattle, hidden = true,
					sourceType = ENUM.BonusSource.other, stacking = "aomAztSnake", addInfo = { left = turns } }, false)
				placed[#placed + 1] = { unit = u }
			end
		end
	end
	if real and #placed > 0 then
		if self.animation then server:showBattleAnimation(battle, placed, self.animation, "", 1.0, true) end
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SNAKE.description.1" }, replaceNumbers = { #placed, count } })
	end
end

return Script
