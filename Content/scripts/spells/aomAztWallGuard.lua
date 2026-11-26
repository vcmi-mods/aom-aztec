-- Wall Guard (Builder Giant): patch of the engine's spells/catapult (appended to the patches of core:catapult in scripts.json).
-- In sieges, while the defending side has a living stack carrying AOM_AZT_WALLGUARD (put on by the Builder Giant at battle start for a few rounds, see combat/aomAztWallGuard.lua),
-- siege shots fired by stacks (catapult, cyclops, ancient giant and so on all use this effect) cannot damage the walls and are wasted; the hero's Earthquake (mass cast) is not affected.
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local GUARD = "AOM_AZT_WALLGUARD"

local function guarded(battle, side)
	local ok, list = pcall(function()
		return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() ~= side and u:hasBonuses({ type = GUARD }) end)
	end)
	return ok and #list > 0 and list[1] or nil
end

function Script:apply(mechanics, server, target)
	local attacker = mechanics:getUnitCaster()
	if attacker ~= nil and not mechanics:isMassive() then
		local guard = guarded(mechanics:getBattle(), attacker:getSide())
		if guard ~= nil then
			server:appendLog(mechanics:getBattle(), { append = { "core.bonus." .. GUARD .. ".description.100001" },
				replaceStrings = { guard:getCreature():getNameTextID(2), attacker:getCreature():getNameTextID(attacker:getCount()) } })
			return
		end
	end
	return Base.apply(self, mechanics, server, target)
end

return Script
