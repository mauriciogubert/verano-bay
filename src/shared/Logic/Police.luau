--!strict
-- Player police rules (GAME_PROMPT 7.5) as pure functions, for TeamService,
-- ArrestService and the unit tests.

local Economy = require("../Config/Economy")

local Police = {}

Police.minRank = 5
Police.capShare = 0.35 -- police <= ceil(players * capShare)
Police.strikeWindow = 600 -- seconds
Police.strikesToBan = 3
Police.banSeconds = 900

function Police.teamCap(players: number): number
	return math.ceil(math.max(0, players) * Police.capShare)
end

-- Can this player go on duty? `police` = players already on the Police team;
-- `players` = everyone in the server, the joiner included. Returns (ok, reason).
function Police.canJoin(
	rank: number,
	banUntil: number,
	now: number,
	police: number,
	players: number,
	heat: number,
	bag: number
): (boolean, string?)
	if rank < Police.minRank then
		return false, `Police needs rank {Police.minRank}`
	end
	if banUntil > now then
		return false, `Banned from police for {math.ceil((banUntil - now) / 60)} more min`
	end
	if heat > 0 then
		return false, "Lose your Heat first"
	end
	if bag > 0 then
		return false, "Bank your bag first"
	end
	if police + 1 > Police.teamCap(players) then
		return false, "The police team is full"
	end
	return true, nil
end

-- A player arrest. The cop gets half the bag plus $250 per Heat level, doubled for a
-- jail escapee; the other half of the bag is confiscated. Returns (copPay, confiscated).
function Police.bounty(bag: number, heat: number, escaped: boolean): (number, number)
	local p = Economy.police
	bag = math.max(0, math.floor(bag))
	heat = math.clamp(math.floor(heat), 0, 5)
	local share = math.floor(bag * p.bountyShare)
	local pay = share + p.bountyPerHeat * heat
	if escaped then
		pay *= p.escapedMultiplier
	end
	return pay, bag - share
end

-- Adds a strike at `now` and drops strikes older than the window. Returns the new list
-- and whether this strike means a ban.
function Police.strike(list: { number }, now: number): ({ number }, boolean)
	local kept = {}
	for _, t in list do
		if now - t < Police.strikeWindow then
			table.insert(kept, t)
		end
	end
	table.insert(kept, now)
	return kept, #kept >= Police.strikesToBan
end

return Police
