-- Sites summoned by Aztec god powers (nest, agave, pillar, volcano): the core obstacle plus three things
--   Major-god affinity: when the casting hero's major god is in the "gods" list, it stays "extraTurns" (default 1) more rounds (consistent with aomAztSite)
--   "ownHalf": true can only be placed on our half of the battlefield
--   Lasting Sites: stays 1 / 1 / 2 more rounds (consistent with aomAztSite)
local Base = require("spells/obstacle")
local Sac = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:applicableTarget(mechanics, problem, target)
	for _, dest in ipairs(target) do
		if not dest.hex or not dest.hex:isValid() then
			problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
			return false
		end
		if self.ownHalf then
			local x, attacker = dest.hex:getX(), mechanics:getCasterSide() == ENUM.BattleSide.attacker
			if (attacker and x > 8) or (not attacker and x < 8) then
				problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
				return false
			end
		end
	end
	return Base.applicableTarget(self, mechanics, problem, target)
end

function Script:apply(mechanics, server, target)
	local plain = self.turnsRemaining
	if plain and plain > 0 then
		local extra = (Sac.favoured(self, mechanics) and (self.extraTurns or 1) or 0) + Sac.relicExtra(mechanics:getBattle(), mechanics:getCasterSide(), self.earth)
		self.turnsRemaining = plain + extra
	end
	Base.apply(self, mechanics, server, target)
	self.turnsRemaining = plain
end

return Script
