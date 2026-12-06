-- The "watching" part of Smoking Mirror (Tezcatlipoca, S7): a global hidden script given to every stack in the mod settings. When a spell cast by a hero hits a stack,
-- it is recorded on the hidden AOM_AZT_MIRROR_SEEN of the whole side opposite the caster (stacking = "mirror:spell", only the latest kept). Only spells cast by heroes are recorded, not by creatures.
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onSpellHit(server, battle, unit, caster, payload)
	local spell = payload.spell
	if caster ~= nil or spell == nil or spell:isCreatureAbility() or spell:isSpecial() then return end
	local key = spell:getJsonKey()
	if key:match("aomAztMirror$") then return end
	-- The casting side: positive spells are on the same side as the beneficiary, all others on the opposite side
	local casterSide = unit:getSide()
	if not spell:isPositive() then casterSide = (unit:getSide() == ENUM.BattleSide.attacker) and ENUM.BattleSide.defender or ENUM.BattleSide.attacker end
	local tag = "mirror:" .. key
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() ~= casterSide end)) do
		local old = u:getBonuses({ type = "AOM_AZT_MIRROR_SEEN" })
		local same = false
		old:filter(function(b) if b:getStacking() == tag then same = true end return false end)
		if not same then
			if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
			server:addUnitBonus(battle, u, { type = "AOM_AZT_MIRROR_SEEN", val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
				sourceType = ENUM.BonusSource.other, hidden = true, stacking = tag }, false)
		end
	end
end

return Script
