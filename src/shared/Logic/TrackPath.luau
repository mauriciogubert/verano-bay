--!strict
-- The railway as a curve: Config/Railway POINTS joined into one closed line, measured along its length.
--
-- It is a uniform cubic B-spline. Unlike a line drawn through its points, its curvature has no jumps, so a train at
-- speed never kicks sideways, and it is exactly straight where the points are in line. Everything is pure maths.
--
--   path:at(s)        CFrame on the track s studs from the start: position = the ground beside the rails,
--                     looking the way the train runs, leaning into the curve. Any s, it wraps round.
--   path:nearest(pos) the s closest to a position, and how far away that is
--   path:radius(s)    curve radius seen from above; path:grade(s) the climb per stud

local Railway = require(script.Parent.Parent.Config.Railway)

local PER_POINT = 32 -- measuring steps between two control points
local STEP = 4 -- studs between entries of the length table
local COARSE = 64

local TrackPath = {}
TrackPath.__index = TrackPath

type Data = {
	points: { Vector3 },
	length: number,
	params: { number }, -- curve parameter at (i - 1) * STEP studs
	maxBank: number,
	sharpest: number, -- the tightest curvature, which gets the full lean
}
export type TrackPath = typeof(setmetatable({} :: Data, TrackPath))

-- Position, first and second derivative at parameter u (whole numbers are at the control points).
local function evaluate(points: { Vector3 }, u: number): (Vector3, Vector3, Vector3)
	local n = #points
	local i = math.floor(u)
	local t = u - i
	local a, b = points[(i - 1) % n + 1], points[i % n + 1]
	local c, d = points[(i + 1) % n + 1], points[(i + 2) % n + 1]
	local t2, t3 = t * t, t * t * t
	local pos = a * (1 - 3 * t + 3 * t2 - t3) + b * (4 - 6 * t2 + 3 * t3) + c * (1 + 3 * t + 3 * t2 - 3 * t3) + d * t3
	local vel = a * (-1 + 2 * t - t2) + b * (-4 * t + 3 * t2) + c * (1 + 2 * t - 3 * t2) + d * t2
	local acc = a * (1 - t) + b * (3 * t - 2) + c * (1 - 3 * t) + d * t
	return pos / 6, vel / 2, acc
end

-- Curvature seen from above: positive where the track bends to the right.
local function bend(vel: Vector3, acc: Vector3): number
	local flat = math.sqrt(vel.X * vel.X + vel.Z * vel.Z)
	return (vel.X * acc.Z - vel.Z * acc.X) / (flat * flat * flat)
end

-- A closed track through these control points. maxBank in degrees.
function TrackPath.new(points: { Vector3 }, maxBank: number): TrackPath
	local n = #points
	local params = { 0 }
	local travelled, sharpest = 0, 1e-6
	local last = (evaluate(points, 0))
	for k = 1, n * PER_POINT do
		local u = k / PER_POINT
		local pos, vel, acc = evaluate(points, u)
		local len = (pos - last).Magnitude
		while #params * STEP <= travelled + len do
			params[#params + 1] = u - (1 - (#params * STEP - travelled) / len) / PER_POINT
		end
		travelled += len
		last = pos
		sharpest = math.max(sharpest, math.abs(bend(vel, acc)))
	end
	local data: Data = {
		points = points,
		length = travelled,
		params = params,
		maxBank = math.rad(maxBank),
		sharpest = sharpest,
	}
	return setmetatable(data, TrackPath)
end

function TrackPath.param(self: TrackPath, s: number): number
	local at = (s % self.length) / STEP
	local i = math.floor(at)
	local from = self.params[i + 1]
	local to, span = self.params[i + 2], 1
	if to == nil then
		to, span = #self.points, self.length / STEP - i -- the short last step back to the start
	end
	return from + (to - from) * math.min((at - i) / span, 1)
end

function TrackPath.at(self: TrackPath, s: number): CFrame
	local pos, vel, acc = evaluate(self.points, self:param(s))
	local lean = self.maxBank * bend(vel, acc) / self.sharpest
	return CFrame.lookAt(pos, pos + vel) * CFrame.Angles(0, 0, -lean)
end

function TrackPath.radius(self: TrackPath, s: number): number
	local _, vel, acc = evaluate(self.points, self:param(s))
	return 1 / math.max(math.abs(bend(vel, acc)), 1e-6)
end

function TrackPath.grade(self: TrackPath, s: number): number
	local _, vel = evaluate(self.points, self:param(s))
	return vel.Unit.Y
end

function TrackPath.nearest(self: TrackPath, pos: Vector3): (number, number)
	local function away(s: number): number
		return ((evaluate(self.points, self:param(s))) - pos).Magnitude
	end
	local best, dist = 0, math.huge
	for s = 0, self.length, COARSE do
		local d = away(s)
		if d < dist then
			best, dist = s, d
		end
	end
	local step = COARSE / 2
	while step > 0.02 do
		local before, after = away(best - step), away(best + step)
		if before < dist and before <= after then
			best, dist = best - step, before
		elseif after < dist then
			best, dist = best + step, after
		else
			step /= 2
		end
	end
	return best % self.length, dist
end

local main: TrackPath? = nil

-- The game's own railway.
function TrackPath.main(): TrackPath
	local path = main
	if path == nil then
		local points: { Vector3 } = {}
		for _, p in Railway.POINTS do
			table.insert(points, Vector3.new(p[1], p[2], p[3]))
		end
		path = TrackPath.new(points, Railway.MAX_BANK)
		main = path
	end
	return path :: TrackPath
end

return TrackPath
