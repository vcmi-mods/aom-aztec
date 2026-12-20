-- On-hit status (Aztec creatures): after attacking, puts one status on each enemy stack hit, lasting turns rounds (counted from the next round, so turns+1 is applied).
-- addInfo.effect:
--   melt     Searing Breath (Gold Maquizcoatl): Defense -val
--   fear     Intimidate (Shorn One): damage dealt -val%
--   bleed    Star Blade (Star Butterfly): at the start of each later round takes val% of this hit's damage (the battle script aomAztDot sits on the target)
--   stun     Tremor (Earth Cipactli, area = enemies around the target too), Starfall (Tzitzimitl): val% chance to stun, losing the next action; only on active attacks
--   corrupt  Abyssal Torch (all three Soul Guide forms): corrupts for turns rounds; when corrupted enemies die, souls% of the lost health becomes Ash Wraiths joining the attacker
--            (the battle script aomAztCorrupt sits on the target); chain = also corrupts one enemy stack next to the target (Bone-Chain Guide)
-- Hitting again with the same status only refreshes the rounds (the larger value is kept); it does not stack.
-- S14: immunity checked in the four ways of the checklist (P.immune: spell, school, negative effect, level; Intimidate also checks mind immunity); friend or foe via battle:isHostile (hypnotized stacks are not flipped);
--      the stun chance uses the CHANGECHANCE_BOOST of Prediction; old statuses are removed with P.removeExact, so markers of the same type from other scripts are not removed by mistake.
local Base = require("battleEvent/battleEvent")
local P = require("lib/kadAiProxy")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SHOW = { melt = "AOM_AZT_MELTED", fear = "AOM_AZT_FEAR", bleed = "AOM_AZT_BLEED", stun = "AOM_AZT_STUNNED", corrupt = "AOM_AZT_CORRUPT" }
local STACK = "aomAztHex_"
local FX = { melt = "aom/azt/fx/stMelt.json", fear = "aom/azt/fx/stFear.json", bleed = "aom/azt/fx/stBleed.json", stun = "aom/azt/fx/stStun.json", corrupt = "aom/azt/fx/stCorrupt.json" }

local function real(server) return not server.describeChanges or server:describeChanges() end

local KIND = { melt = { "PRIMARY_SKILL" }, fear = { "GENERAL_DAMAGE_PREMY" }, bleed = { "BATTLE_EVENT_TRIGGER" }, stun = { "NOT_ACTIVE", "NO_RETALIATION" }, corrupt = { "BATTLE_EVENT_TRIGGER" } }

--- Remove the two bonuses this status put on last time (effect and display); only this script's stacking group counts
local function fresh(server, battle, u, effect)
	local types = { SHOW[effect] }
	for _, k in ipairs(KIND[effect]) do types[#types + 1] = k end
	for _, t in ipairs(types) do
		local old = u:getBonuses({ type = t }):filter(function(b) return b:getStacking() == STACK .. effect end)
		if old:size() > 0 then P.removeExact(server, battle, u, old) end
	end
end

local function add(server, battle, u, effect, d)
	d.sourceType = ENUM.BonusSource.other
	d.stacking = STACK .. effect
	if d.duration == nil then d.duration = ENUM.BonusDuration.nTurns end
	server:addUnitBonus(battle, u, d, false)
end

local IMM = { melt = { school = "fire", negative = true }, fear = { negative = true, level = 1 }, bleed = { negative = true },
	stun = { negative = true, level = 1 }, corrupt = { negative = true } }
local function stunnable(u)
	return not u:hasBonuses({ type = "SIEGE_WEAPON" }) and not u:isTurret() and not P.immune(u, IMM.stun)
end
local function boosted(unit, base)
	local ok, v = pcall(function() return unit:getBonusesValue({ type = "CHANGECHANCE_BOOST" }) end)
	if not ok or type(v) ~= "number" or v < 0 then v = 0 end
	return math.min(100, math.floor(base * (100 + v) / 100))
end

--- Put the status on one enemy stack; returns whether it was applied
function Script:apply(server, battle, u, effect, hit)
	if not u or not u:isAlive() or u:isGhost() or u:isTurret() or u:hasBonuses({ type = "SIEGE_WEAPON" }) then return false end
	if P.immune(u, IMM[effect] or {}) then return false end
	if effect == "fear" and u:hasBonuses({ type = "MIND_IMMUNITY" }) then return false end
	local turns = (self.turns or 2) + 1
	local val = self.val or 0
	if effect == "melt" then
		fresh(server, battle, u, effect)
		add(server, battle, u, effect, { type = "PRIMARY_SKILL", subtype = "defence", val = -val, turns = turns, hidden = true })
		add(server, battle, u, effect, { type = SHOW[effect], val = val, valueType = ENUM.BonusValueType.baseNumber, turns = turns })
	elseif effect == "fear" then
		fresh(server, battle, u, effect)
		add(server, battle, u, effect, { type = "GENERAL_DAMAGE_PREMY", val = -val, turns = turns, hidden = true })
		add(server, battle, u, effect, { type = SHOW[effect], val = val, valueType = ENUM.BonusValueType.baseNumber, turns = turns })
	elseif effect == "bleed" then
		local per = math.max(1, math.floor((hit or 0) * val / 100))
		local old = u:getBonuses({ type = SHOW[effect] })
		for i = 1, old:size() do per = math.max(per, old:getBonus(i):getVal()) end
		fresh(server, battle, u, effect)
		add(server, battle, u, effect, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztDot", val = per, turns = turns, hidden = true })
		add(server, battle, u, effect, { type = SHOW[effect], val = per, valueType = ENUM.BonusValueType.baseNumber, turns = turns })
	elseif effect == "stun" then
		if not stunnable(u) then return false end
		fresh(server, battle, u, effect)
		-- Losing the next action: removed when its turn comes (stackGetsTurn); if the turn never comes, removed when turns run out (checklist: the H6 transfer pattern)
		local d = ENUM.BonusDuration.stackGetsTurn + ENUM.BonusDuration.nTurns
		add(server, battle, u, effect, { type = "NOT_ACTIVE", val = 0, valueType = ENUM.BonusValueType.baseNumber, duration = d, turns = 2, hidden = true })
		-- A stunned stack cannot retaliate either (same as the original Blind), nor retaliate against this hit: the after-attack script runs before the retaliation
		add(server, battle, u, effect, { type = "NO_RETALIATION", val = 0, valueType = ENUM.BonusValueType.baseNumber, duration = d, turns = 2, hidden = true })
		add(server, battle, u, effect, { type = SHOW[effect], val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = d, turns = 2 })
	elseif effect == "corrupt" then
		fresh(server, battle, u, effect)
		add(server, battle, u, effect, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztCorrupt", val = self.souls or 30, turns = turns, hidden = true })
		add(server, battle, u, effect, { type = SHOW[effect], val = self.souls or 30, valueType = ENUM.BonusValueType.baseNumber, turns = turns })
	end
	return true
end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets then return end
	local effect = self.effect
	if SHOW[effect] == nil then return end
	local function foe(v) return v and v:isAlive() and not v:isGhost() and battle:isHostile(unit, v) end
	local main = payload.targets[1] and payload.targets[1].unit
	local hitList = {}
	if effect == "stun" then
		if payload.isCounter or (payload.attackIndex or 0) > 0 or not foe(main) then return end
		if not server:rollAbility(battle, unit, boosted(unit, self.val or 0)) then return end
		local list = { main }
		if self.area then
			local seen = { [main:unitID()] = true }
			local hexes = main:getSurroundingHexes()
			for i = 1, hexes:size() do
				local v = battle:getUnitByPos(hexes:at(i), true)
				if foe(v) and not seen[v:unitID()] then seen[v:unitID()] = true list[#list + 1] = v end
			end
		end
		for _, u in ipairs(list) do if self:apply(server, battle, u, effect) then hitList[#hitList + 1] = u end end
	else
		for _, t in ipairs(payload.targets) do
			local u = t.unit
			if foe(u) and (t.damage or 0) > 0 and self:apply(server, battle, u, effect, t.damage) then hitList[#hitList + 1] = u end
		end
		if effect == "corrupt" and self.chain and foe(main) then
			local hexes = main:getSurroundingHexes()
			local pick = nil
			for i = 1, hexes:size() do
				local v = battle:getUnitByPos(hexes:at(i), true)
				if foe(v) and v:unitID() ~= main:unitID() then
					if not v:hasBonuses({ type = SHOW.corrupt }) then pick = v break end
					pick = pick or v
				end
			end
			if pick and self:apply(server, battle, pick, effect) then hitList[#hitList + 1] = pick end
		end
	end
	if #hitList == 0 then return end
	if real(server) then
		local fx = {}
		for _, u in ipairs(hitList) do fx[#fx + 1] = { unit = u } end
		server:showBattleAnimation(battle, fx, self.animation or FX[effect], "", 1.0, true)
	end
	server:refreshBattleUnits(battle)
	server:appendLog(battle, { append = { "core.bonus." .. SHOW[effect] .. ".description.100001" },      -- S14: battle log keys get +100000 so they do not clash with status values
		replaceStrings = { hitList[1]:getCreature():getNameTextID(hitList[1]:getCount()) }, replaceNumbers = { #hitList } })
end

return Script
