-- Battlefield Promotion (S8, Yu 2026-11-24: heroized forms are gained by battlefield promotion): ability on the four upgraded units (Firefeather Archer, Blowgunner, Heavy Jaguar Rider, Jaguar Pouncer).
-- In one battle, once the damage this stack itself deals to enemies (retaliations included) adds up to val% of the stack's total health at battle start, the whole stack is promoted on the battlefield to its heroized form
-- (Firefeather Archer -> Eagle Warrior, Blowgunner -> Cihuacoatl, Heavy Jaguar Rider -> Iztaccihuatl, Jaguar Pouncer -> Popocatepetl), keeping its number, and stays in the army after battle.
-- The running total is kept in the hidden AOM_AZT_PROMO; the swap happens in onActionFinished (removeUnit / addUnit cannot run in the middle of an attack), using the Descent's swapping method:
-- the original stack is removed and new troops not marked as summoned are placed on the spot. Summoned stacks and clones are not promoted.
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local MOD = "aom-aztec:"
local NEXT = { aomAztArcherFire = "aomAztEagle", aomAztArcherBlow = "aomAztTlacaelel", aomAztJaguarHeavy = "aomAztIzta", aomAztJaguarPounce = "aomAztPopo" }
local POOL, READY = "AOM_AZT_PROMO", "AOM_AZT_PROMO_READY"

local function shortKey(u)
	local key = u:getCreature():getJsonKey()
	return key:match("([^:]+)$") or key
end
local function eligible(u)
	return u:isAlive() and NEXT[shortKey(u)] ~= nil and not u:copy():isSummoned() and not u:isClone()
end
local function setPool(server, battle, u, t, v)
	local old = u:getBonuses({ type = t })
	if old:size() > 0 then server:removeUnitBonuses(battle, u, old) end
	if v > 0 then
		server:addUnitBonus(battle, u, { type = t, val = v, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle,
			sourceType = ENUM.BonusSource.other, hidden = true }, false)
	end
end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not eligible(unit) or unit:hasBonuses({ type = READY }) then return end
	local dealt = 0
	for _, t in ipairs(payload.targets or {}) do
		if t.unit and battle:isHostile(unit, t.unit) then dealt = dealt + (t.damage or 0) end
	end
	if dealt <= 0 then return end
	local pool = unit:getBonusesValue({ type = POOL }) + dealt
	-- Warrior School (town building, hidden AOM_AZT_SCHOOL 50, whole kingdom): threshold 150% -> 100%, minimum 100%
	local pct = math.max(100, (self.val or 150) - math.min(50, unit:getBonusesValue({ type = "AOM_AZT_SCHOOL" })))
	local need = math.max(1, math.floor(unit:getMaxHealth() * math.max(1, unit:getBaseAmount()) * pct / 100))
	if pool >= need then
		setPool(server, battle, unit, POOL, 0)
		setPool(server, battle, unit, READY, 1)
	else
		setPool(server, battle, unit, POOL, pool)
	end
end

function Script:onActionFinished(server, battle, unit, other)
	if not unit:hasBonuses({ type = READY }) or not eligible(unit) then return end
	local to = LIBRARY:getCreatureByName(MOD .. NEXT[shortKey(unit)])
	if to == nil then return end
	local count, pos, side = unit:getCount(), unit:getPosition(), unit:getSide()
	local lost = unit:getMaxHealth() - unit:getFirstHPleft()      -- The damage of the first creature carries over proportionally
	local oldName = unit:getCreature():getNameTextID(count)
	server:removeUnit(battle, unit)
	server:addUnit(battle, { count = count, type = to, side = side, position = pos, summoned = false })
	local nu = battle:getUnitByPos(pos, true)
	if nu and lost > 0 then
		server:damageUnit(battle, nu, math.min(nu:getMaxHealth() - 1, math.floor(lost * nu:getMaxHealth() / math.max(1, unit:getMaxHealth()))))
	end
	if Az.real(server) then
		if nu then server:showBattleAnimation(battle, { { unit = nu } }, "aom/azt/fx/stHeroize.json", "", 1.0, true) end
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_PROMO.description.1" }, replaceStrings = { oldName, to:getNameTextID(count) }, replaceNumbers = { count } })
	end
end

return Script
