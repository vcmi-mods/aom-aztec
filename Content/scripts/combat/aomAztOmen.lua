-- Death Omen (Death Owl): the engine's own Death Stare (combat/deathStare), only on humanoid enemies (the original Death Owl's Death Omen only works on human units).
-- Humanoids are recognised by the collection's type marker KAD_HUMANOID (kad-mechanics); without kad-mechanics the marker does not exist and it works on every target (checked with pcall).
local Base = require("battleEvent/deathStare")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function humanoid(u)
	local ok, has = pcall(function() return u:hasBonuses({ type = "KAD_HUMANOID" }) end)
	if not ok then return true end
	return has
end

function Script:killsIn(server, battle, unit, other, payload)
	if other == nil or not humanoid(other) then return nil end
	return Base.killsIn(self, server, battle, unit, other, payload)
end

return Script
