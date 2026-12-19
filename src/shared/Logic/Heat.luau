--!strict
-- Heat rules (GAME_PROMPT 7.4), pure.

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

function HeatLogic.evadeSeconds(level: number, inHideout: boolean): number
	if level <= 0 then
		return 0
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

-- Jail sentence in seconds (GAME_PROMPT 7.5): 30 + 15 x Heat at arrest.
function HeatLogic.sentence(level: number): number
	return 30 + 15 * math.max(0, level)
end

return HeatLogic
