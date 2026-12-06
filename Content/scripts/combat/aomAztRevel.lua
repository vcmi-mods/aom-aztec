-- Endless Revelry (Centzon Totochtin): original "grows quickly in number by dealing damage". With each attack (retaliations included), val% of the damage dealt to living targets becomes new rabbits joining the stack,
-- which may exceed the number at battle start; the new ones vanish after battle (overheal + oneBattle, as in the engine's soulSteal). Not added while the Ring of Oblivion (HotA) is in play.
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SHARE = "AOM_AZT_REVEL_HP"

local function oblivion(unit)
	local ok, has = pcall(function() return unit:hasBonuses({ type = "HOTA_RING_OF_OBLIVION" }) end)
	return ok and has
end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not unit:isAlive() or not payload or oblivion(unit) then return end
	local dealt = 0
	for _, t in ipairs(payload.targets or {}) do
		if t.unit and battle:isHostile(unit, t.unit) and t.unit:isLiving() then dealt = dealt + (t.damage or 0) end
	end
	if dealt <= 0 then return end
	-- Fractions of a rabbit are kept in a hidden counter for next time
	local pool = unit:getBonusesValue({ type = SHARE }) + math.floor(dealt * (self.val or 30) / 100)
	local hp = unit:getMaxHealth()
	local n = math.floor(pool / hp)
	local old = unit:getBonuses({ type = SHARE })
	if old:size() > 0 then server:removeUnitBonuses(battle, unit, old) end
	if pool - n * hp > 0 then
		server:addUnitBonus(battle, unit, { type = SHARE, val = pool - n * hp, valueType = ENUM.BonusValueType.baseNumber,
			duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, hidden = true }, false)
	end
	if n <= 0 then return end
	if (not server.describeChanges or server:describeChanges()) then server:showBattleAnimation(battle, { { unit = unit } }, "aom/azt/fx/spAgaveHeal.json", "", 1.0, true) end      -- Animation (S12 audit): the green glow of pulque
	local _, raised = server:healUnit(battle, unit, n * hp, ENUM.HealLevel.overheal, ENUM.HealPower.oneBattle)
	server:refreshBattleUnits(battle)
	server:appendLog(battle, { append = { "core.bonus.AOM_AZT_EXTRA.description.8" },
		replaceStrings = { unit:getCreature():getNameTextID(2) }, replaceNumbers = { raised or n } })
end

return Script
