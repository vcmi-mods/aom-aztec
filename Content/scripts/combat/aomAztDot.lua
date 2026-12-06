-- Bleeding (put on the target by the Star Butterfly's Star Blade, see aomAztHex): takes val damage at the start of each round.
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() or unit:isInvincible() then return end
	local hp = math.min(self.val or 0, unit:getAvailableHealth())
	if hp <= 0 then return end
	local name = unit:getCreature():getNameTextID(unit:getCount())
	if not server.describeChanges or server:describeChanges() then
		server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/stBleed.json", "", 1.0, true)
	end
	local _, killed = server:damageUnit(battle, unit, hp)
	server:appendLog(battle, { append = { "core.bonus.AOM_AZT_BLEED.description.100002" }, replaceStrings = { name }, replaceNumbers = { hp, killed or 0 } })
end

return Script
