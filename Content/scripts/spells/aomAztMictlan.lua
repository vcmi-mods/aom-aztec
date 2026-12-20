-- Gate of the Dead (Aztec Grail spell, S11, Yu 2026-11-25): the gate of the underworld opens, the Lord of Mictlan (aom-aztec:aomAztMictlan, summoned) comes to the side, fights "turns" rounds and returns to the underworld;
--   meanwhile the whole enemy army is corrupted by the breath of Mictlan for "turns" rounds: "souls"% of the health of enemies dying while corrupted becomes the side's Ash Wraiths (like the Soul Guide's Abyssal Torch, combat/aomAztCorrupt.lua).
--   Number of Lords = Spell Power x "perPower" health converted, at least 1 (same formula as the Gate of the Nine Worlds and core summoning); castable once per battle (if any of the side's stacks, dead ones included, carries AOM_AZT_MICTLAN it cannot be cast again).
--   The Lord cannot be dispersed and leaves when its time is up (kind = mictlan in combat/aomAztSnake.lua).
--   Escorts coming with the Lord ("escort": Death Owls and Tzitzimime, Yu 2026-11-25): each converted from "share"% of the Lord's health budget, likewise cannot be dispersed and return to the underworld with the Lord (kind = escort).
--   On casting, a full-screen animation plays first ("screen", like the Norse Gate of the Nine Worlds); the Lord and escorts land after it.
local Base = require("spells/spellEffect")
local Az = require("spells/aomAztCommon")
local Hex = require("combat/aomAztHex")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SEEN = "AOM_AZT_MICTLAN"

function Script:applicableGeneral(mechanics, problem)
	local side = mechanics:getCasterSide()
	for _, u in ipairs(mechanics:getBattle():getUnitsIf(function(u) return u:getSide() == side end)) do
		if u:getBonusesValue({ type = SEEN }) > 0 then
			problem:addGeneric(mechanics)
			return false
		end
	end
	return true
end
function Script:applicableTarget(mechanics, problem, target) return true end

function Script:apply(mechanics, server, target)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local creature = LIBRARY:getCreatureByName(self.creature or "aom-aztec:aomAztMictlan")
	if creature == nil then return end
	local real = Az.real(server)
	local power = math.max(1, mechanics:getEffectPower())
	local budget = mechanics:applySpecificSpellBonus(power * (self.perPower or 20))
	local count = math.max(1, math.floor(budget / math.max(1, creature:getMaxHealth())))
	local turns = self.turns or 3
	-- Marker: once per battle
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)) do
		server:addUnitBonus(battle, u, { type = SEEN, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
			sourceType = ENUM.BonusSource.other, hidden = true }, false)
	end
	-- Full-screen animation: hex 8 of the bottom row (y = 10) (full-screen image 820x1012, battlefield in the top-left corner)
	if real and self.screen then
		local arr = battle:getAllPossibleHexes()
		for i = 1, arr:size() do
			local h = arr:at(i)
			-- The full-screen animation is not deferred: the Lord and escorts appear only after it finishes (on purpose, noted in the S14 check)
			if h:getY() == 10 and h:getX() == 8 then server:showBattleAnimation(battle, { { hex = h } }, self.screen, "", 1.0, false) break end
		end
	end
	-- The Lord
	local hex = battle:getAvailableHex(creature, side)
	if hex and hex:isValid() then
		server:addUnit(battle, { count = count, type = creature, side = side, position = hex, summoned = true })
		local u = battle:getUnitByPos(hex, true)
		if u then
			server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztSnake", val = 1, duration = ENUM.BonusDuration.oneBattle, hidden = true,
				sourceType = ENUM.BonusSource.other, stacking = "aomAztSnake", addInfo = { left = turns, kind = "mictlan" } }, false)
			server:addUnitBonus(battle, u, { type = SEEN, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
				sourceType = ENUM.BonusSource.other, hidden = true }, false)
			if real and self.animation then server:showBattleAnimation(battle, { { unit = u } }, self.animation, "", 1.0, true) end
		end
	end
	-- Escorts: Death Owls and Tzitzimime
	local escorts = {}
	for _, e in ipairs(self.escort or {}) do
		local c = LIBRARY:getCreatureByName(e.creature)
		if c then
			local n = math.max(1, math.floor(budget * (e.share or 50) / 100 / math.max(1, c:getMaxHealth())))
			local h = battle:getAvailableHex(c, side)
			if h and h:isValid() then
				server:addUnit(battle, { count = n, type = c, side = side, position = h, summoned = true })
				local eu = battle:getUnitByPos(h, true)
				if eu then
					server:addUnitBonus(battle, eu, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztSnake", val = 1, duration = ENUM.BonusDuration.oneBattle, hidden = true,
						sourceType = ENUM.BonusSource.other, stacking = "aomAztSnake", addInfo = { left = turns, kind = "escort" } }, false)
					server:addUnitBonus(battle, eu, { type = SEEN, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
						sourceType = ENUM.BonusSource.other, hidden = true }, false)
					if real and self.animation then server:showBattleAnimation(battle, { { unit = eu } }, self.animation, "", 1.0, true) end
					table.insert(escorts, c:getNameTextID(n))
				end
			end
		end
	end
	-- Corrupt the whole enemy army
	local hex2 = setmetatable({ turns = turns, souls = self.souls or 50, val = 0 }, { __index = Hex })
	local n = 0
	for _, e in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() ~= side and not u:isTurret() end)) do
		if hex2:apply(server, battle, e, "corrupt") then n = n + 1 end
	end
	if real then
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus." .. SEEN .. ".description.1" }, replaceStrings = { creature:getNameTextID(count) }, replaceNumbers = { count, n } })
		if #escorts >= 2 then
			server:appendLog(battle, { append = { "core.bonus." .. SEEN .. ".description.2" }, replaceStrings = { escorts[1], escorts[2] } })
		end
	end
end

return Script
