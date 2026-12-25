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

export type Rect = { name: string, x0: number, x1: number, z0: number, z1: number, y: number? }

-- Flat ground, one pad per district. y = height of the ground (PAD_TOP when missing); streets lie 1.05 above it.
Island.PADS = {
	{ name = "City", x0 = -2000, x1 = 4180, z0 = -1330, z1 = 1330 },
	{ name = "Harborside", x0 = -3192, x1 = -1900, z0 = -1212, z1 = 70 },
	{ name = "Airport", x0 = -2320, x1 = -1330, z0 = 60, z1 = 1400 },
	{ name = "Westbrook", x0 = -3600, x1 = -2340, z0 = 240, z1 = 1190, y = 1 },
	{ name = "Uptown", x0 = -1330, x1 = 2620, z0 = 1330, z1 = 2330 },
	{ name = "RailCorridor", x0 = -2150, x1 = 3950, z0 = -1480, z1 = -1330 },
	{ name = "SouthMid", x0 = -570, x1 = 1120, z0 = -1900, z1 = -1480 },
	{ name = "TestTrack", x0 = -570, x1 = 940, z0 = -3020, z1 = -1900 },
	{ name = "OldTown", x0 = 2760, x1 = 4200, z0 = -2300, z1 = -1480 },
	{ name = "Southport", x0 = -2150, x1 = -570, z0 = -3010, z1 = -1480 },
	{ name = "Eastvale", x0 = 4180, x1 = 5480, z0 = -1080, z1 = 1180 },
	{ name = "Palmera", x0 = 4420, x1 = 6460, z0 = -2400, z1 = -1480, y = 2 },
	{ name = "Sunfield", x0 = 3360, x1 = 5060, z0 = 1760, z1 = 3060, y = 10 },
	{ name = "Northridge", x0 = -1400, x1 = 260, z0 = 2560, z1 = 3760, y = 16 },
	{ name = "Baywood", x0 = 1120, x1 = 2460, z0 = -3160, z1 = -1760 },
	{ name = "RingBend", x0 = 2600, x1 = 3000, z0 = 1330, z1 = 1790 },
	{ name = "RingBend2", x0 = 3000, x1 = 3360, z0 = 1330, z1 = 1560 },
	{ name = "Valley", x0 = -4260, x1 = -1620, z0 = 1520, z1 = 2880, y = 8 },
	{ name = "Works", x0 = -4000, x1 = -2500, z0 = -3560, z1 = -2700, y = 6 },
	{ name = "Vineyards", x0 = -640, x1 = 2300, z0 = -4060, z1 = -3380, y = 8 },
	{ name = "Golf", x0 = 5560, x1 = 6720, z0 = 1500, z1 = 2300, y = 14 },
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
	{ 1700, 3480, 1650, 330 }, -- Mount Verano
	{ 6500, 420, 1350, 210 }, -- the east hills
	{ 7300, -1500, 800, 90 },
}

export type Road = { name: string, points: { { number } } }

-- Winding roads outside the grid: control points { x, z }, joined by a smooth curve. Each starts and ends on a
-- street of the grid or on another of these roads. Players drive them; traffic stays on the grid.
Island.ROADS = {
	{
		name = "ValleyRoad",
		points = {
			{ -2376, 24 },
			{ -2410, 260 },
			{ -2440, 500 },
			{ -2440, 900 },
			{ -2390, 1180 },
			{ -2300, 1500 },
			{ -2300, 2200 },
			{ -2300, 2840 },
			{ -2060, 3080 },
			{ -1720, 3140 },
			{ -1400, 3130 },
		},
	},
	{ name = "NorthridgeRoad", points = { { -792, 2244 }, { -792, 2400 }, { -700, 2560 } } },
	{
		name = "MountRoad",
		points = {
			{ 792, 2244 },
			{ 800, 2430 },
			{ 560, 2640 },
			{ 620, 2880 },
			{ 1000, 2860 },
			{ 1240, 3060 },
			{ 1700, 2980 },
			{ 2150, 3080 },
			{ 2500, 2840 },
			{ 2820, 2500 },
			{ 3360, 2410 },
		},
	},
	{
		name = "NorthCoast",
		points = {
			{ 260, 3130 },
			{ 420, 3480 },
			{ 520, 3880 },
			{ 1000, 4060 },
			{ 1650, 4000 },
			{ 2300, 3920 },
			{ 3000, 3880 },
			{ 3560, 3620 },
			{ 3860, 3320 },
			{ 3900, 3060 },
		},
	},
	{
		name = "EastHills",
		points = {
			{ 5480, 0 },
			{ 5760, 60 },
			{ 6060, -240 },
			{ 6480, -140 },
			{ 6800, 200 },
			{ 7200, 160 },
			{ 7460, -320 },
			{ 7340, -900 },
			{ 6960, -1300 },
			{ 6700, -1530 },
			{ 6492, -1598 },
			{ 6343, -1614 },
		},
	},
	{
		name = "CapeRoad",
		points = {
			{ 7200, 160 },
			{ 7400, 700 },
			{ 7200, 1250 },
			{ 6850, 1700 },
			{ 6400, 1900 },
			{ 5900, 1900 },
			{ 5400, 2150 },
			{ 5060, 2400 },
		},
	},
	{
		name = "SouthFarmRoad",
		points = {
			{ 1800, -3160 },
			{ 1760, -3320 },
			{ 1450, -3400 },
			{ 900, -3400 },
			{ 200, -3400 },
			{ -500, -3400 },
			{ -900, -3260 },
			{ -1122, -2979 },
		},
	},
	{
		name = "PineRoad",
		points = {
			{ -1720, 3140 },
			{ -1960, 3460 },
			{ -1880, 3860 },
			{ -1400, 4120 },
			{ -760, 4220 },
			{ -120, 4080 },
			{ 520, 3880 },
		},
	},
	{
		name = "SouthCoast",
		points = {
			{ -2500, -2980 },
			{ -2360, -3300 },
			{ -1960, -3650 },
			{ -1400, -3800 },
			{ -900, -3640 },
			{ -500, -3400 },
		},
	},
	{ name = "PowerRoad", points = { { -1904, -2303 }, { -2150, -2400 }, { -2380, -2660 }, { -2500, -2980 } } },
	{ name = "BaywoodLink", points = { { 1700, -1455 }, { 1700, -1600 }, { 1700, -1760 } } },
	{ name = "MarinaRoad", points = { { 2760, -2200 }, { 2610, -2210 }, { 2460, -2260 } } },
	{ name = "SunfieldRoad", points = { { 4830, 1180 }, { 4820, 1330 }, { 4680, 1560 }, { 4600, 1760 } } },
	{
		name = "PalmeraRoad",
		points = { { 4830, -1080 }, { 4830, -1220 }, { 4800, -1420 }, { 4785, -1627 }, { 4801, -1776 } },
	},
	{ name = "SeaviewRoad", points = { { 4200, -1900 }, { 4310, -1880 }, { 4500, -1880 } } },
} :: { Road }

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

function Island.pad(name: string): Rect
	for _, pad in Island.PADS do
		if pad.name == name then
			return pad
		end
	end
	error(`no pad {name}`)
end

-- The height streets have here: 1.05 above the nearest pad.
function Island.streetLevel(x: number, z: number): number
	local best, y = math.huge, Island.PAD_TOP
	for _, pad in Island.PADS do
		local d = outside(pad, x, z)
		if d < best then
			best, y = d, pad.y or Island.PAD_TOP
		end
	end
	return y + 1.05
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
	-- Inside a pad: its height. Near pads: natural ground blended towards them, the nearest counting most.
	local open, sum, weights = 1, 0, 0
	for _, pad in Island.PADS do
		local d = outside(pad, x, z)
		if d <= 0 then
			return pad.y or Island.PAD_TOP
		end
		if d < PAD_BLEND then
			local w = 1 - smooth(d / PAD_BLEND)
			open *= 1 - w
			sum += w / d * (pad.y or Island.PAD_TOP)
			weights += w / d
		end
	end
	local h = Island.natural(x, z)
	if weights == 0 then
		return h
	end
	if Island.shore(x, z) <= 0 then
		return h -- a pad beside the sea keeps a sheer edge: a quay
	end
	return h * open + sum / weights * (1 - open)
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
			raw[i] = if Island.padDistance(p.X, p.Z) <= 0
				then Island.streetLevel(p.X, p.Z) - Island.ROAD_LIFT
				else math.max(Island.ground(p.X, p.Z), 1.5)
		end
		-- Each end meets a street of the grid (street level) or a road built earlier (that road's height there).
		local function endHeight(p: Vector3): number
			local near, y = 40, nil
			for _, others in out do
				for _, s in others do
					local d = (Vector3.new(s.pos.X, 0, s.pos.Z) - p).Magnitude
					if d < near then
						near, y = d, s.pos.Y
					end
				end
			end
			if y then
				return y
			end
			return Island.streetLevel(p.X, p.Z) - Island.ROAD_LIFT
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
			local reach = math.max(1, math.min(span, (#flat - 1) / 2)) -- short roads reach their middle fully eased
			local fromStart, fromEnd = (i - 1) / reach, (#flat - i) / reach
			local target = if fromStart < fromEnd then first else last
			local ease = smooth(math.min(fromStart, fromEnd))
			local y = (sum / n) * ease + target * (1 - ease)
			local ahead = flat[math.min(i + 1, #flat)] - flat[math.max(i - 1, 1)]
			samples[i] = { pos = Vector3.new(p.X, y, p.Z), dir = Vector3.new(ahead.X, 0, ahead.Z).Unit }
		end
		-- Never steeper than 13 in 100: cut the tops until every step fits, from both ends.
		local step = Island.SAMPLE_STEP * 0.13
		local function cap(i: number, before: number)
			local at, limit = samples[i].pos, samples[before].pos.Y + step
			if at.Y > limit then
				samples[i].pos = Vector3.new(at.X, limit, at.Z)
			end
		end
		for i = 2, #samples do
			cap(i, i - 1)
		end
		for i = #samples - 1, 1, -1 do
			cap(i, i + 1)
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
	local d, y = Island.nearestRoad(x, z)
	if Island.padDistance(x, z) <= 0 then
		-- Where a road climbs onto a pad it still runs below the pad's level for a while: cut its bed into the edge.
		local level = Island.streetLevel(x, z) - 1.05
		local bed = y - 0.7
		if bed < level - 0.2 and d < ROAD_FLAT + 40 then
			return bed + (level - bed) * smooth((d - ROAD_FLAT) / 40), "pad"
		end
		return level, "pad"
	end
	local h = Island.ground(x, z)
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
