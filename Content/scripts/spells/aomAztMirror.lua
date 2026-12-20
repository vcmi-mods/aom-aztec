-- Smoking Mirror (Tezcatlipoca, S7): takes the spell most recently cast this battle by the enemy hero (that hit a stack) and casts it again on the chosen stack at this spell's casting level and duration
-- (damage spells use the casting hero's power; major-god affinity: damage +25%, statuses last one more round) (positive spells target own stacks, negative and damage spells target enemies; the target's immunities apply as usual). Recording: see combat/aomAztMirrorWatch.lua.
local Base = require("spells/spellEffect")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function seen(battle, side)
	local key = nil
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)) do
		u:getBonuses({ type = "AOM_AZT_MIRROR_SEEN" }):filter(function(b)
			local s = b:getStacking() or ""
			if s:sub(1, 7) == "mirror:" then key = s:sub(8) end
			return false
		end)
		if key then return key end
	end
	return nil
end

function Script:applicableGeneral(mechanics, problem)
	if seen(mechanics:getBattle(), mechanics:getCasterSide()) then return true end
	problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
	return false
end
function Script:applicableTarget(mechanics, problem, target)
	local key = seen(mechanics:getBattle(), mechanics:getCasterSide())
	local spell = key and LIBRARY:getSpellByName(key)
	if spell == nil then problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget) return false end
	for _, dest in ipairs(target) do
		local u = dest.unit or (dest.hex and dest.hex:isValid() and mechanics:getBattle():getUnitByPos(dest.hex, true)) or nil
		if u then
			local mine = u:getSide() == mechanics:getCasterSide()
			if (spell:isPositive() and not mine) or (not spell:isPositive() and mine) then
				problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget) return false
			end
		end
	end
	return true
end

function Script:apply(mechanics, server, target)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local key = seen(battle, side)
	local spell = key and LIBRARY:getSpellByName(key)
	if spell == nil then return end
	local list = {}
	for _, dest in ipairs(target) do
		local u = dest.unit or (dest.hex and dest.hex:isValid() and battle:getUnitByPos(dest.hex, true)) or nil      -- When the target carries only a hex, find the stack by the hex
		if u and u:isAlive() then list[#list + 1] = u end
	end
	if #list == 0 then return end
	if not Az.real(server) then
		-- AI trial: applySpellEffects has no effect in the trial, so the value would always be zero and it would never be cast; converted into one equivalent change instead (never kept on the real battlefield)
		local lvl = math.max(1, math.floor(spell:getCost(mechanics:getEffectLevel()) / 6))
		for _, u in ipairs(list) do
			if spell:isPositive() then
				server:addUnitBonus(battle, u, { type = "PRIMARY_SKILL", subtype = "primarySkill.attack", val = 2 + lvl, duration = ENUM.BonusDuration.nTurns, turns = 2,
					sourceType = ENUM.BonusSource.spellEffect, valueType = ENUM.BonusValueType.additiveValue }, false)
			else
				server:damageUnit(battle, u, math.min(u:getAvailableHealth(), lvl * 40 + mechanics:getEffectPower() * 10))
			end
		end
		return
	end
	local casters = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)
	if #casters == 0 then return end
	if spell:isDamage() then
		-- Damage spells use the casting hero's power (power is zero when a creature casts): base power x Spell Power + level power
		local lv = mechanics:getEffectLevel()
		local v = spell:getBasePower() * mechanics:getEffectPower() + spell:getLevelPower(lv)
		if Az.favoured(self, mechanics) then v = math.floor(v * 1.25) end
		server:castSpell(battle, casters[1], spell, list, v)
	else
		server:applySpellEffects(battle, casters[1], spell, list, mechanics:getEffectLevel(), math.max(1, mechanics:getEffectDuration()) + (Az.favoured(self, mechanics) and 1 or 0), false)
	end
	if Az.real(server) then server:appendLog(battle, { append = { "core.bonus.AOM_AZT_MIRROR_SEEN.description.1" }, replaceStrings = { spell:getNameTextID() } }) end
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
--- Texts copy the engine defaults: on a unit "Cast X on Y" (core.genrltxt.27), when it cannot be cast "Select spell target" (23); on a hex "Cast X" (26); damage and healing estimates are appended as usual.
local HOVER_CURSOR = {
	["aom-aztec:aomAztMirror"] = { "aomAztCursorSummon", "creature" },
}
local baseDescribe = Script.describeTargetStep
function Script:describeTargetStep(mechanics, partialTarget, hoveredHex)
	local spell = mechanics:getSpell()
	local entry = HOVER_CURSOR[spell:getJsonKey()]
	if entry == nil or #partialTarget ~= 0 or hoveredHex == nil or not hoveredHex:isValid() or mechanics:isMassive() then
		if baseDescribe ~= nil then return baseDescribe(self, mechanics, partialTarget, hoveredHex) end
		return nil
	end
	local spellName = spell:getNameTextID()
	if entry[2] == "creature" then
		local battle = mechanics:getBattle()
		local unit = battle:getUnitByPos(hoveredHex, true) or battle:getUnitByPos(hoveredHex, false)
		local names = { spellName }
		if unit ~= nil then table.insert(names, unit:getCreature():getNameTextID(unit:getCount())) end
		return {
			cursor = entry[1],
			text = { append = { "core.genrltxt.27" }, replaceStrings = names },
			blockedText = { append = { "core.genrltxt.23" } },
			healthGainTextID = "vcmi.battleWindow.healValuePreview"
		}
	end
	return {
		cursor = entry[1],
		text = { append = { "core.genrltxt.26" }, replaceStrings = { spellName } },
		healthGainTextID = "vcmi.battleWindow.healValuePreview"
	}
end

return Script
