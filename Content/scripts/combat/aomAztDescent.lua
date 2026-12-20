-- Flower War (S7): this hidden script sits in the specialty of Aztec heroes and is inherited by the whole army. On each side the stack with the lowest id settles it for the whole army (each event only once).
--   Descent (reworked in S16, Yu: captives take a slot, so this faction is balanced by frequent Descents): at battle start and at the start of each round, if the army has captives, captives are spent so that one Aztec stack
--         is possessed by the hero's major god (hidden AOM_AZT_GOD 1-3) and replaced by avatars (Sun / Night / Wind) for 3 rounds; when they expire they turn back by the remaining health ratio. At most once per round.
--         Who can be possessed: the side's Aztec units (except captives, avatars, summoned stacks, clones, commanders and war machines); heroized stacks (Eagle Warrior, Cihuacoatl, Iztaccihuatl,
--         Popocatepetl) cost only half the captives. Exchanged by value: avatars = stack value x 1.25 / value of one avatar (rounded), and the stack must be worth at least one avatar.
--         Cost = avatars x health of one avatar / 20 captives (rounded up), halved for heroized stacks. Among the affordable stacks, the one whose value grows the most is chosen.
--         A stack cannot change its look during battle: like Fenrir's Inferno wolves, the original stack is removed and avatars not marked as summoned are placed on the spot; after a Descent neither side can flee or surrender,
--         and before the enemy is wiped out the avatars are turned back first (enemies carry role = watch), so the original troops are what returns to the army after battle.
--   Flowery Glory (racial skill one, hidden AOM_AZT_GLORY 1-3): 20 / 35 / 50% fewer captives; avatars fight 0 / 1 / 1 more round; at Expert, avatars get Morale +1.
--   Treasure of Tenochtitlan (S11 combination artifact, hidden AOM_AZT_TREASURE): Descents cost another 25% less, avatars fight 1 more round.
--     Synergies: Leadership (AOM_AZT_GLORY_LEAD) gives all troops Morale +1 in the round of a Descent; Lasting Sites (AOM_AZT_GLORY_RELIC) makes Descents of heroized stacks within two hexes of a site cost another 25% less.
--   Unique hero specialties (hidden AOM_AZT_SPEC):
--     1 Huitzilopochtli "Fifth Sun": the first Descent of each battle costs no captives and avatars fight 1 more round; at battle start all troops get Attack +1 for every 20 captives in the army (up to +5).
--     2 Tezcatlipoca "Smoking Mirror": at battle start an obsidian image of the side's strongest stack appears beside it (same creature, a third of the number, summoned), shattering when attacked or hit by a damage spell.
--     3 Quetzalcoatl "Tailwind": all troops Speed +2 for the first two rounds.
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MOD = "aom-aztec:"
local CAPTIVE = "aomAztCaptive"
local HEROIZED = { aomAztEagle = true, aomAztTlacaelel = true, aomAztIzta = true, aomAztPopo = true }
local AVATAR = { "aomAztAvatarSun", "aomAztAvatarNight", "aomAztAvatarWind" }
local HP_PER_CAPTIVE = 20
local VALUE_GAIN = 1.25

local function shortKey(u)
	local key = u:getCreature():getJsonKey()
	return key:match("([^:]+)$") or key
end
local function mySide(battle, side)
	return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)
end
local function hasTag(u, tag)
	return u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == tag end):size() > 0
end
--- The side's stack with the lowest id that carries this script
local function isLeader(battle, unit)
	for _, u in ipairs(mySide(battle, unit:getSide())) do
		if u:unitID() < unit:unitID() and hasTag(u, "aomAztDescent") then return false end
	end
	return true
end
local function addTrigger(server, battle, u, tag, info)
	server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztDescent", val = 1, duration = ENUM.BonusDuration.oneBattle, hidden = true,
		sourceType = ENUM.BonusSource.other, stacking = tag, addInfo = info }, false)
end
local function flag(server, battle, u, t)
	server:addUnitBonus(battle, u, { type = t, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
		sourceType = ENUM.BonusSource.other, hidden = true }, false)
end
local function flagged(battle, side, t)
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:getSide() == side end)) do
		if u:hasBonuses({ type = t }) then return true end
	end
	return false
end
--- Site positions (stacking of aomAztSite = "spell@x,y")
local function sites(battle, side)
	local out, seen = {}, {}
	for _, u in ipairs(mySide(battle, side)) do
		u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b)
			local x, y = (b:getStacking() or ""):match("@(%d+),(%d+)$")
			if x and not seen[x .. "," .. y] then seen[x .. "," .. y] = true out[#out + 1] = { tonumber(x), tonumber(y) } end
			return false
		end)
	end
	return out
end
local function nearSite(battle, u)
	for _, p in ipairs(sites(battle, u:getSide())) do
		if Az.unitDistance(u, p[1], p[2]) <= 2 then return true end
	end
	return false
end
local function standing(battle, side)
	return #battle:getUnitsIf(function(u)
		return u:isAlive() and u:getSide() == side and not u:isTurret() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) and not u:copy():isSummoned() and not u:isClone()
	end) > 0
end

--- Avatars turn back into the original troops (by the remaining health ratio): the original creature and number are kept in the hidden bonus AOM_AZT_BACK_EAGLE on the avatars (since S16 for all units: stacking = "aomAztBack@<creature>", val = number),
--- AOM_AZT_BACK_HP (total health of the avatars at the Descent)
local BACK = "AOM_AZT_BACK_EAGLE"
local function swapBack(server, battle, u)
	local back, count = nil, 0
	u:getBonuses({ type = BACK }):filter(function(b)
		local k = (b:getStacking() or ""):match("^aomAztBack@(.+)$")
		if k and b:getVal() > 0 then back, count = k, b:getVal() end
		return false
	end)
	if back == nil or not u:isAlive() then return false end
	local hp = math.max(1, u:getBonusesValue({ type = "AOM_AZT_BACK_HP" }))
	local c = math.max(1, math.min(count, math.ceil(count * u:getAvailableHealth() / hp)))
	local pos, side = u:getPosition(), u:getSide()
	-- Avatars leave: the original teixiptla transition dust; the stack is removed right after, so this one is not deferred and plays to the end (round 184)
	if Az.real(server) then server:showBattleAnimation(battle, { { unit = u } }, "aom/azt/fx/stTransition.json", "", 1.0, false) end
	server:removeUnit(battle, u)
	-- S14: the original stack may be two hexes wide (Iztaccihuatl) while avatars are one hex: if the rear hex is taken, the engine finds the nearest free hex
	local cre = LIBRARY:getCreatureByName(MOD .. back)
	local p2 = battle:getAvailableHex(cre, side, pos)
	if p2 and p2:isValid() then pos = p2 end
	server:addUnit(battle, { count = c, type = cre, side = side, position = pos, summoned = false })
	return true
end

function Script:onBattleStart(server, battle, unit, other)
	if self.role ~= nil and self.role ~= "" then return end
	if not isLeader(battle, unit) then return end
	local side = unit:getSide()
	local spec = Az.sideMax(battle, side, "AOM_AZT_SPEC")
	local real = Az.real(server)
	if spec == 1 then
		local caps = 0
		for _, u in ipairs(mySide(battle, side)) do if shortKey(u) == CAPTIVE then caps = caps + u:getCount() end end
		local atk = math.min(5, math.floor(caps / 20))
		if atk > 0 then
			local fx = {}
			for _, u in ipairs(mySide(battle, side)) do
				fx[#fx + 1] = { unit = u }
				server:addUnitBonus(battle, u, { type = "PRIMARY_SKILL", subtype = "attack", val = atk, duration = ENUM.BonusDuration.oneBattle,
					sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.additiveValue, stacking = "aomAztFifthSun" }, false)
			end
			if real then
				server:showBattleAnimation(battle, fx, "aom/azt/fx/stDevotion.json", "", 1.0, true)      -- The original devotion (Fire of Devotion)
				server:refreshBattleUnits(battle)
				server:appendLog(battle, { append = { "core.bonus.AOM_AZT_DESCENT.description.4" }, replaceNumbers = { caps, atk } })
			end
		end
	elseif spec == 2 then
		local best = nil
		for _, u in ipairs(mySide(battle, side)) do
			if shortKey(u) ~= CAPTIVE and not u:copy():isSummoned() and not u:isClone() and not u:isCommander() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) then      -- S14: no image of the commander
				if best == nil or u:getAvailableHealth() > best:getAvailableHealth() then best = u end
			end
		end
		if best then
			local c = best:getCreature()
			local pos = battle:getAvailableHex(c, side, best:getPosition())
			if pos and pos:isValid() then
				local n = math.max(1, math.ceil(best:getCount() / 3))
				server:addUnit(battle, { count = n, type = c, side = side, position = pos, summoned = true })
				local m = battle:getUnitByPos(pos, true)
				if m then
					server:addUnitBonus(battle, m, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztSnake", val = 1, duration = ENUM.BonusDuration.oneBattle, hidden = true,
						sourceType = ENUM.BonusSource.other, stacking = "aomAztSnake", addInfo = { left = 99, kind = "mirror" } }, false)
					if real then
						server:showBattleAnimation(battle, { { unit = m } }, "aom/azt/fx/spMirror.json", "", 1.0, true)
						server:refreshBattleUnits(battle)
						server:appendLog(battle, { append = { "core.bonus.AOM_AZT_DESCENT.description.5" }, replaceStrings = { c:getNameTextID(n) }, replaceNumbers = { n } })
					end
				end
			end
		end
	elseif spec == 3 then
		local fx = {}
		for _, u in ipairs(mySide(battle, side)) do
			fx[#fx + 1] = { unit = u }
			server:addUnitBonus(battle, u, { type = "STACKS_SPEED", val = 2, duration = ENUM.BonusDuration.nTurns, turns = 2,
				sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.additiveValue, stacking = "aomAztTailwindSpec" }, false)
		end
		if real then
			server:showBattleAnimation(battle, fx, "aom/azt/fx/spTailwind.json", "", 1.0, true)      -- The original whirlwind of the feathered serpent's Tailwind god power
			server:refreshBattleUnits(battle)
			server:appendLog(battle, { append = { "core.bonus.AOM_AZT_DESCENT.description.6" } })
		end
	end
	-- S14: the engine sends no round start for round 1, so the round-start Descent is settled once at battle start
	self:onRoundStart(server, battle, unit, other)
end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	-- Avatars: turn back when the rounds are up
	if self.role == "avatar" then
		local mine = unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomAztDescent_avatar" end)
		if mine:size() == 0 then return end
		local left = (self.left or 1) - 1
		if left <= 0 then
			local name = unit:getCreature():getNameTextID(unit:getCount())
			if swapBack(server, battle, unit) and Az.real(server) then
				server:refreshBattleUnits(battle)
				server:appendLog(battle, { append = { "core.bonus.AOM_AZT_DESCENT.description.2" }, replaceStrings = { name } })
			end
			return
		end
		server:removeUnitBonuses(battle, unit, mine)
		addTrigger(server, battle, unit, "aomAztDescent_avatar", { role = "avatar", left = left })
		return
	end
	if self.role == "watch" then return end
	if not isLeader(battle, unit) then return end
	local side = unit:getSide()
	local god = Az.sideMax(battle, side, "AOM_AZT_GOD")
	if god < 1 or god > 3 then return end
	if flagged(battle, side, "AOM_AZT_DESCENT_TURN") then return end      -- At most once per round (if the replaced stack was the one acting for the whole army, the next stack runs it again)
	-- Captives and stacks that can take a Descent: the side's Aztec units (except captives, avatars, summoned stacks, clones, commanders and war machines)
	local captives, total, cands = {}, 0, {}
	for _, u in ipairs(mySide(battle, side)) do
		local k = shortKey(u)
		local key = u:getCreature():getJsonKey()
		if k == CAPTIVE then captives[#captives + 1] = u total = total + u:getCount()
		elseif key:sub(1, #MOD) == MOD and not k:match("^aomAztAvatar") and not hasTag(u, "aomAztDescent_avatar") and not u:copy():isSummoned() and not u:isClone()
			and not u:isCommander() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) then cands[#cands + 1] = u end
	end
	if total <= 0 or #cands == 0 then return end
	local glory = Az.sideMax(battle, side, "AOM_AZT_GLORY")
	local spec = Az.sideMax(battle, side, "AOM_AZT_SPEC")
	-- Fifth Sun (Huitzilopochtli's specialty) or the Fifth Sun Age (Templo Mayor, hidden AOM_AZT_SUN5, whole kingdom): the first Descent of each battle costs no captives
	local free = (spec == 1 or Az.sideMax(battle, side, "AOM_AZT_SUN5") > 0) and not flagged(battle, side, "AOM_AZT_DESCENT_USED")
	local cut = ({ 0, 20, 35, 50 })[glory + 1] or 0
	local relicCombo = Az.sideMax(battle, side, "AOM_AZT_GLORY_RELIC") > 0
	-- Treasure of Tenochtitlan (S11 fused combination artifact, hidden AOM_AZT_TREASURE): Descents cost 25% less, avatars fight 1 more round
	local treasure = Az.sideMax(battle, side, "AOM_AZT_TREASURE") > 0
	local avatarC = LIBRARY:getCreatureByName(MOD .. AVATAR[god])
	if avatarC == nil then return end
	local avValue = math.max(1, avatarC:getAIValue())
	-- Value of this stack (by remaining health) and how many avatars it is worth
	local function worth(u) return u:getCreature():getAIValue() * u:getAvailableHealth() / math.max(1, u:getCreature():getMaxHealth()) end
	local function avatars(u)
		local w = worth(u) * VALUE_GAIN
		if w < avValue then return 0 end
		return math.max(1, math.floor(w / avValue + 0.5))
	end
	local function cost(u, n)
		if free then return 0 end
		local pct = 100 - cut
		if HEROIZED[shortKey(u)] then pct = pct * 0.5 end
		if relicCombo and nearSite(battle, u) then pct = pct * 0.75 end
		if treasure then pct = pct * 0.75 end
		return math.max(1, math.ceil(n * avatarC:getMaxHealth() / HP_PER_CAPTIVE * pct / 100))
	end
	local pick, need, pickN, best = nil, 0, 0, 0
	for _, u in ipairs(cands) do
		local n = avatars(u)
		if n > 0 then
			local c = cost(u, n)
			local g = n * avValue - worth(u)
			if c <= total and (pick == nil or g > best) then pick, need, pickN, best = u, c, n, g end
		end
	end
	if pick == nil then return end
	local real = Az.real(server)
	-- Spend captives (killing from the smallest stack first)
	table.sort(captives, function(a, b) return a:getCount() < b:getCount() end)
	local rest = need
	for _, c in ipairs(captives) do
		if rest <= 0 then break end
		local n = math.min(rest, c:getCount())
		server:damageUnit(battle, c, (n - 1) * c:getMaxHealth() + c:getFirstHPleft())
		rest = rest - n
	end
	-- Replace with avatars
	local avatarKey = AVATAR[god]
	local creature = LIBRARY:getCreatureByName(MOD .. avatarKey)
	if creature == nil then return end
	local back, count, hp, pos = shortKey(pick), pick:getCount(), pick:getAvailableHealth(), pick:getPosition()
	local n = pickN
	local rounds = 3 + ((glory >= 2) and 1 or 0) + (free and 1 or 0) + (treasure and 1 or 0)
	local oldName = pick:getCreature():getNameTextID(count)
	server:removeUnit(battle, pick)
	server:addUnit(battle, { count = n, type = creature, side = side, position = pos, summoned = false })
	local av = battle:getUnitByPos(pos, true)
	if av == nil then return end
	addTrigger(server, battle, av, "aomAztDescent_avatar", { role = "avatar", left = rounds })
	server:addUnitBonus(battle, av, { type = BACK, val = count, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
		sourceType = ENUM.BonusSource.other, hidden = true, stacking = "aomAztBack@" .. back }, false)
	server:addUnitBonus(battle, av, { type = "AOM_AZT_BACK_HP", val = av:getAvailableHealth(), valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
		sourceType = ENUM.BonusSource.other, hidden = true }, false)
	if glory >= 3 then
		server:addUnitBonus(battle, av, { type = "MORALE", val = 1, duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other,
			valueType = ENUM.BonusValueType.additiveValue, stacking = "aomAztGloryMorale" }, false)
	end
	if Az.sideMax(battle, side, "AOM_AZT_GLORY_LEAD") > 0 then
		for _, u in ipairs(mySide(battle, side)) do
			server:addUnitBonus(battle, u, { type = "MORALE", val = 1, duration = ENUM.BonusDuration.nTurns, turns = 1, sourceType = ENUM.BonusSource.other,
				valueType = ENUM.BonusValueType.additiveValue, stacking = "aomAztGloryLead" }, false)
		end
	end
	if free then flag(server, battle, unit, "AOM_AZT_DESCENT_USED") end
	server:addUnitBonus(battle, av, { type = "AOM_AZT_DESCENT_TURN", val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.nTurns, turns = 1,
		sourceType = ENUM.BonusSource.other, hidden = true }, false)
	-- After a Descent neither side can flee or surrender (added once); enemies get the "watch" role, and avatars are turned back before the enemy is wiped out
	if not flagged(battle, side, "AOM_AZT_DESCENT_LOCK") and not flagged(battle, side == ENUM.BattleSide.attacker and ENUM.BattleSide.defender or ENUM.BattleSide.attacker, "AOM_AZT_DESCENT_LOCK") then
		server:addBattleBonus(battle, { type = "BATTLE_CAN_FLEE", val = -100, duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.additiveValue })
		server:addBattleBonus(battle, { type = "BATTLE_CAN_SURRENDER", val = -100, duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.additiveValue })
		flag(server, battle, unit, "AOM_AZT_DESCENT_LOCK")
	end
	for _, e in ipairs(battle:getUnitsIf(function(e) return e:isAlive() and e:getSide() ~= side end)) do
		if not hasTag(e, "aomAztDescent_watch") then addTrigger(server, battle, e, "aomAztDescent_watch", { role = "watch" }) end
	end
	if real then
		server:showBattleAnimation(battle, { { unit = av } }, "aom/azt/fx/stHeroize.json", "", 1.0, true)
		server:refreshBattleUnits(battle)
		if need > 0 then
			server:appendLog(battle, { append = { "core.bonus.AOM_AZT_DESCENT.description.1" } , replaceStrings = { oldName, creature:getNameTextID(n) }, replaceNumbers = { need, n, rounds } })
		else      -- The first free Descent of Fifth Sun / the Fifth Sun Age does not log "offered 0"
			server:appendLog(battle, { append = { "core.bonus.AOM_AZT_DESCENT.description.7" } , replaceStrings = { oldName, creature:getNameTextID(n) }, replaceNumbers = { n, rounds } })
		end
	end
end

--- When the enemy has no stack left that keeps the battle going (checked on every death), all opposing avatars are turned back first (before the engine decides the battle is over)
function Script:onDeath(server, battle, unit, other)
	if self.role ~= "watch" then return end
	local side = unit:getSide()
	if standing(battle, side) then return end
	local enemy = side == ENUM.BattleSide.attacker and ENUM.BattleSide.defender or ENUM.BattleSide.attacker
	local n = 0
	for _, u in ipairs(mySide(battle, enemy)) do
		local mine = u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomAztDescent_avatar" end)
		if mine:size() > 0 and swapBack(server, battle, u) then n = n + 1 end
	end
	if n > 0 and Az.real(server) then
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_DESCENT.description.3" }, replaceNumbers = { n } })
	end
end

return Script
