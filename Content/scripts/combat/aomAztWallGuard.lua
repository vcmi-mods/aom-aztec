-- Wall Guard (Builder Giant): when defending a town, AOM_AZT_WALLGUARD is put on at battle start for val rounds; meanwhile siege shots of enemy stacks cannot damage the walls (spells/aomAztWallGuard.lua).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local GUARD = "AOM_AZT_WALLGUARD"

function Script:onBattleStart(server, battle, unit)
	if not unit:isAlive() or not battle:hasFortifications() or unit:getSide() ~= ENUM.BattleSide.defender then return end
	if unit:hasBonuses({ type = GUARD }) then return end
	-- nTurns drops by one at the end of this round: val rounds = round 1 to round val
	server:addUnitBonus(battle, unit, { type = GUARD, val = self.val or 3, valueType = ENUM.BonusValueType.baseNumber,
		duration = ENUM.BonusDuration.nTurns, turns = self.val or 3, sourceType = ENUM.BonusSource.other }, false)
	if not server.describeChanges or server:describeChanges() then      -- S12 audit: animation and battle log for Wall Guard at battle start
		server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/spPillarLand.json", "", 1.0, true)
		server:appendLog(battle, { append = { "core.bonus." .. GUARD .. ".description.100002" }, replaceStrings = { unit:getCreature():getNameTextID(unit:getCount()) }, replaceNumbers = { self.val or 3 } })
	end
	server:refreshBattleUnits(battle)
end

return Script
