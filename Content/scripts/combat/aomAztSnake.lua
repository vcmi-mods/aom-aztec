-- The anaconda of Rising Serpents (S7), also used for the obsidian image of Smoking Mirror (kind = mirror, S7 Tezcatlipoca specialty): vanishes as a whole stack when attacked or hurt by a spell (removed after the action: removeUnit cannot run in the middle of an attack);
-- addInfo.left = rounds left, minus one at the start of each round; at 0 it sinks back underground.
-- Also used for the Lord of Mictlan called by the Gate of the Dead (kind = mictlan, S11 Grail spell): cannot be dispersed, only leaves when its rounds are up; the Death Owls and Tzitzimime that come with it (kind = escort) also leave when their time is up.
local Base = require("battleEvent/battleEvent")
local Az = require("spells/aomAztCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local GONE = "AOM_AZT_SNAKE_GONE"
local function mark(server, battle, unit)
	if unit:hasBonuses({ type = GONE }) then return end
	server:addUnitBonus(battle, unit, { type = GONE, val = 1, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle, sourceType = ENUM.BonusSource.other, hidden = true }, false)
end
local function vanish(server, battle, unit, why, kind)
	local mirror = kind == "mirror"
	if mirror then why = "4" end
	if kind == "mictlan" then why = "5" end
	if kind == "escort" then why = "6" end
	local under = kind == "mictlan" or kind == "escort"
	local fx = mirror and "aom/azt/fx/spMirrorBreak.json" or (under and "aom/azt/fx/stAshRise.json" or "aom/azt/fx/spSnakeVanish.json")
	if Az.real(server) then server:showBattleAnimation(battle, { { unit = unit } }, fx, "", 1.0, false) end
	local name = unit:getCreature():getNameTextID(unit:getCount())
	server:removeUnit(battle, unit)
	if Az.real(server) then
		server:refreshBattleUnits(battle)
		server:appendLog(battle, { append = { "core.bonus.AOM_AZT_SNAKE.description." .. why }, replaceStrings = { name } })
	end
end

function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	if self.kind == "mictlan" or self.kind == "escort" then return end
	mark(server, battle, unit)
end
function Script:onSpellHit(server, battle, unit, caster, payload)
	if self.kind == "mictlan" or self.kind == "escort" then return end
	if payload.spell and (payload.spell:isDamage() or payload.spell:isNegative()) then mark(server, battle, unit) end
end
function Script:onActionFinished(server, battle, unit, other, payload)
	if unit:isAlive() and unit:hasBonuses({ type = GONE }) then vanish(server, battle, unit, "2", self.kind) end
end
function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local left = (self.left or 1) - 1
	if left <= 0 then vanish(server, battle, unit, "3", self.kind) return end
	local mine = unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomAztSnake" end)
	if mine:size() > 0 then server:removeUnitBonuses(battle, unit, mine) end
	server:addUnitBonus(battle, unit, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-aztec:aomAztSnake", val = 1, duration = ENUM.BonusDuration.oneBattle, hidden = true,
		sourceType = ENUM.BonusSource.other, stacking = "aomAztSnake", addInfo = { left = left, kind = self.kind or "" } }, false)
end

return Script
