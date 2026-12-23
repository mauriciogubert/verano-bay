--!strict
-- Cover: somewhere close by where a threat can't see you, for people who want to make a phone call in peace.
--   find(at, threat, params) -> the way there, as points to walk to at `at`'s height above the ground, or nil when there
--   is nowhere to go. A straight run if possible, otherwise round one corner; with no cover at all, just far away.
-- `at` is the HumanoidRootPart's position. params must exclude people and moving cars.

local Workspace = game:GetService("Workspace")

local Cover = {}

local RUNS = { 10, 18, 28, 40 } -- studs along a direction
local TURNS = { 7, 14 } -- studs after the corner
local HEADS = 16
local CORNERS = 9

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- The spot at that height above the ground, if there is ground at about the same level.
local function stand(p: Vector3, height: number, params: RaycastParams): Vector3?
	local down = Workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -12, 0), params)
	if down == nil or down.Material == Enum.Material.Water or math.abs(down.Position.Y + height - p.Y) > 3 then
		return nil
	end
	return down.Position + Vector3.new(0, height, 0)
end

-- How far one can walk from p along dir.
local function free(p: Vector3, dir: Vector3, reach: number, params: RaycastParams): number
	local hit = Workspace:Spherecast(p, 1.1, dir * reach, params)
	return if hit then math.max(0, hit.Distance - 1) else reach
end

local function hidden(p: Vector3, eye: Vector3, params: RaycastParams): boolean
	for _, up in { 1.4, -0.6 } do
		local to = p + Vector3.new(0, up, 0) - eye
		if Workspace:Raycast(eye, to, params) == nil then
			return false
		end
	end
	return true
end

function Cover.find(at: Vector3, threat: Vector3, params: RaycastParams): { Vector3 }?
	local eye = threat + Vector3.new(0, 1.5, 0)
	local close = math.min(flat(at - threat).Magnitude * 0.8, 18)
	local best: { Vector3 }?, bestCost = nil, math.huge
	local corners: { { p: Vector3, run: number, away: number } } = {}
	for i = 0, HEADS - 1 do
		local a = i / HEADS * math.pi * 2
		local dir = Vector3.new(math.cos(a), 0, math.sin(a))
		local reach = free(at, dir, RUNS[#RUNS], params)
		for _, run in RUNS do
			if run > reach then
				break
			end
			local p = stand(at + dir * run, 3, params)
			local away = if p then flat(p - threat).Magnitude else 0
			if p == nil or away < close then
				continue
			end
			if hidden(p, eye, params) then
				local cost = run - away * 0.25
				if cost < bestCost then
					best, bestCost = { p }, cost
				end
			else
				table.insert(corners, { p = p, run = run, away = away })
			end
		end
	end
	if best then
		return best
	end
	table.sort(corners, function(a, b)
		return a.away - a.run * 0.3 > b.away - b.run * 0.3
	end)
	for i = 1, math.min(CORNERS, #corners) do
		local corner = corners[i]
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local reach = free(corner.p, dir, TURNS[#TURNS], params)
			for _, run in TURNS do
				local p = if run <= reach then stand(corner.p + dir * run, 3, params) else nil
				if p and flat(p - threat).Magnitude > close and hidden(p, eye, params) then
					local cost = corner.run + run - corner.away * 0.25
					if cost < bestCost then
						best, bestCost = { corner.p, p }, cost
					end
				end
			end
		end
	end
	if best then
		return best
	end
	local far = corners[1]
	return if far then { far.p } else nil
end

return Cover
