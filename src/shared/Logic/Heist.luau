--!strict
-- Heist presentation rules, pure: which objective is current, what a contract pays, and where the quick-time close-up
-- goes on a screen.

local HeistLines = require("../Config/HeistLines")

export type Rect = { x: number, y: number, w: number, h: number }

local Heist = {}

-- The current objective: the first listed one with an open step. open = set of step kinds on offer.
function Heist.objective(robbery: string, open: { [string]: boolean }): string?
	for _, objective in HeistLines.objectives[robbery] or {} do
		for _, step in objective.steps do
			if open[step] then
				return objective.id
			end
		end
	end
	return nil
end

function Heist.objectiveText(robbery: string, id: string): (string?, string?)
	local extra = HeistLines.extra[id]
	if extra then
		return extra.title, extra.hint
	end
	for _, objective in HeistLines.objectives[robbery] or {} do
		if objective.id == id then
			return objective.title, objective.hint
		end
	end
	return nil, nil
end

-- Whether the way to a marked job leads to its bike first. ridden = a bike has been taken since it was marked;
-- working = the player is already on the job.
function Heist.bikeFirst(ride: string?, ridden: boolean, working: boolean): boolean
	return ride ~= nil and not ridden and not working
end

-- What a robbery pays, lowest to highest. goal = the sum of everything on the site (nil when unknown).
function Heist.reward(def: any, goal: number?): (number, number)
	if def.payout[2] > 0 then
		return def.payout[1], def.payout[2]
	end
	local least = math.huge
	local sum = 0
	for _, step in def.steps do
		if step.cash then
			least = math.min(least, step.cash)
			sum += step.cash
		end
	end
	return if least == math.huge then 0 else least, math.max(goal or 0, sum)
end

-- One line about when a job can be done. sites = the State, ReopensAt, OpensAt and ClosesAt of every place it can be
-- done at. ready = go now.
function Heist.status(sites: { any }, now: number): { text: string, ready: boolean }
	local open, busy, soonest, closing = 0, 0, math.huge, 0
	for _, site in sites do
		if site.State == "OPEN" then
			open += 1
			closing = math.max(closing, site.ClosesAt or 0)
		elseif site.State == "IN_PROGRESS" then
			busy += 1
		elseif site.State == "COOLDOWN" then
			soonest = math.min(soonest, site.ReopensAt or math.huge)
		elseif site.State == "CLOSED" then
			soonest = math.min(soonest, site.OpensAt or math.huge)
		end
	end
	if open > 0 then
		local text = if #sites > 1 then `Ready, {open} of {#sites} places` else "Ready"
		return {
			text = text .. (if closing > now then `, closes in {Heist.clock(closing - now)}` else ""),
			ready = true,
		}
	elseif busy > 0 then
		return { text = "In progress", ready = false }
	elseif soonest < math.huge then
		return { text = `Opens in {Heist.clock(soonest - now)}`, ready = false }
	end
	return { text = "No word yet", ready = false }
end

function Heist.commas(n: number): string
	local digits = tostring(math.floor(math.abs(n)))
	local out = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (if n < 0 then "-" else "") .. (if out:sub(1, 1) == "," then out:sub(2) else out)
end

function Heist.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Layout -----------------------------------------------------------------------------------------
-- Interface scale from the short side of the screen, and text that stays readable.
function Heist.scale(viewport: Vector2): number
	return math.clamp(math.min(viewport.X, viewport.Y) / 760, 0.6, 1.7)
end

function Heist.textSize(size: number, scale: number): number
	return math.max(14, math.round(size * scale))
end

-- The quick-time close-up: on the line from the player's head to the nearest part of what they work on, so nothing the
-- player can reach past gets in the way. Returns the eye and the point looked at.
function Heist.closeUp(head: Vector3, part: CFrame, size: Vector3): (Vector3, Vector3)
	local at = part:PointToObjectSpace(head)
	local half = size / 2
	local aim = part
		* Vector3.new(
			math.clamp(at.X, -half.X * 0.7, half.X * 0.7),
			math.clamp(at.Y, -half.Y * 0.7, half.Y * 0.7),
			math.clamp(at.Z, -half.Z, half.Z)
		)
	local away = head - aim
	if away.Magnitude < 0.5 then
		away = Vector3.new(0, 1, 0.5)
	end
	local back = math.clamp(away.Magnitude * 0.6, 2.4, 4.2)
	return aim + away.Unit * math.min(back, math.max(away.Magnitude, 2.4)), aim
end

return Heist
