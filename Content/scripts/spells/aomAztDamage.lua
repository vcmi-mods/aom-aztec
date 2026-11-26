-- Damage effect of Aztec god powers: same as the core damage.
-- The config also takes "filter" (see aomAztCommon.passes, e.g. "notFlying": hail does not hit flyers) and "mass" ("enemy" = all enemies on the field, ignoring the chosen hex).
local Base = require("spells/damage")
local Sac = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:damageForTarget(targetIndex, mechanics, unit)
	return Base.damageForTarget(self, targetIndex, mechanics, unit)
end

function Script:isValidTarget(mechanics, unit)
	if self.filter and not Sac.passes(self.filter, unit) then return false end
	return Base.isValidTarget(self, mechanics, unit)
end

function Script:transformTarget(mechanics, aimPoint, spellTarget)
	if self.mass then return Sac.massTarget(self, mechanics, self.mass) end
	return Base.transformTarget(self, mechanics, aimPoint, spellTarget)
end

return Script
