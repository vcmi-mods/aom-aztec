-- Parting Spikes (Wild Chaneque): when it dies it leaves a spike trap on the spot (the original chaneque's Parting Spikes). Invisible to the enemy; stepping on it hurts, and it disappears once triggered;
-- damage = the power of the spell aomAztSpikeTrigger, with spell power from the stack's number at battle start (1 per 2 creatures, at least 1). Lasts turns rounds (-1 = whole battle).
local Base = require("combat/combatScript")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local TRAP, TRIGGER = "aom-aztec:aomAztSpikeTrap", "aom-aztec:aomAztSpikeTrigger"
local ANIM = "aom/azt/fx/obSpikes.json"

function Script:onDeath(server, battle, unit, other)
	if unit:isGhost() or unit:isAlive() or unit:isClone() then return end
	if not server:rollCombatAbility(battle, unit, Az.boosted(unit, self.val or 100)) then return end      -- S14: the chance uses Prediction
	local spell = LIBRARY:getSpellByName(TRAP)
	if spell == nil then return end
	local hex = unit:getPosition()
	for _, o in ipairs(battle:getObstaclesOnPos(hex, false)) do
		local s = o:getSpell()
		if s and s:getJsonKey() == spell:getJsonKey() then return end
	end
	server:addObstacle(battle, {
		pos = hex, obstacleType = ENUM.ObstacleType.spellCreated, spell = spell,
		casterSpellPower = math.max(1, math.floor(unit:getBaseAmount() / 2)), spellLevel = 0, casterSide = unit:getSide(),
		turnsRemaining = self.turns or -1, hidden = true, passable = true, nativeVisible = false, trap = false,
		removeOnTrigger = true, trigger = TRIGGER, minimalDamage = 0,
		appearSound = "", appearAnimation = ANIM, animation = ANIM, removalAnimation = "", customSize = { hex }
	})
	server:appendLog(battle, { append = { "core.bonus.AOM_AZT_EXTRA.description.6" },
		replaceStrings = { unit:getCreature():getNameTextID(2) }, replaceNumbers = { 1 } })
end

return Script
