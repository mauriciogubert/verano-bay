--!strict
-- The shape of the island (docs/plans/island-natural.md): one source of truth for the studio tools BuildIsland
-- (terrain), BuildCoastRoads (the winding roads outside the street grid), BuildOldTown (the harbour town) and
-- BuildNature (trees), and for the minimap. Everything here is pure maths on (x, z); north is +Z, heights in studs.
--
--   shore(x, z)   studs inland from the coast (negative out at sea), before pads
--   ground(x, z)  surface height with the flat district pads blended in, no roads
--   height(x, z)  final surface height and what the column is: "pad", "road", "land" or "sea"
--   roadSamples() every road as points about SAMPLE_STEP apart, y = the road surface less ROAD_LIFT

local Island = {}

Island.WATER_TOP = -3
Island.SEA_FLOOR = -40
Island.PAD_TOP = -1 -- terrain under the districts; the road and pavement parts sit just above it
Island.SAMPLE_STEP = 16
Island.ROAD_WIDTH = 40
Island.ROAD_LIFT = 0.6 -- a road part's top is this far above its sample height

-- World box the terrain tool works in.
Island.BOX = { x0 = -6656, x1 = 10752, z0 = -6656, z1 = 6656 }

export type Rect = { name: string, x0: number, x1: number, z0: number, z1: number }

-- Flat ground, kept exactly where the street grid, the Lockup, the test track and the old town stand.
Island.PADS = {
	{ name = "City", x0 = -2000, x1 = 3700, z0 = -1330, z1 = 1330 },
	{ name = "Harborside", x0 = -3192, x1 = -1900, z0 = -1212, z1 = 70 },
	{ name = "TestTrack", x0 = -570, x1 = 940, z0 = -3020, z1 = -1900 },
	{ name = "OldTown", x0 = 2760, x1 = 4200, z0 = -2300, z1 = -1480 },
	{ name = "OldTownRoad", x0 = 3128, x1 = 3208, z0 = -1480, z1 = -1330 },
} :: { Rect }

-- The harbour town south of Eastside. Its quay is the pad's south edge, on the marina bay.
Island.OLD_TOWN = {
	x0 = 2760,
	x1 = 4200,
	z0 = -2300,
	z1 = -1480,
	quayZ = -2300,
	mainStreetX = 3168, -- lines up with an Eastside street; the access road comes down it from z = -816
	accessFromZ = -816,
}

-- Land: ellipses { cx, cz, rx, rz }. The island is their union, roughened by noise.
local LOBES = {
	{ 900, 0, 4600, 2300 }, -- the city plain
	{ 1500, 2600, 4200, 2400 }, -- north highlands
	{ 5600, -300, 3300, 2600 }, -- east lobe
	{ 300, -2700, 2900, 2000 }, -- south lobe
	{ -3300, 2300, 1900, 1300 }, -- north-west headland
	{ -2900, -3000, 1500, 1100 }, -- south-west headland
	{ -5600, -300, 420, 300 }, -- islets
	{ 9800, 2400, 600, 450 },
	{ 3000, -5600, 520, 380 },
	{ -1500, 5900, 480, 360 },
	{ 7200, -3900, 380, 300 },
}

-- Bays cut out of the land, same form. Pads win over bays: that edge is a quay.
local BAYS = {
	{ -3700, -1100, 1500, 1350 }, -- harbour bay, west and south of Harborside
	{ 3500, -2800, 950, 700 }, -- marina bay, south of the old town
	{ 1900, 4700, 700, 500 }, -- a cove on the north coast
	{ 8300, -500, 500, 800 }, -- a cove on the east coast
}

-- High ground: { cx, cz, radius, peak }.
local MASSIFS = {
	{ 1800, 3400, 1900, 380 },
	{ -200, 3000, 1300, 240 },
	{ 6300, 300, 1700, 300 },
	{ 7300, -1500, 1100, 190 },
	{ -1500, -3400, 1000, 150 },
	{ 1900, -3700, 900, 120 },
	{ -2900, -3100, 800, 110 },
	{ -3400, 2400, 900, 170 },
}

export type Road = { name: string, points: { { number } } }

-- Winding roads outside the grid: control points { x, z }, joined by a smooth curve. Each starts and ends on a
-- street of the grid or on another of these roads. Players drive them; traffic stays on the grid.
Island.ROADS = {
	{
		name = "NorthShore",
		points = {
			{ 3588, 0 },
			{ 4400, 0 },
			{ 5150, 650 },
			{ 5500, 1750 },
			{ 4700, 2350 },
			{ 3700, 2150 },
			{ 2600, 1850 },
			{ 1200, 2000 },
			{ -300, 1850 },
			{ -1700, 1750 },
			{ -2550, 1250 },
			{ -2450, 500 },
			{ -2376, 24 },
		},
	},
	{
		name = "EastLoop",
		points = {
			{ 4400, 0 },
			{ 5300, -550 },
			{ 6400, -1250 },
			{ 7700, -900 },
			{ 8050, 400 },
			{ 7500, 1650 },
			{ 6400, 2050 },
			{ 5500, 1750 },
		},
	},
	{
		name = "SouthCoast",
		points = {
			{ 2760, -2200 },
			{ 2300, -2150 },
			{ 1700, -1800 },
			{ 900, -1650 },
			{ -300, -1620 },
			{ -1300, -1600 },
			{ -1800, -1450 },
			{ -1980, -1212 },
		},
	},
} :: { Road }

local STREET_TOP = 0.05 -- City.ROAD_TOP: where a coast road meets a street its surface is level with it

local function smooth(t: number): number
	local c = math.clamp(t, 0, 1)
	return c * c * (3 - 2 * c)
end

local function noise(x: number, z: number, scale: number, seed: number): number
	return math.clamp(math.noise(x / scale, seed, z / scale) * 1.6, -1, 1)
end

-- Signed distance (about, in studs) to an ellipse: positive inside.
local function inside(e: { number }, x: number, z: number): number
	local dx, dz = (x - e[1]) / e[3], (z - e[2]) / e[4]
	return (1 - math.sqrt(dx * dx + dz * dz)) * math.min(e[3], e[4])
end

function Island.shore(x: number, z: number): number
	local land = -math.huge
	for _, lobe in LOBES do
		land = math.max(land, inside(lobe, x, z))
	end
	land += 130 * noise(x, z, 760, 11.3) + 48 * noise(x, z, 240, 4.7)
	for _, bay in BAYS do
		land = math.min(land, -inside(bay, x, z) + 30 * noise(x, z, 300, 8.1))
	end
	return land
end

-- Distance outside a rectangle (0 inside).
local function outside(r: Rect, x: number, z: number): number
	local dx = math.max(r.x0 - x, 0, x - r.x1)
	local dz = math.max(r.z0 - z, 0, z - r.z1)
	return math.sqrt(dx * dx + dz * dz)
end

function Island.padDistance(x: number, z: number): number
	local best = math.huge
	for _, pad in Island.PADS do
		best = math.min(best, outside(pad, x, z))
	end
	return best
end

-- The land with no pads and no roads: beaches, rolling ground, hills and mountains; the sea floor out at sea.
function Island.natural(x: number, z: number): number
	local s = Island.shore(x, z)
	if s <= 0 then
		return math.max(Island.SEA_FLOOR, Island.WATER_TOP - 3 + s * 0.13)
	end
	local cliff = smooth((noise(x, z, 1500, 21.9) - 0.15) / 0.35) -- 1 where the coast is a cliff
	local rise = smooth(s / (170 - 110 * cliff))
	local inland = smooth((s - 50) / (430 - 250 * cliff))
	local h = Island.WATER_TOP + rise * (6 + 22 * cliff)
	h += inland * (16 + 16 * noise(x, z, 620, 2.2) + 7 * noise(x, z, 150, 9.4))
	for _, m in MASSIFS do
		local dx, dz = x - m[1], z - m[2]
		local d = math.sqrt(dx * dx + dz * dz) / m[3]
		if d < 1 then
			local bump = (1 - d * d) * (1 - d * d)
			local rough = 0.62 + 0.3 * noise(x, z, 520, 13.7 + m[4]) + 0.13 * noise(x, z, 130, 6.6)
			h += inland * m[4] * bump * rough
		end
	end
	return h
end

local PAD_BLEND = 320

function Island.ground(x: number, z: number): number
	local d = Island.padDistance(x, z)
	if d <= 0 then
		return Island.PAD_TOP
	end
	local h = Island.natural(x, z)
	if d >= PAD_BLEND then
		return h
	end
	if Island.shore(x, z) <= 0 then
		return h -- a pad beside the sea keeps a sheer edge: a quay
	end
	return Island.PAD_TOP + (h - Island.PAD_TOP) * smooth(d / PAD_BLEND)
end

export type Sample = { pos: Vector3, dir: Vector3 }

local sampleCache: { [string]: { Sample } }? = nil
local hashCache: { [number]: { Sample } }? = nil
local HASH = 128

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	local a = p0 * 2 - p1 * 5 + p2 * 4 - p3
	local b = p1 * 3 - p0 - p2 * 3 + p3
	return (p1 * 2 + (p2 - p0) * t + a * t2 + b * t3) * 0.5
end

local function buildSamples(): { [string]: { Sample } }
	local out: { [string]: { Sample } } = {}
	for _, road in Island.ROADS do
		local pts: { Vector3 } = {}
		for _, p in road.points do
			table.insert(pts, Vector3.new(p[1], 0, p[2]))
		end
		-- A fine curve first, then points every SAMPLE_STEP along it.
		local fine: { Vector3 } = {}
		for i = 1, #pts - 1 do
			local p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, #pts)]
			for k = 0, 39 do
				table.insert(fine, catmull(p0, p1, p2, p3, k / 40))
			end
		end
		table.insert(fine, pts[#pts])
		local flat: { Vector3 } = { fine[1] }
		local carried = 0
		for i = 2, #fine do
			local a, b = fine[i - 1], fine[i]
			local len = (b - a).Magnitude
			while carried + len >= Island.SAMPLE_STEP do
				local t = (Island.SAMPLE_STEP - carried) / len
				a = a:Lerp(b, t)
				len = (b - a).Magnitude
				carried = 0
				table.insert(flat, a)
			end
			carried += len
		end
		table.insert(flat, fine[#fine])
		-- Heights: the ground under each point, never under water, averaged along the road so it has no steps.
		local raw: { number } = {}
		for i, p in flat do
			raw[i] = math.max(Island.ground(p.X, p.Z), 1.5)
		end
		-- Each end meets a street of the grid (street level) or a road built earlier (that road's height there).
		local function endHeight(p: Vector3): number
			for _, others in out do
				for _, s in others do
					if (Vector3.new(s.pos.X, 0, s.pos.Z) - p).Magnitude < 40 then
						return s.pos.Y
					end
				end
			end
			return STREET_TOP - Island.ROAD_LIFT
		end
		local first, last = endHeight(flat[1]), endHeight(flat[#flat])
		local span = 26
		local samples: { Sample } = {}
		for i, p in flat do
			local sum, n = 0, 0
			for j = math.max(1, i - span), math.min(#flat, i + span) do
				sum += raw[j]
				n += 1
			end
			local fromStart, fromEnd = (i - 1) / span, (#flat - i) / span
			local target = if fromStart < fromEnd then first else last
			local ease = smooth(math.min(fromStart, fromEnd))
			local y = (sum / n) * ease + target * (1 - ease)
			local ahead = flat[math.min(i + 1, #flat)] - flat[math.max(i - 1, 1)]
			samples[i] = { pos = Vector3.new(p.X, y, p.Z), dir = Vector3.new(ahead.X, 0, ahead.Z).Unit }
		end
		out[road.name] = samples
	end
	return out
end

function Island.roadSamples(): { [string]: { Sample } }
	local cached = sampleCache
	if cached == nil then
		cached = buildSamples()
		sampleCache = cached
	end
	return cached
end

local function hashKey(i: number, j: number): number
	return (i + 2048) * 4096 + (j + 2048)
end

local function roadHash(): { [number]: { Sample } }
	local cached = hashCache
	if cached == nil then
		cached = {}
		for _, samples in Island.roadSamples() do
			for _, s in samples do
				local key = hashKey(math.floor(s.pos.X / HASH), math.floor(s.pos.Z / HASH))
				local list = cached[key] or {}
				cached[key] = list
				table.insert(list, s)
			end
		end
		hashCache = cached
	end
	return cached
end

-- Distance to the nearest road sample within reach, and that sample's height.
function Island.nearestRoad(x: number, z: number): (number, number)
	local hash = roadHash()
	local cx, cz = math.floor(x / HASH), math.floor(z / HASH)
	local best, y = math.huge, 0
	for i = cx - 1, cx + 1 do
		for j = cz - 1, cz + 1 do
			local list = hash[hashKey(i, j)]
			if list ~= nil then
				for _, s in list do
					local dx, dz = x - s.pos.X, z - s.pos.Z
					local d = dx * dx + dz * dz
					if d < best then
						best, y = d, s.pos.Y
					end
				end
			end
		end
	end
	return math.sqrt(best), y
end

local ROAD_FLAT = Island.ROAD_WIDTH / 2 + 10
local ROAD_BLEND = 90

function Island.height(x: number, z: number): (number, string)
	if Island.padDistance(x, z) <= 0 then
		return Island.PAD_TOP, "pad"
	end
	local h = Island.ground(x, z)
	local d, y = Island.nearestRoad(x, z)
	if d < ROAD_FLAT + ROAD_BLEND then
		local bed = y - 0.7
		if d <= ROAD_FLAT then
			return bed, "road"
		end
		return bed + (h - bed) * smooth((d - ROAD_FLAT) / ROAD_BLEND), "land"
	end
	if Island.shore(x, z) <= 0 then
		return h, "sea"
	end
	return h, "land"
end

return Island
