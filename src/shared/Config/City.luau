-- The city plan: one source of truth for the street builder, the lot builder, the traffic graph and the minimap.
-- Laid out the way real cities are: a straight downtown grid whose avenues run on into an uptown of longer blocks, one
-- grand diagonal, neighbouring districts turned to their own angle (the coast, the railway), an organic old town, and
-- curving suburbs where cul-de-sacs feed a collector street. North is +Z.
--   GRIDS   districts with 48-stud, four-lane streets; computer traffic and pedestrians use these
--   LINKS   four-lane roads that join those grids
--   locals() every other street as a polyline: Chinatown, Southport, Palmera, the suburbs, farm lanes, access roads
local Island = require(script.Parent.Island)

local City = {}

City.Downtown = {
	blocks = 6,
	blockSize = 320,
	streetWidth = 48,
	sidewalk = 14,
	laneWidth = 12,
	lanesPerDirection = 2, -- one to drive in; the outer 9.5 studs are for parked cars, and a turning pocket at the lights
	driveOffset = 7, -- centre of the driving lane
	pocketOffset = 18.5, -- centre of the right-turn pocket, and of a bus at its stop
	pocketLength = 44,
	parkOffset = 19.5, -- centre of a parked car
	parkLine = 14.6,
	parkBay = 23,
	curb = 0.5,
	speedLimit = 48, -- studs/s, about 30 mph
	stopDistance = 36, -- lane nodes sit this far from an intersection's centre
	crosswalkDistance = 31,
	crosswalkWidth = 10,
}

City.ROAD_TOP = 0.05
City.SIDEWALK_TOP = 0.55
City.GROUND_TOP = 0
City.TEST_TRACK_OFFSET = Vector3.new(0, 0, -2200)

local function range(from, step, count)
	local list = {}
	for i = 0, count do
		list[i + 1] = from + step * i
	end
	return list
end

-- us / vs: street centre lines along the grid's own two axes. Intersection ids are prefix .. column .. "_" .. row.
City.GRIDS = {
	{
		prefix = "I",
		district = "Downtown",
		x = 0,
		z = 0,
		yaw = 0,
		us = range(-1188, 396, 6),
		vs = { -1188, -792, -396, 0, 396, 792, 1188, 1452, 1716, 1980, 2244 },
	},
	{
		prefix = "E",
		district = "Eastside",
		x = 2772,
		z = -12,
		yaw = 16,
		us = range(-720, 360, 4),
		vs = range(-720, 360, 4),
	},
	{
		prefix = "H",
		district = "Harborside",
		x = 0,
		z = 0,
		yaw = 0,
		us = range(-3168, 396, 3),
		vs = range(-1188, 396, 3),
	},
}
City.UPTOWN_ROW = 6 -- Downtown grid rows from here north are Uptown

-- Headings at the two ends: 0 +u, 1 +v, 2 -u, 3 -v (the grid's own axes); da leaves a, db is the heading on arrival at b.
City.LINKS = {
	{ a = "I6_3", da = 0, b = "E0_1", db = 0, via = { { 1740, 0 }, { 1850, -45 } }, speed = 64, road = "Route9" },
	{
		a = "I6_1",
		da = 0,
		b = "E1_0",
		db = 1,
		via = { { 1930, -792 }, { 2160, -790 }, { 2203, -690 } },
		speed = 48,
		road = "",
	},
	{ a = "H3_0", da = 0, b = "I0_0", db = 0, via = {}, speed = 48, road = "" },
	{ a = "H3_1", da = 0, b = "I0_1", db = 0, via = {}, speed = 48, road = "" },
	{ a = "H3_2", da = 0, b = "I0_2", db = 0, via = {}, speed = 48, road = "" },
	{ a = "H3_3", da = 0, b = "I0_3", db = 0, via = {}, speed = 64, road = "Route9" },
}

-- The grand diagonal: Meridian Avenue cuts these downtown blocks corner to corner (south-west to north-east).
City.DIAGONAL = {
	from = { -1188, -396 },
	to = { 396, 1188 },
	blocks = { ["0_2"] = true, ["1_3"] = true, ["2_4"] = true, ["3_5"] = true },
}

-- Where a street crosses the railway: { x, z } on the track, direction along the street.
City.CROSSINGS = { { -1188, -1372 }, { 396, -1372 } }

City.SITES = {
	{ name = "FirstVeranoBank", block = { 2, 3 } },
	{ name = "MarisolJewelers", block = { 3, 2 } },
	{ name = "CarDealership", block = { 0, 1 } },
	{ name = "DowntownApartment", block = { 4, 3 } },
	{ name = "VeranoPD", block = { 1, 4 } },
	{ name = "StInesMedical", block = { 4, 1 } },
	{ name = "HalcyonTower", block = { 3, 3 } },
}
City.EASTSIDE_SITES = {
	{ name = "SunnyMart", block = { 1, 1 }, kind = "store" },
	{ name = "BaylineGas", block = { 3, 2 }, kind = "gas" },
	{ name = "EastsideSafehouse", block = { 2, 3 }, kind = "safehouse" },
	{ name = "GunShop", block = { 0, 2 }, kind = "gunshop" },
	{ name = "BusTerminal", block = { 3, 0 }, kind = "plain" },
}
City.HARBORSIDE_SITES = {
	{ name = "HarborSafehouse", block = { 0, 1 }, kind = "safehouse" },
	{ name = "HarborsideMart", label = "PIER STOP", block = { 2, 0 }, kind = "store" },
}
City.LOCKUP_CENTER = Vector3.new(2817, 0, 1021)
City.LOCKUP_SIZE = 260

local function V(p)
	return Vector3.new(p[1], 0, p[2])
end

function City.frame(g)
	return CFrame.new(g.x, 0, g.z) * CFrame.Angles(0, math.rad(g.yaw), 0)
end

function City.axisOf(d)
	return if d % 2 == 0 then "EW" else "NS"
end

-- Corner-cutting: turns a few points into a smooth curve that keeps both ends.
function City.smooth(pts, rounds)
	for _ = 1, rounds or 3 do
		if #pts < 3 then
			return pts
		end
		local out = { pts[1] }
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			if i > 1 then
				table.insert(out, a:Lerp(b, 0.25))
			end
			if i < #pts - 1 then
				table.insert(out, a:Lerp(b, 0.75))
			end
		end
		table.insert(out, pts[#pts])
		pts = out
	end
	return pts
end

-- Every four-lane intersection and segment. int = { id, x, z, district, yaw, nb = { [dir] = id }, seg = { [dir] = segment } };
-- segment = { a, b, da, db, pts (a to b), speed, road }.
local netCache
function City.network()
	if netCache then
		return netCache[1], netCache[2]
	end
	local ints, segs = {}, {}
	local function join(a, da, b, db, via, speed, road)
		local pts = { Vector3.new(ints[a].x, 0, ints[a].z) }
		for _, p in via do
			table.insert(pts, V(p))
		end
		table.insert(pts, Vector3.new(ints[b].x, 0, ints[b].z))
		local s = { a = a, b = b, da = da, db = db, dir = da, pts = City.smooth(pts), speed = speed, road = road }
		table.insert(segs, s)
		ints[a].nb[da], ints[a].seg[da] = b, s
		ints[b].nb[(db + 2) % 4], ints[b].seg[(db + 2) % 4] = a, s
	end
	for _, g in City.GRIDS do
		local cf = City.frame(g)
		for i, u in g.us do
			for j, v in g.vs do
				local p = cf * Vector3.new(u, 0, v)
				local id = `{g.prefix}{i - 1}_{j - 1}`
				local district = if g.prefix == "I" and j - 1 > City.UPTOWN_ROW then "Uptown" else g.district
				ints[id] = { id = id, x = p.X, z = p.Z, district = district, yaw = g.yaw, nb = {}, seg = {} }
			end
		end
		for i = 1, #g.us do
			for j = 1, #g.vs do
				local id = `{g.prefix}{i - 1}_{j - 1}`
				if i < #g.us then
					join(id, 0, `{g.prefix}{i}_{j - 1}`, 0, {}, City.Downtown.speedLimit, "")
				end
				if j < #g.vs then
					join(id, 1, `{g.prefix}{i - 1}_{j}`, 1, {}, City.Downtown.speedLimit, "")
				end
			end
		end
	end
	for _, l in City.LINKS do
		join(l.a, l.da, l.b, l.db, l.via, l.speed, l.road)
	end
	netCache = { ints, segs }
	return ints, segs
end

-- Blocks of the four-lane grids: kerb-to-kerb rectangles (w along the grid's u axis, d along v).
function City.blocks()
	local list = {}
	local s = City.Downtown.streetWidth
	for _, g in City.GRIDS do
		local cf = City.frame(g)
		for i = 1, #g.us - 1 do
			for j = 1, #g.vs - 1 do
				local at = cf * Vector3.new((g.us[i] + g.us[i + 1]) / 2, 0, (g.vs[j] + g.vs[j + 1]) / 2)
				local up = g.prefix == "I" and j - 1 >= City.UPTOWN_ROW
				table.insert(list, {
					key = `{g.prefix}{i - 1}_{j - 1}`,
					prefix = g.prefix,
					district = if up then "Uptown" else g.district,
					i = i - 1,
					j = j - 1,
					cf = CFrame.new(at) * CFrame.Angles(0, math.rad(g.yaw), 0),
					yaw = g.yaw,
					w = g.us[i + 1] - g.us[i] - s,
					d = g.vs[j + 1] - g.vs[j] - s,
					cut = g.prefix == "I" and City.DIAGONAL.blocks[`{i - 1}_{j - 1}`] == true,
				})
			end
		end
	end
	return list
end

-- Small-street grids: 42 studs: a lane each way and parked cars on both sides, with flush pavements.
City.LOCAL_GRIDS = {
	{
		name = "Chinatown",
		x = 1800,
		z = 1370,
		yaw = 10,
		us = { -435, -145, 145, 435 },
		vs = { -650, -390, -130, 130, 390, 650 },
		w = 42,
		s = 7,
	},
	{
		name = "Southport",
		x = -1330,
		z = -2230,
		yaw = 24,
		us = { -495, -165, 165, 495 },
		vs = { -600, -300, 0, 300, 600 },
		w = 42,
		s = 7,
	},
	{
		name = "Palmera",
		x = 5440,
		z = -1920,
		yaw = -6,
		us = { -930, -620, -310, 0, 310, 620, 930 },
		vs = { -330, -60, 210 },
		w = 42,
		s = 7,
	},
}

-- Suburbs: the pad they stand on and their collector streets; cul-de-sacs are grown off the collectors.
City.SUBURBS = {
	{
		pad = "Westbrook",
		seed = 3,
		spines = {
			{ { -2440, 700 }, { -2700, 680 }, { -3050, 760 }, { -3480, 700 } },
		},
	},
	{
		pad = "Northridge",
		seed = 4,
		spines = {
			{ { -1400, 3130 }, { -1100, 3060 }, { -700, 3190 }, { -300, 3080 }, { 260, 3130 } },
			{ { -700, 2560 }, { -640, 2800 }, { -700, 3190 } },
		},
	},
	{
		pad = "Sunfield",
		seed = 9,
		spines = {
			{ { 3360, 2410 }, { 3700, 2480 }, { 4150, 2340 }, { 4600, 2460 }, { 5060, 2400 } },
			{ { 4600, 1760 }, { 4560, 2060 }, { 4600, 2460 } },
			{ { 3900, 3060 }, { 3960, 2750 }, { 3900, 2430 } },
		},
	},
	{
		pad = "Eastvale",
		seed = 14,
		spines = {
			{
				{ 4830, -1080 },
				{ 4770, -700 },
				{ 4900, -330 },
				{ 4830, 0 },
				{ 4760, 380 },
				{ 4890, 780 },
				{ 4830, 1180 },
			},
			{ { 4830, 0 }, { 5150, 50 }, { 5480, 0 } },
		},
	},
	{
		pad = "Baywood",
		seed = 21,
		spines = {
			{ { 1700, -1760 }, { 1640, -2050 }, { 1790, -2400 }, { 1700, -2780 }, { 1800, -3160 } },
			{ { 2460, -2260 }, { 2150, -2300 }, { 1740, -2280 } },
		},
	},
}

-- Single streets: access roads and boulevards on flat ground.
City.STREETS = {
	{ name = "Meridian Avenue", w = 48, s = 14, pts = { { -1188, -396 }, { 396, 1188 } }, straight = true },
	{
		name = "Ring Road",
		w = 40,
		s = 10,
		pts = {
			{ 1188, 2244 },
			{ 1600, 2230 },
			{ 2150, 2190 },
			{ 2520, 1900 },
			{ 2900, 1460 },
			{ 3480, 1290 },
			{ 3980, 1080 },
			{ 4300, 800 },
			{ 4820, 640 },
		},
	},
	{
		name = "Route 9 East",
		w = 40,
		s = 10,
		pts = { { 3464, -210 }, { 3700, -278 }, { 4000, -240 }, { 4350, -60 }, { 4830, 0 } },
	},
	{
		name = "Old Town Road",
		w = 40,
		s = 10,
		pts = { { 3266, -902 }, { 3225, -1050 }, { 3168, -1230 }, { 3168, -1480 } },
	},
	{ name = "Southport Road", w = 40, s = 10, pts = { { -1188, -1188 }, { -1188, -1440 }, { -1237, -1615 } } },
	{ name = "Midline Road", w = 40, s = 10, pts = { { 396, -1188 }, { 396, -1560 } } },
	{
		name = "Quay Road",
		w = 40,
		s = 10,
		pts = { { -1980, -1188 }, { -1980, -1370 }, { -1800, -1460 }, { -1538, -1481 } },
	},
	{
		name = "Southline Boulevard",
		w = 40,
		s = 10,
		pts = {
			{ -634, -1883 },
			{ -580, -1700 },
			{ -400, -1590 },
			{ -100, -1560 },
			{ 760, -1560 },
			{ 1200, -1520 },
			{ 1700, -1455 },
			{ 3168, -1455 },
		},
	},
	{
		name = "Airport Road",
		w = 40,
		s = 10,
		pts = {
			{ -1980, 0 },
			{ -1980, 300 },
			{ -1930, 700 },
			{ -1930, 1150 },
			{ -1800, 1300 },
			{ -1500, 1340 },
			{ -1330, 1420 },
			{ -1188, 1452 },
		},
	},
	{
		name = "Freight Road",
		w = 40,
		s = 10,
		pts = { { 1188, -1188 }, { 1500, -1120 }, { 2000, -1050 }, { 2500, -1080 }, { 2850, -1180 }, { 3168, -1230 } },
	},
	{ name = "Depot Road", w = 40, s = 10, pts = { { 2573, -704 }, { 2545, -800 }, { 2500, -1080 } } },
	{ name = "Casino Drive", w = 36, s = 10, pts = { { 1840, -45 }, { 1850, 200 }, { 1950, 480 }, { 2115, 654 } } },
	{ name = "Lantern Gate", w = 36, s = 10, pts = { { 1188, 792 }, { 1259, 805 } } },
	{ name = "Jade Street", w = 36, s = 10, pts = { { 1188, 1452 }, { 1340, 1490 }, { 1394, 1574 } } },
	{ name = "Tea Street", w = 36, s = 10, pts = { { 1484, 2086 }, { 1480, 2230 } } },
	{ name = "Silk Street", w = 36, s = 10, pts = { { 2341, 1934 }, { 2470, 1930 } } },
	{ name = "Lychee Street", w = 36, s = 10, pts = { { 2160, 910 }, { 2278, 878 } } },
	{ name = "Prison Road", w = 32, s = 8, pts = { { 2797, 729 }, { 2806, 890 } } },
	{
		name = "Speedway Drive",
		w = 36,
		s = 8,
		pts = {
			{ 396, -1560 },
			{ 420, -1760 },
			{ 560, -1960 },
			{ 900, -2060 },
			{ 1120, -2000 },
			{ 1400, -1960 },
			{ 1655, -2000 },
		},
	},
	{
		name = "Works Road",
		w = 32,
		s = 0,
		pts = { { -2500, -2980 }, { -2900, -3060 }, { -3400, -3060 }, { -3960, -3100 } },
	},
	{ name = "Works Lane", w = 32, s = 0, pts = { { -3240, -3060 }, { -3240, -3500 } } },
	{ name = "Vineyard Lane", w = 26, s = 0, dirt = true, pts = { { 620, -3400 }, { 620, -4040 } } },
	{ name = "Orchard Lane", w = 26, s = 0, dirt = true, pts = { { 1500, -3420 }, { 1500, -4040 } } },
	{ name = "Olive Lane", w = 26, s = 0, dirt = true, pts = { { -180, -3400 }, { -180, -4040 } } },
}

-- Farm sections: straight lanes about 640 studs apart, each section three by three fields.
City.FARM = { pad = "Valley", xs = { -4220, -3580, -2940, -2300, -1660 }, zs = { 1560, 2200, 2840 } }

local function level(x, z)
	return Island.streetLevel(x, z)
end

local function sampled(pts, step)
	local out = { pts[1] }
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local n = math.max(1, math.ceil((b - a).Magnitude / step))
		for k = 1, n do
			table.insert(out, a:Lerp(b, k / n))
		end
	end
	return out
end
City.sampled = sampled

-- Position and direction at distance s along a polyline.
function City.along(pts, s)
	for i = 2, #pts do
		local len = (pts[i] - pts[i - 1]).Magnitude
		if s <= len or i == #pts then
			local d = (pts[i] - pts[i - 1]).Unit
			return pts[i - 1] + d * s, d
		end
		s -= len
	end
	return pts[1], Vector3.xAxis
end

function City.length(pts)
	local sum = 0
	for i = 2, #pts do
		sum += (pts[i] - pts[i - 1]).Magnitude
	end
	return sum
end

-- Cul-de-sacs off a suburb's collectors: every 280 studs, alternating sides, bending a little, stopped before they come
-- near another street or the edge; some neighbours are joined into a loop.
local function growSuburb(list, sub)
	local pad = Island.pad(sub.pad)
	local rng = Random.new(sub.seed)
	local taken = {} -- every street point so far: { p, own = its spine, side = 0 for a spine, else which side of it }
	local spines = {}
	for k, points in sub.spines do
		local pts = {}
		for i, p in points do
			pts[i] = V(p)
		end
		pts = City.smooth(pts, 3)
		spines[k] = pts
		table.insert(
			list,
			{ name = `{sub.pad} Drive {k}`, district = sub.pad, w = 36, s = 8, pts = pts, collector = true }
		)
		for _, p in sampled(pts, 24) do
			table.insert(taken, { p = p, own = pts, side = 0 })
		end
	end
	-- Through roads count too, so no court runs into one.
	for _, st in City.STREETS do
		local pts = {}
		for i, p in st.pts do
			pts[i] = V(p)
		end
		for _, p in sampled(City.smooth(pts, 3), 24) do
			if p.X > pad.x0 - 200 and p.X < pad.x1 + 200 and p.Z > pad.z0 - 200 and p.Z < pad.z1 + 200 then
				table.insert(taken, { p = p, own = st, side = 0 })
			end
		end
	end
	local MARGIN = 125
	-- Can a street growing from `own` on `side` pass here, `far` studs out?
	local function room(p, own, side, far)
		if p.X < pad.x0 + MARGIN or p.X > pad.x1 - MARGIN or p.Z < pad.z0 + MARGIN or p.Z > pad.z1 - MARGIN then
			return false
		end
		for _, t in taken do
			local gap
			if t.side == 0 then
				gap = if t.own == own then (if far < 180 then 0 else 165) else 165
			elseif t.own == own then
				gap = if t.side == side then 262 else 0
			else
				gap = 262
			end
			if gap > 0 and (t.p - p).Magnitude < gap then
				return false
			end
		end
		return true
	end
	for _, spine in spines do
		local total = City.length(spine)
		for _, side in { 1, -1 } do
			local s = if side == 1 then 150 else 230
			local last
			while s < total - 100 do
				local at, dir = City.along(spine, s)
				local n = Vector3.new(-dir.Z, 0, dir.X) * side
				local bend = rng:NextNumber(-0.05, 0.05)
				local pts, p, heading = { at }, at, n
				while #pts < 34 do
					heading = (CFrame.Angles(0, bend, 0) * heading).Unit
					local q = p + heading * 24
					if not room(q, spine, side, #pts * 24) then
						break
					end
					if #pts % 7 == 0 then
						bend = rng:NextNumber(-0.05, 0.05)
					end
					table.insert(pts, q)
					p = q
				end
				if #pts >= 9 then
					local road =
						{ name = `{sub.pad} Court {#list}`, district = sub.pad, w = 28, s = 6, pts = pts, bulb = 40 }
					table.insert(list, road)
					for i = 2, #pts do
						table.insert(taken, { p = pts[i], own = spine, side = side })
					end
					-- A loop: this street's end joined to the previous one on the same side.
					if last and rng:NextNumber() < 0.5 then
						local a, b = last.pts[#last.pts], pts[#pts]
						if (a - b).Magnitude < 380 then
							last.bulb, road.bulb = nil, nil
							local out1 = a + (a - last.pts[#last.pts - 1]).Unit * 40
							local out2 = b + (b - pts[#pts - 1]).Unit * 40
							table.insert(
								list,
								{
									name = `{sub.pad} Loop {#list}`,
									district = sub.pad,
									w = 28,
									s = 6,
									pts = City.smooth({ a, out1, out2, b }, 3),
								}
							)
							road = nil
						end
					end
					last = road
					s += 284
				else
					s += 36
				end
			end
		end
	end
end

-- Every street that is not a four-lane grid street: { name, district, w, s, pts, y, bulb?, dirt?, collector? }.
local localCache
function City.locals()
	if localCache then
		return localCache
	end
	local list = {}
	for _, g in City.LOCAL_GRIDS do
		local cf = City.frame(g)
		for i, u in g.us do
			table.insert(
				list,
				{
					name = `{g.name} {i} Street`,
					district = g.name,
					w = g.w,
					s = g.s,
					grid = g,
					pts = { cf * Vector3.new(u, 0, g.vs[1]), cf * Vector3.new(u, 0, g.vs[#g.vs]) },
				}
			)
		end
		for j, v in g.vs do
			table.insert(
				list,
				{
					name = `{g.name} {j} Lane`,
					district = g.name,
					w = g.w,
					s = g.s,
					grid = g,
					pts = { cf * Vector3.new(g.us[1], 0, v), cf * Vector3.new(g.us[#g.us], 0, v) },
				}
			)
		end
	end
	for _, st in City.STREETS do
		local pts = {}
		for i, p in st.pts do
			pts[i] = V(p)
		end
		table.insert(
			list,
			{
				name = st.name,
				district = "Roads",
				w = st.w,
				s = st.s,
				dirt = st.dirt,
				pts = if st.straight then pts else City.smooth(pts, 3),
			}
		)
	end
	for _, sub in City.SUBURBS do
		growSuburb(list, sub)
	end
	local f = City.FARM
	for i, x in f.xs do
		if x ~= -2300 then -- the highway runs up that line
			table.insert(
				list,
				{
					name = `Section {i} Road`,
					district = "Valley",
					w = 24,
					s = 0,
					dirt = true,
					pts = { Vector3.new(x, 0, f.zs[1]), Vector3.new(x, 0, f.zs[#f.zs]) },
				}
			)
		end
	end
	for j, z in f.zs do
		table.insert(
			list,
			{
				name = `Farm {j} Lane`,
				district = "Valley",
				w = 24,
				s = 0,
				dirt = true,
				pts = { Vector3.new(f.xs[1], 0, z), Vector3.new(f.xs[#f.xs], 0, z) },
			}
		)
	end
	for _, st in list do
		local mid = st.pts[math.ceil(#st.pts / 2)]
		if #st.pts == 2 then
			mid = (st.pts[1] + st.pts[2]) / 2
		end
		st.y = level(mid.X, mid.Z)
	end
	localCache = list
	return list
end

-- Blocks of the small-street grids: rectangles inside the pavements.
function City.localBlocks()
	local list = {}
	for _, g in City.LOCAL_GRIDS do
		local cf = City.frame(g)
		local edge = g.w + 2 * g.s
		for i = 1, #g.us - 1 do
			for j = 1, #g.vs - 1 do
				local at = cf * CFrame.new((g.us[i] + g.us[i + 1]) / 2, 0, (g.vs[j] + g.vs[j + 1]) / 2)
				table.insert(
					list,
					{
						key = `{g.name}{i - 1}_{j - 1}`,
						district = g.name,
						i = i - 1,
						j = j - 1,
						cf = at + Vector3.new(0, level(at.X, at.Z), 0),
						yaw = g.yaw,
						w = g.us[i + 1] - g.us[i] - edge,
						d = g.vs[j + 1] - g.vs[j] - edge,
					}
				)
			end
		end
	end
	return list
end

-- For the minimap: every street as { pts, width }.
function City.mapLines()
	local lines = {}
	local _, segs = City.network()
	for _, s in segs do
		table.insert(lines, { pts = s.pts, w = City.Downtown.streetWidth })
	end
	for _, st in City.locals() do
		table.insert(lines, { pts = st.pts, w = st.w })
	end
	return lines
end

return City
