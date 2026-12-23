--!strict
-- Wanted-star rules, pure.

local Config = require("../Config/Heat")

local HeatLogic = {}

-- The Heat level after a crime. Heat never goes down from a crime.
function HeatLogic.applyCrime(level: number, kind: string): number
	local rule = Config.crimes[kind]
	assert(rule, `unknown crime {kind}`)
	local candidate = level
	if rule.min then
		candidate = math.max(candidate, rule.min)
	end
	if rule.add then
		candidate = math.max(candidate, math.min(level + rule.add, rule.cap or Config.defaultAddCap))
	end
	return math.clamp(candidate, 0, Config.maxLevel)
end

-- What the police do about somebody who just carries on, in one pursuit: the crime it amounts to, or nil.
-- seen: seconds in their sight at this level. officers: killed so far. carnage: points gathered at five stars.
function HeatLogic.escalate(level: number, seen: number, officers: number, carnage: number): string?
	if level == 1 and seen >= Config.fleeSeconds then
		return "Fleeing"
	elseif level == 3 and officers >= Config.officersForFour then
		return "Officers4"
	elseif level == 4 and (seen >= Config.shootoutSeconds or officers >= Config.officersForFive) then
		return "LongShootout"
	elseif level == 5 and carnage >= Config.carnageForSix and seen >= Config.carnageSeconds then
		return "Carnage"
	end
	return nil
end

function HeatLogic.carnage(kind: string): number
	local rule = Config.crimes[kind]
	return if rule then rule.carnage or 0 else 0
end

-- The army does not lose you: at six stars there is no evading.
function HeatLogic.evadeSeconds(level: number, inHideout: boolean): number
	if level <= 0 then
		return 0
	elseif level > Config.shownLevel then
		return math.huge
	end
	local seconds = Config.evadeBase + Config.evadePerLevel * level
	return if inHideout then seconds / Config.hideoutFactor else seconds
end

function HeatLogic.searchRadius(level: number): number
	if level <= 0 then
		return 0
	end
	return Config.searchBase + Config.searchPerLevel * level
end

function HeatLogic.response(level: number)
	if level <= 0 then
		return nil
	end
	return Config.response[math.min(level, Config.maxLevel)]
end

export type Known = { dress: string?, face: boolean, car: any? } -- what the police know
export type Now = { dress: string, masked: boolean, car: any? } -- how the player looks right now

-- Which of it still points at the player: clothes, face, car.
function HeatLogic.givesAway(known: Known, now: Now): (boolean, boolean, boolean)
	return known.dress ~= nil and known.dress == now.dress,
		known.face and not now.masked,
		known.car ~= nil and known.car == now.car
end

-- How much faster they are lost, out of sight: one step for each thing they know that no longer fits.
function HeatLogic.lostFactor(known: Known, now: Now): number
	local clothes, face, car = HeatLogic.givesAway(known, now)
	local factor = 1
	if known.dress ~= nil and not clothes then
		factor *= Config.changedFactor
	end
	if known.face and not face then
		factor *= Config.changedFactor
	end
	if known.car ~= nil and not car then
		factor *= Config.changedFactor
	end
	return factor
end

-- Whether an officer who comes across the player knows who it is. In a car it is the car they look at.
function HeatLogic.recognised(known: Known, now: Now): boolean
	local clothes, face, car = HeatLogic.givesAway(known, now)
	if known.dress == nil and not known.face and known.car == nil then
		return true -- nothing to compare yet: the first sight after the crime
	end
	return car or (now.car == nil and (clothes or face))
end

-- Jail sentence in seconds (GAME_PROMPT 7.5): 30 + 15 x Heat at arrest.
function HeatLogic.sentence(level: number): number
	return 30 + 15 * math.max(0, level)
end

return HeatLogic
