-- Burst (Smoke Maquizcoatl): when it dies, the enemies around it are poisoned (the original poison; immunity follows the spell's own rules). Runs after rebirth (priority 100).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onDeath(server, battle, unit, other)
	if unit:isGhost() or unit:isAlive() then return end
	local spell = LIBRARY:getSpellByName(self.spell or "poison")
	if spell == nil then return end
	local side, seen, victims = unit:getSide(), {}, {}
	local hexes = unit:getSurroundingHexes()
	for i = 1, hexes:size() do
		local v = battle:getUnitByPos(hexes:at(i), true)
		if v and v:isAlive() and v:getSide() ~= side and not seen[v:unitID()] and not v:isInvincible() then
			seen[v:unitID()] = true victims[#victims + 1] = v
		end
	end
	if #victims == 0 then return end
	if not server.describeChanges or server:describeChanges() then
		server:castSpell(battle, unit, spell, victims, 0)
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_EXTRA.description.5" },
			replaceStrings = { unit:getCreature():getNameTextID(2) }, replaceNumbers = { #victims } })
	end
end

return Script
