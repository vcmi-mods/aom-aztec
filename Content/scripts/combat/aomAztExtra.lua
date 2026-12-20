-- Extra damage (Firefeather Archer's Fire Feather, Sunblaze Cipactli's Sunblaze, Netherfire Guide's Netherfire, Ocelot Warrior's Ambush): after attacking, each enemy hit takes another val% of this damage.
-- addInfo:
--   school  element ("fire"): targets immune to that school take nothing; physical damage if absent
--   marked  the target must carry this marker for the extra damage (Netherfire only on targets corrupted with AOM_AZT_CORRUPT)
--   once    true = only on the first active attack of each battle (Ambush; retaliations and second strikes do not count)
--   log     which line of AOM_AZT_EXTRA the battle log uses: 1 fire, 2 netherfire, 3 ambush
local Base = require("battleEvent/battleEvent")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local USED = "AOM_AZT_AMBUSH_USED"

local P = require("lib/kadAiProxy")
-- S14: immunity checked in the four ways of the checklist (school, negative effect; invulnerable counts too, P.immune); friend or foe via battle:isHostile
local function immune(u, school) return P.immune(u, { school = school, negative = true }) end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets then return end
	if self.once then
		if payload.isCounter or (payload.attackIndex or 0) > 0 or unit:hasBonuses({ type = USED }) then return end
		server:addUnitBonus(battle, unit, { type = USED, val = 1, valueType = ENUM.BonusValueType.baseNumber,
			duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, hidden = true }, false)
	end
	local total, hits = 0, {}
	for _, t in ipairs(payload.targets) do
		local u = t.unit
		if u and u:isAlive() and not u:isGhost() and battle:isHostile(unit, u) and (t.damage or 0) > 0 and not u:isInvincible()
			and (self.school == nil or not immune(u, self.school))
			and (self.marked == nil or u:hasBonuses({ type = self.marked })) then
			local hp = math.min(math.max(1, math.floor(t.damage * (self.val or 20) / 100)), u:getAvailableHealth())
			if hp > 0 then hits[#hits + 1] = { u = u, hp = hp } end
		end
	end
	-- Animation (S12 audit): fire extra damage uses the lava hit of Mictlan Volcano, physical (Ambush) uses bleeding; deferred, then the damage (round 182)
	if #hits > 0 and (not server.describeChanges or server:describeChanges()) then
		local fx, kills = {}, false
		for _, h in ipairs(hits) do fx[#fx + 1] = { unit = h.u }; if h.hp >= h.u:getAvailableHealth() then kills = true end end
		-- S16 (Yu: dummies killed by the Fire Feather extra damage stayed standing): when this hit kills the target it is not deferred, but plays after the hit animation of this attack,
		-- otherwise the hit and death animations overlap on the same stack and the end of the hit animation puts it back to standing
		server:showBattleAnimation(battle, fx, self.school == "fire" and "aom/azt/fx/spLavaHit.json" or "aom/azt/fx/stBleed.json", "", 1.0, not kills)
	end
	for _, h in ipairs(hits) do total = total + (server:damageUnit(battle, h.u, h.hp) or 0) end      -- 2026-12-13 (QA14): use the actual damage from damageUnit
	if total > 0 then
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_EXTRA.description." .. (self.log or 1) },
			replaceStrings = { unit:getCreature():getNameTextID(unit:getCount()) }, replaceNumbers = { total } })
	end
end

return Script
