--!strict
-- City layout numbers (GAME_PROMPT 7.2 dimensions, section 8 layout). North is +Z.
-- Downtown: a 6 x 6 grid of 320-stud blocks around the origin. Streets are 2+2 lanes
-- of 12 studs (48 wide) with 14-stud sidewalks, so the block pitch is 396 and
-- Downtown spans +-1212 studs.

local City = {}

City.Downtown = {
	blocks = 6,
	blockSize = 320,
	streetWidth = 48,
	sidewalk = 14,
	laneWidth = 12,
	lanesPerDirection = 2,
	curb = 0.5,
	speedLimit = 48, -- studs/s, about 30 mph
	-- Lane nodes sit this far from an intersection's center (behind the crosswalk).
	stopDistance = 36,
	-- Crosswalk centerline, measured from the intersection center.
	crosswalkDistance = 31,
	crosswalkWidth = 10,
}

City.ROAD_TOP = 0.05
City.SIDEWALK_TOP = 0.55
City.GROUND_TOP = 0

-- The Phase 1 test track sits south of Downtown.
City.TEST_TRACK_OFFSET = Vector3.new(0, 0, -2200)

function City.pitch(): number
	local d = City.Downtown
	return d.blockSize + 2 * d.sidewalk + d.streetWidth
end

function City.halfExtent(): number
	local d = City.Downtown
	return (d.blocks * City.pitch() + d.streetWidth) / 2
end

-- Centerline coordinate of street i (0..blocks), on either axis.
function City.streetCenter(i: number): number
	return -City.halfExtent() + City.Downtown.streetWidth / 2 + i * City.pitch()
end

-- Center of block (bx, bz), each 0..blocks-1.
function City.blockCenter(bx: number, bz: number): Vector3
	local half = City.pitch() / 2
	return Vector3.new(City.streetCenter(bx) + half, 0, City.streetCenter(bz) + half)
end

function City.intersectionId(i: number, j: number): string
	return `I{i}_{j}`
end

-- Headings 0..3: +X, +Z, -X, -Z. Driving is on the right: right(d) = (d + 1) % 4,
-- because a car facing h has RightVector (-h.Z, 0, h.X).
City.HEADINGS = { Vector3.new(1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(-1, 0, 0), Vector3.new(0, 0, -1) }

function City.heading(d: number): Vector3
	return City.HEADINGS[d % 4 + 1]
end

function City.rightOf(d: number): number
	return (d + 1) % 4
end

function City.leftOf(d: number): number
	return (d + 3) % 4
end

-- "EW" for headings along X, "NS" along Z.
function City.axisOf(d: number): string
	return if d % 2 == 0 then "EW" else "NS"
end

-- Sites for later phases (positions only): block coordinates and a name.
City.SITES = {
	{ name = "FirstVeranoBank", block = { 2, 3 } },
	{ name = "MarisolJewelers", block = { 3, 2 } },
	{ name = "CarDealership", block = { 0, 1 } },
	{ name = "DowntownApartment", block = { 4, 3 } },
	{ name = "VeranoPD", block = { 1, 4 } },
	{ name = "StInesMedical", block = { 4, 1 } },
}

-- Blocks left open as plazas (no towers).
City.PLAZAS = { { 2, 2 }, { 3, 4 }, { 5, 0 } }

-- Phase 3: Eastside and the connector roads (GAME_PROMPT section 8).
-- Eastside is a 4 x 4 grid of low-rise blocks with the same pitch as Downtown, east of
-- it. Its intersections sit at x = originX + pitch * k and z = streetCenter(rowStart + r).
City.Eastside = {
	originX = 1980,
	cols = 4, -- blocks east-west
	rows = 4, -- blocks north-south
	rowStart = 1, -- first Downtown street index its rows line up with
}

-- East-west roads from Downtown's east edge to Eastside's west edge, one segment each.
-- The z = 0 road is the Route 9 stretch.
City.CONNECTORS = {
	{ row = 1, speed = 48, road = "" },
	{ row = 3, speed = 64, road = "Route9" },
	{ row = 5, speed = 48, road = "" },
}

-- The Lockup compound (graybox), on the grass north of Eastside.
City.LOCKUP_CENTER = Vector3.new(2772, 0, 980)
City.LOCKUP_SIZE = 260

-- Eastside sites: block coordinates (col, row) inside Eastside.
City.EASTSIDE_SITES = {
	{ name = "SunnyMart", block = { 1, 1 }, kind = "store" },
	{ name = "BaylineGas", block = { 3, 2 }, kind = "gas" },
	{ name = "EastsideSafehouse", block = { 2, 3 }, kind = "safehouse" },
	{ name = "GunShop", block = { 0, 2 }, kind = "gunshop" },
	{ name = "BusTerminal", block = { 3, 0 }, kind = "plain" },
}

function City.eastsideStreetX(k: number): number
	return City.Eastside.originX + k * City.pitch()
end

function City.eastsideStreetZ(r: number): number
	return City.streetCenter(City.Eastside.rowStart + r)
end

function City.eastsideBlockCenter(c: number, r: number): Vector3
	local half = City.pitch() / 2
	return Vector3.new(City.eastsideStreetX(c) + half, 0, City.eastsideStreetZ(r) + half)
end

-- Phase 4: Harborside (GAME_PROMPT section 8), a 3 x 3 low-rise grid south-west of
-- Downtown on the water. Street x = originX + pitch * k (k = 0..cols); street z =
-- streetCenter(rowStart + r). Two connectors run east to Downtown's west edge.
City.Harborside = {
	originX = -3168,
	cols = 3,
	rows = 3,
	rowStart = 0,
}

City.WEST_CONNECTORS = {
	{ row = 1, speed = 48, road = "" },
	{ row = 3, speed = 64, road = "Route9" },
}

City.HARBORSIDE_SITES = {
	{ name = "HarborSafehouse", block = { 0, 1 }, kind = "safehouse" },
	{ name = "HarborsideMart", label = "PIER STOP", block = { 2, 0 }, kind = "store" },
}

-- Blocks on the waterfront: container stacks and cranes instead of warehouses.
City.HARBORSIDE_DOCKS = { { 0, 0 }, { 1, 0 } }

-- Water planes (x0, z0, x1, z1), drawn just above the ground.
City.WATER = {
	{ -4096, -4096, -1800, -1400 },
	{ -4096, -1400, -3400, 400 },
}

function City.harborStreetX(k: number): number
	return City.Harborside.originX + k * City.pitch()
end

function City.harborStreetZ(r: number): number
	return City.streetCenter(City.Harborside.rowStart + r)
end

function City.harborBlockCenter(c: number, r: number): Vector3
	local half = City.pitch() / 2
	return Vector3.new(City.harborStreetX(c) + half, 0, City.harborStreetZ(r) + half)
end

export type Intersection = {
	id: string,
	x: number,
	z: number,
	district: string,
	nb: { [number]: string }, -- heading (0..3) -> neighbor intersection id
}

export type Segment = { a: string, b: string, dir: number, speed: number, road: string }

-- Every intersection and every street segment of the city, built from the numbers
-- above. Segments run in heading 0 (+X) or 1 (+Z), from a to b; both directions are
-- driven. Used by the graybox generator and the minimap.
function City.network(): ({ [string]: Intersection }, { Segment })
	local ints: { [string]: Intersection } = {}
	local segs: { Segment } = {}
	local function add(id: string, x: number, z: number, district: string)
		ints[id] = { id = id, x = x, z = z, district = district, nb = {} }
	end
	local function seg(a: string, b: string, dir: number, speed: number, road: string)
		table.insert(segs, { a = a, b = b, dir = dir, speed = speed, road = road })
		ints[a].nb[dir] = b
		ints[b].nb[(dir + 2) % 4] = a
	end
	local n = City.Downtown.blocks
	for i = 0, n do
		for j = 0, n do
			add(City.intersectionId(i, j), City.streetCenter(i), City.streetCenter(j), "Downtown")
		end
	end
	for i = 0, n do
		for j = 0, n do
			if i < n then
				seg(City.intersectionId(i, j), City.intersectionId(i + 1, j), 0, City.Downtown.speedLimit, "")
			end
			if j < n then
				seg(City.intersectionId(i, j), City.intersectionId(i, j + 1), 1, City.Downtown.speedLimit, "")
			end
		end
	end
	local e = City.Eastside
	local function eid(k: number, r: number): string
		return `E{k}_{r}`
	end
	for k = 0, e.cols do
		for r = 0, e.rows do
			add(eid(k, r), City.eastsideStreetX(k), City.eastsideStreetZ(r), "Eastside")
		end
	end
	for k = 0, e.cols do
		for r = 0, e.rows do
			if k < e.cols then
				seg(eid(k, r), eid(k + 1, r), 0, City.Downtown.speedLimit, "")
			end
			if r < e.rows then
				seg(eid(k, r), eid(k, r + 1), 1, City.Downtown.speedLimit, "")
			end
		end
	end
	for _, c in City.CONNECTORS do
		seg(City.intersectionId(n, c.row), eid(0, c.row - e.rowStart), 0, c.speed, c.road)
	end
	local h = City.Harborside
	local function hid(k: number, r: number): string
		return `H{k}_{r}`
	end
	for k = 0, h.cols do
		for r = 0, h.rows do
			add(hid(k, r), City.harborStreetX(k), City.harborStreetZ(r), "Harborside")
		end
	end
	for k = 0, h.cols do
		for r = 0, h.rows do
			if k < h.cols then
				seg(hid(k, r), hid(k + 1, r), 0, City.Downtown.speedLimit, "")
			end
			if r < h.rows then
				seg(hid(k, r), hid(k, r + 1), 1, City.Downtown.speedLimit, "")
			end
		end
	end
	for _, c in City.WEST_CONNECTORS do
		seg(hid(h.cols, c.row - h.rowStart), City.intersectionId(0, c.row), 0, c.speed, c.road)
	end
	return ints, segs
end

return City
