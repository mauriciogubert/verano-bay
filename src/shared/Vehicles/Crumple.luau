--!strict
-- Car crumple maths (pure: no Instances, no services). The server turns a hit into a small state
-- (one level 0..1 per body zone) stored as the car Model's "Crumple" attribute; every client reads it
-- and bends the car body with the warps below. Car space: front = -Z, right = +X, up = +Y.

export type State = { Front: number, Rear: number, Left: number, Right: number, Top: number }
export type Dir = { X: number, Y: number, Z: number }

local Crumple = {}

Crumple.ZONES = { "Front", "Rear", "Left", "Right", "Top" }

-- Section names on future sectioned bodies (parts with a "Section" attribute) -> zone.
Crumple.SECTION_ZONE = {
	FrontBumper = "Front",
	Hood = "Front",
	Grille = "Front",
	HeadlightL = "Front",
	HeadlightR = "Front",
	FenderFL = "Front",
	FenderFR = "Front",
	RearBumper = "Rear",
	Trunk = "Rear",
	TaillightL = "Rear",
	TaillightR = "Rear",
	FenderRL = "Rear",
	FenderRR = "Rear",
	DoorFL = "Left",
	DoorRL = "Left",
	MirrorL = "Left",
	DoorFR = "Right",
	DoorRR = "Right",
	MirrorR = "Right",
	Roof = "Top",
	Windshield = "Top",
	RearGlass = "Top",
} :: { [string]: string }

local function clamp01(x: number): number
	return math.clamp(x, 0, 1)
end

-- Zone names are strings, so levels are read and written through an untyped view.
local function level(state: State, zone: string): number
	local view: any = state
	return view[zone]
end

local function setLevel(state: State, zone: string, value: number)
	local view: any = state
	view[zone] = value
end

function Crumple.new(): State
	return { Front = 0, Rear = 0, Left = 0, Right = 0, Top = 0 }
end

-- dir: from the car's centre toward where it was hit, in the car's own space.
function Crumple.weights(dir: Dir): State
	local raw: { [string]: number } = {
		Front = math.max(0, -dir.Z),
		Rear = math.max(0, dir.Z),
		Left = math.max(0, -dir.X),
		Right = math.max(0, dir.X),
		Top = math.max(0, dir.Y),
	}
	local strongest = 0
	for _, zone in Crumple.ZONES do
		local squared = raw[zone] * raw[zone]
		raw[zone] = squared
		strongest = math.max(strongest, squared)
	end
	local out = Crumple.new()
	if strongest <= 0 then
		return out
	end
	for _, zone in Crumple.ZONES do
		setLevel(out, zone, raw[zone] / strongest)
	end
	return out
end

function Crumple.severity(relativeSpeed: number): number
	return math.clamp((relativeSpeed - 10) / 70, 0, 1)
end

function Crumple.add(state: State, dir: Dir, severity: number): State
	local w = Crumple.weights(dir)
	local out = Crumple.new()
	for _, zone in Crumple.ZONES do
		setLevel(out, zone, math.min(1, level(state, zone) + severity * level(w, zone)))
	end
	return out
end

local function round2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end

function Crumple.encode(state: State): string
	local parts = {}
	for _, zone in Crumple.ZONES do
		table.insert(parts, tostring(round2(level(state, zone))))
	end
	return table.concat(parts, ",")
end

function Crumple.decode(text: any): State
	local out = Crumple.new()
	if type(text) ~= "string" then
		return out
	end
	local parts = string.split(text, ",")
	if #parts ~= #Crumple.ZONES then
		return out
	end
	local values = {}
	for i, part in parts do
		local n = tonumber(part)
		if n == nil or n ~= n then
			return out
		end
		values[i] = clamp01(n)
	end
	for i, zone in Crumple.ZONES do
		setLevel(out, zone, values[i])
	end
	return out
end

-- Squash along the car's length: the nose and tail are pulled toward the middle.
function Crumple.warpZ(z: number, halfLength: number, front: number, rear: number): number
	local zf = -0.15 * halfLength
	local zr = 0.25 * halfLength
	if z < zf then
		return zf + (z - zf) * (1 - 0.38 * front)
	elseif z > zr then
		return zr + (z - zr) * (1 - 0.34 * rear)
	end
	return z
end

-- Squash across the car's width: the flanks are pulled toward the middle.
function Crumple.warpX(x: number, halfWidth: number, left: number, right: number): number
	local xl = -0.35 * halfWidth
	local xr = 0.35 * halfWidth
	if x < xl then
		return xl + (x - xl) * (1 - 0.30 * left)
	elseif x > xr then
		return xr + (x - xr) * (1 - 0.30 * right)
	end
	return x
end

-- Squash of the roof: yStart is the height where the roof zone begins.
function Crumple.warpY(y: number, yStart: number, top: number): number
	if y > yStart then
		return yStart + (y - yStart) * (1 - 0.35 * top)
	end
	return y
end

-- Where a point of the body ends up, for the meshes that are bent vertex by vertex: the squashes above, plus a hood (and
-- trunk lid) that buckles upward, a nose that sags and is pushed in further on one corner, flanks bowled in and a roof
-- that caves, all with creases. Depends on the point only, so vertices that touch stay together.
function Crumple.dent(
	x: number,
	y: number,
	z: number,
	s: State,
	halfWidth: number,
	halfLength: number,
	yStart: number,
	midY: number,
	seed: number
): (number, number, number)
	local nx = Crumple.warpX(x, halfWidth, s.Left, s.Right)
	local ny = Crumple.warpY(y, yStart, s.Top)
	local nz = Crumple.warpZ(z, halfLength, s.Front, s.Rear)
	local high = clamp01((y - midY) / math.max(0.1, yStart - midY))
	local function crease(salt: number, size: number): number
		return math.noise(x * size + seed * 0.37, y * size + salt * 9.1, z * size)
	end
	for _, e in { { s.Front, -1, 7 }, { s.Rear, 1, 8 } } do
		local amount, way, salt = e[1], e[2], e[3]
		local t = clamp01((way * z / halfLength - 0.2) / 0.8)
		if amount > 0 and t > 0 then
			local corner = clamp01(0.5 + Crumple.jitter(seed, salt) * x / halfWidth)
			nz -= way * amount * t * t * (0.35 + 1.5 * corner)
			ny += amount * high * math.sin(t * math.pi) ^ 2 * (1.15 + 0.7 * crease(salt, 0.6))
			ny -= amount * t * t * 0.45 * (1 - high * 0.5)
			nz -= way * math.abs(crease(salt + 2, 0.85)) * amount * t * 1.3
			nx += crease(salt + 4, 0.7) * amount * t * 0.9
			ny += crease(salt + 6, 0.8) * amount * t * 0.6
		end
	end
	for _, e in { { s.Left, -1, 17 }, { s.Right, 1, 18 } } do
		local amount, way, salt = e[1], e[2], e[3]
		local t = clamp01((way * x / halfWidth - 0.3) / 0.7)
		if amount > 0 and t > 0 then
			local along = z / halfLength - Crumple.jitter(seed, salt) * 0.25
			local bowl = math.exp(-along * along * 4)
			nx -= way * amount * t * (0.95 * bowl + 0.9 * math.abs(crease(salt, 0.8)))
			ny += crease(salt + 2, 0.8) * amount * t * 0.5
		end
	end
	if s.Top > 0 and y > yStart then
		local mid = clamp01(1 - (x * x) / (halfWidth * halfWidth))
		ny -= s.Top * (y - yStart) * (0.35 * mid + 0.45 * math.abs(crease(27, 1)))
		nx += crease(29, 0.9) * s.Top * 0.4
	end
	return nx, ny, nz
end

-- The zone a small part belongs to, from its centre in car space.
function Crumple.zoneOf(
	cx: number,
	cy: number,
	cz: number,
	halfWidth: number,
	halfLength: number,
	yStart: number
): string
	if cz < -0.45 * halfLength then
		return "Front"
	elseif cz > 0.45 * halfLength then
		return "Rear"
	elseif cx < -0.55 * halfWidth then
		return "Left"
	elseif cx > 0.55 * halfWidth then
		return "Right"
	elseif cy > yStart then
		return "Top"
	end
	return "Core"
end

-- Deterministic value in -1..1, so every client bends the same part the same way.
function Crumple.jitter(index: number, salt: number): number
	local s = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return (s - math.floor(s)) * 2 - 1
end

return Crumple
