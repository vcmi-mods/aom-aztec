-- Restorative Chomp (the axolotl summoned by Kamina, Yu 2026-11-25, after the axolotl's Restorative Chomp in the game): after attacking, heals val% of the damage dealt to the adjacent friendly stack with the lowest health ratio (no resurrection; nothing if no friend is wounded).
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function real(server) return not server.describeChanges or server:describeChanges() end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not unit:isAlive() or not payload or payload.isCounter then return end
	local dmg = 0
	for _, t in ipairs(payload.targets or {}) do
		if t.unit and battle:isHostile(unit, t.unit) then dmg = dmg + (t.damage or 0) end
	end
	local amount = math.floor(dmg * (self.val or 50) / 100)
	if amount <= 0 then return end
	local best, ratio = nil, 1
	local around = unit:getSurroundingHexes()
	for i = 1, around:size() do
		local u = battle:getUnitByPos(around:at(i), true)
		if u and u:isAlive() and not u:isGhost() and not battle:isHostile(unit, u) and u:unitID() ~= unit:unitID() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) then
			local r = u:getFirstHPleft() / math.max(1, u:getMaxHealth())
			if r < ratio then best, ratio = u, r end
		end
	end
	if best == nil then return end
	amount = math.min(amount, best:getMaxHealth() - best:getFirstHPleft())
	if amount <= 0 then return end
	if real(server) then server:showBattleAnimation(battle, { { unit = best } }, "aom/azt/fx/spChomp.json", "", 1.0, true) end      -- The original axolotl restore_chomp (deferred, S14: animation first, then the heal)
	local restored = server:healUnit(battle, best, amount, ENUM.HealLevel.heal, ENUM.HealPower.permanent) or 0      -- 2026-12-13 (QA14): use the amount actually restored by healUnit
	server:refreshBattleUnits(battle)
	if real(server) and restored > 0 then
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_CHOMP.description.1" }, replaceStrings = { best:getCreature():getNameTextID(2) }, replaceNumbers = { restored } })
	end
end

return Script
