--!strict
-- Rank from total XP (GAME_PROMPT 7.9).

local Config = require("../Config/Progression")

local Progression = {}

-- XP needed to go from `rank` to rank + 1 (0 at the max rank).
function Progression.xpToNext(rank: number): number
	if rank >= Config.maxRank then
		return 0
	end
	return Config.base + Config.perRank * rank
end

-- Total XP needed to reach `rank` from rank 1.
function Progression.totalForRank(rank: number): number
	local total = 0
	for r = 1, math.min(rank, Config.maxRank) - 1 do
		total += Progression.xpToNext(r)
	end
	return total
end

-- The rank a total XP amount gives, the XP into that rank, and the XP needed for
-- the next one (0 at the max rank).
function Progression.rankForXp(totalXp: number): (number, number, number)
	local rank = 1
	local left = math.max(0, math.floor(totalXp))
	while rank < Config.maxRank and left >= Progression.xpToNext(rank) do
		left -= Progression.xpToNext(rank)
		rank += 1
	end
	return rank, left, Progression.xpToNext(rank)
end

return Progression
