--!strict
-- Studio tool (docs/plans/island-natural.md): the sunny harbour town on the flat pad south of Eastside. Run it from the
-- Edit command bar after BuildIsland (and DressCity), then save the place:
--   require(game.ServerStorage.Tools.BuildOldTown).build()
-- Re-running is safe: Workspace.Map.OldTown is destroyed and rebuilt, and the result is the same every time.
--   * Quay promenade with a sea wall, bollards, lamps and palms; four piers with moored boats and one big yacht.
--   * The main street (asphalt, centre line, sidewalks) from the access road down to the quay.
--   * A row of pastel harbour-front houses, a grand white hotel with a garden, a west quarter of three house rows.
--   * Three stone terraces climbing north, each with a balustrade, three stairways, a row of houses and cypresses;
--     a plaza with a fountain on the first one and a bell tower on the last.
-- Every building shell is a "Building" part inside Workspace.Map.OldTown.Blocks (the line-of-sight cover); everything
-- else lives in Workspace.Map.OldTown.Art. Lamps use the DressCity convention (NightLight tag, disabled PointLight).
-- Each group is built in a Model that is parented only when complete, with a task.wait() between groups.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local IslandPlan = require(script.Parent.IslandPlan)

local BuildOldTown = {}

local Mat = Enum.Material
local TOWN = IslandPlan.OLD_TOWN
local SEED = 8731
local PART_LIMIT = 6850 -- the houses pick their detail level so the whole town stays under this

local STREET_X = TOWN.mainStreetX
local QUAY_Z = TOWN.quayZ
local PROMENADE_N = QUAY_Z + 60 -- north edge of the quay promenade (the harbour-front houses start here)
local PAVING_TOP = 0.3
local QUAY_TOP = 0.6
local ROAD_IN = 0.35 -- road top on the pad
local ROAD_OUT = 0.05 -- road top north of the pad (City.ROAD_TOP)
local PIERS = { 3000, 3330, 3660, 3990 }
local WIDTHS = { 40, 48, 56, 64, 72 }
local DOOR_CLEAR = 8.5 -- ground-floor windows keep this far from the door
local TERRACE_X0 = 3208
local TERRACE_X1 = 4180
local HOTEL = { x0 = 2800, x1 = 3080, z0 = -2210, z1 = -2070, gardenZ = -1960 }
local LANE_FRONTS = { -1940, -1800, -1660 } -- the three house rows of the west quarter

local PAVING = Color3.fromRGB(203, 196, 181)
local LANE = Color3.fromRGB(222, 214, 198)
local ASPHALT = Color3.fromRGB(58, 60, 64)
local SIDEWALK = Color3.fromRGB(190, 188, 180)
local CENTER_LINE = Color3.fromRGB(240, 200, 40)
local LIMESTONE = Color3.fromRGB(226, 220, 205)
local SEA_WALL = Color3.fromRGB(214, 208, 196)
local IRON = Color3.fromRGB(46, 48, 52)
local LAMP_POST = Color3.fromRGB(40, 42, 46)
local DECK = Color3.fromRGB(150, 111, 71)
local POST_WOOD = Color3.fromRGB(96, 72, 48)
local WHITE = Color3.fromRGB(244, 244, 240)
local TRIM = Color3.fromRGB(250, 250, 248)
local NAVY = Color3.fromRGB(28, 52, 104)
local CABIN_GLASS = Color3.fromRGB(40, 60, 80)
local WINDOW_GLASS = Color3.fromRGB(52, 78, 110)
local HOTEL_WHITE = Color3.fromRGB(250, 248, 242)
local HOTEL_GLASS = Color3.fromRGB(150, 200, 220)
local GOLD = Color3.fromRGB(206, 170, 90)
local SANDSTONE = Color3.fromRGB(214, 200, 172)
local BALUSTRADE = Color3.fromRGB(248, 246, 240)
local STAIR_STONE = Color3.fromRGB(236, 232, 222)
local POT = Color3.fromRGB(180, 96, 64)
local BRICK = Color3.fromRGB(170, 90, 60)
local HEDGE = Color3.fromRGB(70, 130, 70)
local FROND = Color3.fromRGB(60, 140, 70)
local TRUNK = Color3.fromRGB(140, 110, 80)
local CYPRESS = Color3.fromRGB(40, 90, 60)
local CREAM = Color3.fromRGB(245, 236, 215)
local WALLS = {
	Color3.fromRGB(245, 236, 215),
	Color3.fromRGB(250, 244, 232),
	Color3.fromRGB(242, 206, 170),
	Color3.fromRGB(247, 224, 160),
	Color3.fromRGB(236, 180, 170),
	Color3.fromRGB(226, 196, 178),
	Color3.fromRGB(214, 226, 232),
}
local ROOFS = { Color3.fromRGB(192, 98, 62), Color3.fromRGB(176, 84, 52) }
local SHUTTERS = {
	Color3.fromRGB(52, 96, 148),
	Color3.fromRGB(64, 122, 96),
	Color3.fromRGB(150, 70, 60),
	Color3.fromRGB(70, 110, 150),
}
local AWNING_ACCENTS = { Color3.fromRGB(196, 60, 52), Color3.fromRGB(40, 100, 160), Color3.fromRGB(232, 176, 60) }
local BLOOM = { Color3.fromRGB(236, 100, 160), Color3.fromRGB(214, 60, 140) }

type Terrace = { z0: number, z1: number, top: number, below: number, stairs: { number } }
type HouseSpec = {
	index: number,
	x0: number,
	w: number,
	zFront: number,
	depth: number,
	floors: number,
	base: number,
	chimney: boolean,
	northOn: boolean,
}
type Row = {
	xa: number,
	xb: number,
	zLine: number,
	depth: number,
	base: number,
	floors: { number },
	setbacks: { number },
	blocked: { { number } },
}
type Options = { balconyEvery: number, north: number }

-- Terraces climb north, each 14 studs above the one before. A stairway climbs into a notch at its south edge.
local TERRACES: { Terrace } = {
	{ z0 = -2090, z1 = -1900, top = 14, below = PAVING_TOP, stairs = { 3300, 3620, 3940 } },
	{ z0 = -1900, z1 = -1710, top = 28, below = 14, stairs = { 3420, 3780, 4100 } },
	{ z0 = -1710, z1 = -1520, top = 42, below = 28, stairs = { 3320, 3660, 3980 } },
}

-- Cheapest-last ladder of house detail levels: balconies drop to every third window, then the north windows go.
local LADDER: { Options } = {
	{ balconyEvery = 2, north = 2 },
	{ balconyEvery = 3, north = 2 },
	{ balconyEvery = 3, north = 1 },
	{ balconyEvery = 3, north = 0 },
	{ balconyEvery = 0, north = 0 },
}

local made = 0
local wedgeFix = CFrame.identity

------------------------------------------------------------------------------------------------------------------
-- Part helpers

local function setup(
	p: BasePart,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	solid: boolean
)
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = mat
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = solid
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	made += 1
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	setup(p, name, size, cf, color, mat, solid == true)
	p.Parent = parent
	return p
end

-- Canonical wedge: its tall (vertical) edge is at local +Z and it slopes down toward -Z. wedgeFix corrects for the
-- engine's real orientation (measured once per build).
local function wedge(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
): WedgePart
	local w = Instance.new("WedgePart")
	setup(w, name, size, cf * wedgeFix, color, mat, solid == true)
	w.Parent = parent
	return w
end

local function box(
	parent: Instance,
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
): Part
	local size = Vector3.new(x1 - x0, y1 - y0, z1 - z0)
	local cf = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	return part(parent, name, size, cf, color, mat, solid)
end

-- An upright cylinder whose bottom centre is `base` (a cylinder's axis is X, so it is rotated).
local function pillar(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	base: Vector3,
	color: Color3,
	mat: Enum.Material,
	solid: boolean?
): Part
	local cf = CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.rad(90))
	local p = part(parent, name, Vector3.new(height, diameter, diameter), cf, color, mat, solid)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function ball(parent: Instance, name: string, diameter: number, pos: Vector3, color: Color3, mat: Enum.Material)
	local p = part(parent, name, Vector3.new(diameter, diameter, diameter), CFrame.new(pos), color, mat, false)
	p.Shape = Enum.PartType.Ball
end

local function newModel(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	return m
end

-- Parents a finished group and yields so Studio never freezes.
local function commit(model: Instance, parent: Instance)
	model.Parent = parent
	task.wait()
end

-- Tests which end of a WedgePart is tall by casting rays at a probe far above the map.
local function calibrateWedge(): CFrame
	local probe = Instance.new("WedgePart")
	probe.Anchored = true
	probe.Size = Vector3.new(4, 4, 4)
	probe.CFrame = CFrame.new(0, 3000, 0)
	probe.Parent = Workspace
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { probe }
	local function heightAt(z: number): number
		local hit = Workspace:Raycast(Vector3.new(0, 3010, z), Vector3.new(0, -20, 0), params)
		return if hit then hit.Position.Y else -math.huge
	end
	local south, north = heightAt(-1.5), heightAt(1.5)
	probe:Destroy()
	if north > south then
		return CFrame.identity
	end
	return CFrame.Angles(0, math.pi, 0) -- tall at -Z (also the fallback if the rays missed)
end

-- Equal pieces, none longer than maxLen, covering a..b.
local function splitRange(a: number, b: number, maxLen: number): { { number } }
	local n = math.max(1, math.ceil((b - a) / maxLen - 1e-6))
	local out: { { number } } = {}
	for i = 1, n do
		table.insert(out, { a + (b - a) * (i - 1) / n, a + (b - a) * i / n })
	end
	return out
end

local function overlaps(ranges: { { number } }, a: number, b: number): boolean
	for _, r in ranges do
		if a < r[2] and b > r[1] then
			return true
		end
	end
	return false
end

local function nearPier(x: number, margin: number): boolean
	for _, px in PIERS do
		if math.abs(x - px) < margin then
			return true
		end
	end
	return false
end

------------------------------------------------------------------------------------------------------------------
-- Street furniture and plants

-- Same recipe as DressCity: a metal post and a lamp head tagged NightLight with a disabled PointLight.
local function lamp(parent: Instance, pos: Vector3)
	local postCf = CFrame.new(pos + Vector3.new(0, 7, 0))
	part(parent, "LampPost", Vector3.new(0.6, 14, 0.6), postCf, LAMP_POST, Mat.Metal, true)
	local headCf = CFrame.new(pos + Vector3.new(0, 14.4, 0))
	local headColor = Color3.fromRGB(255, 226, 170)
	local head = part(parent, "LampHead", Vector3.new(1.6, 1.2, 1.6), headCf, headColor, Mat.SmoothPlastic)
	local light = Instance.new("PointLight")
	light.Range = 28
	light.Brightness = 1.6
	light.Color = Color3.fromRGB(255, 214, 150)
	light.Shadows = false
	light.Enabled = false
	light.Parent = head
	CollectionService:AddTag(head, "NightLight")
end

local function palm(parent: Instance, pos: Vector3, rng: Random)
	local model = newModel("Palm")
	local lean = rng:NextNumber(0, math.pi * 2)
	local dx, dz = math.cos(lean) * 0.6, math.sin(lean) * 0.6
	for i = 1, 4 do
		local base = pos + Vector3.new(dx * (i - 1), 7 * (i - 1), dz * (i - 1))
		pillar(model, "Trunk", 1.8, 7, base, TRUNK, Mat.Wood, false)
	end
	local crown = CFrame.new(pos + Vector3.new(dx * 3, 28, dz * 3))
	for i = 1, 7 do
		local yaw = (i / 7) * math.pi * 2 + rng:NextNumber(0, 0.3)
		local cf = crown * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(-25), 0, 0) * CFrame.new(0, 0, -6)
		part(model, "Frond", Vector3.new(1.2, 0.3, 12), cf, FROND, Mat.Grass, false)
	end
	model.Parent = parent
end

local function cypress(parent: Instance, pos: Vector3)
	local model = newModel("Cypress")
	box(model, "Trunk", pos.X - 0.5, pos.X + 0.5, pos.Y, pos.Y + 3, pos.Z - 0.5, pos.Z + 0.5, TRUNK, Mat.Wood, false)
	for i, d in { 5, 4, 2.5 } do
		local base = pos + Vector3.new(0, 3 + (i - 1) * 8, 0)
		pillar(model, "Foliage", d, 8, base, CYPRESS, Mat.Grass, false)
	end
	model.Parent = parent
end

-- A terracotta box with three blooms; `yaw` turns its long side (0 = along X).
local function flowers(parent: Instance, pos: Vector3, yaw: number)
	local model = newModel("Flowers")
	local cf = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	part(model, "Box", Vector3.new(4, 1.2, 1.2), cf * CFrame.new(0, 0.6, 0), POT, Mat.Concrete, false)
	for k = -1, 1 do
		local at = cf * CFrame.new(k * 1.2, 1.6, 0)
		ball(model, "Bloom", 1.4, at.Position, BLOOM[(k + 1) % 2 + 1], Mat.Grass)
	end
	model.Parent = parent
end

-- A round fountain: stone basin, glass water, a centre column.
local function fountain(parent: Instance, base: Vector3, diameter: number)
	pillar(parent, "Basin", diameter, 2, base, Color3.fromRGB(214, 208, 196), Mat.Concrete, true)
	local waterAt = base + Vector3.new(0, 2, 0)
	local water = pillar(parent, "Water", diameter - 3, 0.5, waterAt, Color3.fromRGB(90, 170, 200), Mat.Glass)
	water.Transparency = 0.3
	local columnAt = base + Vector3.new(0, 2.3, 0)
	pillar(parent, "FountainColumn", diameter * 0.1, diameter * 0.35, columnAt, STAIR_STONE, Mat.Concrete)
end

------------------------------------------------------------------------------------------------------------------
-- A. paving and the lanes of the west quarter

local function buildPaving(art: Instance)
	local model = newModel("Paving")
	for _, xr in splitRange(TOWN.x0, TOWN.x1, 480) do
		for _, zr in splitRange(TOWN.z0, TOWN.z1, 480) do
			local low = PAVING_TOP - 2.3
			box(model, "Paving", xr[1], xr[2], low, PAVING_TOP, zr[1], zr[2], PAVING, Mat.Cobblestone, true)
		end
	end
	commit(model, art)
end

------------------------------------------------------------------------------------------------------------------
-- B. main street

-- A flat or gently sloped slab: its top runs from yS at the south end to yN at the north end.
local function strip(
	parent: Instance,
	name: string,
	xc: number,
	width: number,
	zS: number,
	zN: number,
	yS: number,
	yN: number,
	thick: number,
	color: Color3,
	mat: Enum.Material
)
	local run, drop = zN - zS, yS - yN
	local angle = math.atan2(drop, run)
	local len = math.sqrt(run * run + drop * drop)
	local cf = CFrame.new(xc, (yS + yN) / 2, (zS + zN) / 2) * CFrame.Angles(angle, 0, 0) * CFrame.new(0, -thick / 2, 0)
	part(parent, name, Vector3.new(width, thick, len), cf, color, mat, true)
end

local function streetPiece(model: Instance, zS: number, zN: number, yS: number, yN: number, thick: number)
	strip(model, "Road", STREET_X, 40, zS, zN, yS, yN, thick, ASPHALT, Mat.Asphalt)
	for _, side in { -1, 1 } do
		local xc = STREET_X + side * 25
		strip(model, "Sidewalk", xc, 10, zS, zN, yS + 0.5, yN + 0.5, 2, SIDEWALK, Mat.Concrete)
	end
end

local function buildStreet(art: Instance)
	local padTop = TOWN.z1 - 20 -- the ramp runs from here to the pad edge
	local inside = newModel("StreetPad")
	local outside = newModel("StreetNorth")
	for _, r in splitRange(PROMENADE_N, padTop, 400) do
		streetPiece(inside, r[1], r[2], ROAD_IN, ROAD_IN, 2.4)
	end
	streetPiece(inside, padTop, TOWN.z1, ROAD_IN, ROAD_OUT, 1)
	for _, r in splitRange(TOWN.z1, TOWN.accessFromZ, 400) do
		streetPiece(outside, r[1], r[2], ROAD_OUT, ROAD_OUT, 3)
	end
	-- Dashed centre line every 24 studs, 8 long, skipped across the ramp.
	local z = TOWN.accessFromZ - 12
	while z - 4 >= PROMENADE_N do
		local model: Model? = nil
		local y = 0.0
		if z + 4 <= padTop then
			model, y = inside, ROAD_IN
		elseif z - 4 >= TOWN.z1 then
			model, y = outside, ROAD_OUT
		end
		if model then
			local x0, x1 = STREET_X - 0.4, STREET_X + 0.4
			box(model, "CenterLine", x0, x1, y, y + 0.1, z - 4, z + 4, CENTER_LINE, Mat.SmoothPlastic)
		end
		z -= 24
	end
	commit(inside, art)
	commit(outside, art)
end

------------------------------------------------------------------------------------------------------------------
-- C. quay promenade

local function buildQuay(art: Instance, rng: Random)
	local model = newModel("Quay")
	local x0, x1 = TOWN.x0, TOWN.x1
	for _, r in splitRange(x0, x1, 480) do
		box(model, "Promenade", r[1], r[2], -1.5, QUAY_TOP, QUAY_Z, PROMENADE_N, LIMESTONE, Mat.Limestone, true)
	end
	local from = x0
	for _, px in PIERS do
		box(model, "SeaWall", from, px - 7, -8, 2.4, QUAY_Z, QUAY_Z + 2, SEA_WALL, Mat.Concrete, true)
		from = px + 7
	end
	box(model, "SeaWall", from, x1, -8, 2.4, QUAY_Z, QUAY_Z + 2, SEA_WALL, Mat.Concrete, true)
	-- Bollards every 60 studs (not in front of a pier).
	local x = x0 + 30
	while x <= x1 - 30 do
		if not nearPier(x, 8) then
			pillar(model, "Bollard", 1.6, 2.5, Vector3.new(x, QUAY_TOP, QUAY_Z + 6), IRON, Mat.Metal, false)
		end
		x += 60
	end
	-- Every 120 studs, alternately a street lamp and a palm.
	local j = 0
	x = x0 + 40
	while x <= x1 - 40 do
		if not nearPier(x, 14) then
			local at = Vector3.new(x, QUAY_TOP, QUAY_Z + 14)
			if j % 2 == 0 then
				lamp(model, at)
			else
				palm(model, at, rng)
			end
		end
		j += 1
		x += 120
	end
	commit(model, art)
end

------------------------------------------------------------------------------------------------------------------
-- D. marina

-- A boat in its own frame: +X is the bow, the hull bottom is at y = -4.2.
local function boat(parent: Instance, cx: number, cz: number, length: number, bowEast: boolean, masted: boolean)
	local model = newModel("Boat")
	local width = length * 0.28
	local hullLen = length * 0.72
	local bowLen = length * 0.28
	local root = CFrame.new(cx, 0, cz) * CFrame.Angles(0, if bowEast then 0 else math.pi, 0)
	local hullX = -length * 0.14
	local hullCf = root * CFrame.new(hullX, -2.2, 0)
	part(model, "Hull", Vector3.new(hullLen, 4, width), hullCf, WHITE, Mat.SmoothPlastic, true)
	-- The bow wedge is turned so its tall end meets the hull and its underside rakes up to a point at the front.
	local bowCf = root * CFrame.new(length * 0.36, -2.2, 0)
	bowCf = bowCf * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi)
	wedge(model, "Bow", Vector3.new(width, 4, bowLen), bowCf, WHITE, Mat.SmoothPlastic, true)
	local stripe = Vector3.new(hullLen + 0.2, 0.6, width + 0.2)
	part(model, "Stripe", stripe, root * CFrame.new(hullX, -2.6, 0), NAVY, Mat.SmoothPlastic)
	local cabinX = hullX - hullLen * 0.1
	local cabinLen, cabinWid = hullLen * 0.4, width * 0.6
	local cabinCf = root * CFrame.new(cabinX, 1.3, 0)
	part(model, "Cabin", Vector3.new(cabinLen, 3, cabinWid), cabinCf, WHITE, Mat.SmoothPlastic)
	local band = Vector3.new(cabinLen + 0.2, 1.2, cabinWid + 0.2)
	part(model, "Glass", band, root * CFrame.new(cabinX, 1.6, 0), CABIN_GLASS, Mat.Glass)
	if masted then
		local foot = root:PointToWorldSpace(Vector3.new(cabinX + cabinLen * 0.25, 2.8, 0))
		pillar(model, "Mast", 0.6, length * 1.1, foot, TRIM, Mat.Metal)
		local boomCf = root * CFrame.new(cabinX + cabinLen * 0.25 - length * 0.2, 7.5, 0)
		part(model, "Boom", Vector3.new(length * 0.4, 0.4, 0.4), boomCf, TRIM, Mat.Metal)
	end
	model.Parent = parent
end

local function yacht(parent: Instance)
	local model = newModel("Yacht")
	local root = CFrame.new(3490, 0, QUAY_Z - 6 - 13)
	local function at(x: number, y: number, z: number): CFrame
		return root * CFrame.new(x, y, z)
	end
	part(model, "Hull", Vector3.new(108, 9, 26), at(-16, -0.5, 0), WHITE, Mat.SmoothPlastic, true)
	local bowCf = at(54, -0.5, 0) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(0, 0, math.pi)
	wedge(model, "Bow", Vector3.new(26, 9, 32), bowCf, WHITE, Mat.SmoothPlastic, true)
	part(model, "Stripe", Vector3.new(108.2, 1.2, 26.2), at(-16, -1.5, 0), NAVY, Mat.SmoothPlastic)
	-- Two cabin decks, each 12 studs shorter than the one below, with a dark glass band.
	part(model, "Deck", Vector3.new(96, 5, 18), at(-16, 6.5, 0), WHITE, Mat.SmoothPlastic)
	part(model, "Glass", Vector3.new(96.2, 2, 18.2), at(-16, 7, 0), CABIN_GLASS, Mat.Glass)
	part(model, "Deck", Vector3.new(84, 5, 12), at(-16, 11.5, 0), WHITE, Mat.SmoothPlastic)
	part(model, "Glass", Vector3.new(84.2, 2, 12.2), at(-16, 12, 0), CABIN_GLASS, Mat.Glass)
	commit(model, parent)
end

local function buildMarina(art: Instance)
	local lengths = { 30, 38, 46 }
	local berths = { QUAY_Z - 40, QUAY_Z - 100, QUAY_Z - 160 }
	local counter = 0
	for pi, px in PIERS do
		local model = newModel("Pier")
		box(model, "Pier", px - 6, px + 6, -0.4, QUAY_TOP, QUAY_Z - 180, QUAY_Z, DECK, Mat.WoodPlanks, true)
		for i = 1, 6 do
			for _, side in { -1, 1 } do
				local base = Vector3.new(px + side * 6, -30, QUAY_Z - 30 * i)
				pillar(model, "Post", 1.6, 31.6, base, POST_WOOD, Mat.Wood, false)
			end
		end
		for sideIndex, side in { -1, 1 } do
			for bi, bz in berths do
				local length = lengths[((bi - 1) + (pi - 1) + (sideIndex - 1)) % 3 + 1]
				counter += 1
				boat(model, px + side * (10 + length / 2), bz, length, side > 0, counter % 2 == 0)
			end
		end
		commit(model, art)
	end
	yacht(art)
end

------------------------------------------------------------------------------------------------------------------
-- G. grand hotel

-- A glass pane with a slightly larger frame behind it, on a wall at zFace facing nz (-1 south, +1 north).
local function pane(
	parent: Instance,
	x: number,
	y: number,
	gw: number,
	gh: number,
	zFace: number,
	nz: number,
	glass: Color3,
	reflect: number,
	frame: Color3
)
	local zc = zFace - nz * 0.1
	local g = part(parent, "Window", Vector3.new(gw, gh, 0.4), CFrame.new(x, y, zc), glass, Mat.Glass)
	g.Reflectance = reflect
	part(parent, "Frame", Vector3.new(gw + 0.8, gh + 0.8, 0.3), CFrame.new(x, y, zc), frame, Mat.SmoothPlastic)
end

local function buildHotel(blocks: Instance, art: Instance, rng: Random)
	local x0, x1, z0, z1 = HOTEL.x0, HOTEL.x1, HOTEL.z0, HOTEL.z1
	local mid = (x0 + x1) / 2
	local base = PAVING_TOP
	local front = z0 - 10 -- the centre block projects 10 studs south
	local shell = newModel("Hotel")
	box(shell, "Building", x0, x1, base, base + 62, z0, z1, HOTEL_WHITE, Mat.Plaster, true)
	box(shell, "Building", mid - 50, mid + 50, base, base + 74, front, z0 + 10, HOTEL_WHITE, Mat.Plaster, true)
	commit(shell, blocks)

	local m = newModel("Hotel")
	-- Three-step plinth and eight columns across the centre block.
	for i = 1, 3 do
		local half = 60 - i * 2
		box(m, "Plinth", mid - half, mid + half, base, base + i, z0 - 30 + i * 4, front, HOTEL_WHITE, Mat.Marble, true)
	end
	for i = 0, 7 do
		local at = Vector3.new(mid + 14 * (i - 3.5), base + 3, z0 - 15)
		pillar(m, "Column", 5, 40, at, HOTEL_WHITE, Mat.Marble, true)
	end
	-- Ground floor: tall gold-framed windows every 16 studs, plus the entrance door between the middle columns.
	for i = 0, 16 do
		local x = x0 + 8 + 16 * i
		if math.abs(x - mid) >= 58 then
			pane(m, x, base + 14, 8, 22, z0, -1, HOTEL_GLASS, 0.2, GOLD)
		end
	end
	for _, k in { -42, -28, -14, 14, 28, 42 } do
		pane(m, mid + k, base + 14, 8, 22, front, -1, HOTEL_GLASS, 0.2, GOLD)
	end
	box(m, "DoorFrame", mid - 4.8, mid + 4.8, base, base + 15.2, front - 0.1, front + 0.2, GOLD, Mat.SmoothPlastic)
	box(m, "Door", mid - 4, mid + 4, base, base + 14, front - 0.4, front + 0.1, Color3.fromRGB(70, 46, 34), Mat.Wood)
	-- Two rows of ordinary windows above, on the south face (the block in the middle carries its own) and the north.
	for _, row in { base + 34, base + 49 } do
		for i = 0, 24 do
			local x = x0 + (i + 0.5) * 11.2
			local d = math.abs(x - mid)
			local zf: number? = nil
			if d <= 47 then
				zf = front
			elseif d >= 53 then
				zf = z0
			end
			if zf then
				pane(m, x, row, 5, 7, zf, -1, WINDOW_GLASS, 0.15, TRIM)
			end
			pane(m, x, row, 5, 7, z1, 1, WINDOW_GLASS, 0.15, TRIM)
		end
	end
	-- Flat roofs with a 3-high parapet.
	box(m, "Parapet", x0, x1, base + 62, base + 65, z0, z0 + 1, HOTEL_WHITE, Mat.Plaster)
	box(m, "Parapet", x0, x1, base + 62, base + 65, z1 - 1, z1, HOTEL_WHITE, Mat.Plaster)
	box(m, "Parapet", x0, x0 + 1, base + 62, base + 65, z0, z1, HOTEL_WHITE, Mat.Plaster)
	box(m, "Parapet", x1 - 1, x1, base + 62, base + 65, z0, z1, HOTEL_WHITE, Mat.Plaster)
	box(m, "Parapet", mid - 50, mid + 50, base + 74, base + 77, front, front + 1, HOTEL_WHITE, Mat.Plaster)
	box(m, "Parapet", mid - 50, mid - 49, base + 74, base + 77, front, z0 + 10, HOTEL_WHITE, Mat.Plaster)
	box(m, "Parapet", mid + 49, mid + 50, base + 74, base + 77, front, z0 + 10, HOTEL_WHITE, Mat.Plaster)
	-- Entrance canopy on four thin posts, red carpet toward the quay, six flag poles.
	-- The canopy sits over the door, between the door and the plinth edge; posts stand on the plinth steps.
	box(m, "Canopy", mid - 20, mid + 20, base + 16, base + 16.6, front - 14, front, NAVY, Mat.Fabric)
	for _, px in { mid - 19, mid + 19 } do
		pillar(m, "CanopyPost", 0.5, 15, Vector3.new(px, base + 1, front - 13), TRIM, Mat.Metal)
		pillar(m, "CanopyPost", 0.5, 13, Vector3.new(px, base + 3, front - 1), TRIM, Mat.Metal)
	end
	-- The carpet runs 36 studs from the door south over the plinth steps (tops base+3, +2, +1) to the promenade.
	local carpet = Color3.fromRGB(172, 32, 40)
	box(m, "Carpet", mid - 7, mid + 7, base + 3, base + 3.1, front - 8, front, carpet, Mat.Fabric)
	box(m, "Carpet", mid - 7, mid + 7, base + 2, base + 2.1, front - 12, front - 8, carpet, Mat.Fabric)
	box(m, "Carpet", mid - 7, mid + 7, base + 1, base + 1.1, front - 16, front - 12, carpet, Mat.Fabric)
	box(m, "Carpet", mid - 7, mid + 7, base, base + 0.1, PROMENADE_N, front - 16, carpet, Mat.Fabric)
	box(m, "Carpet", mid - 7, mid + 7, QUAY_TOP, QUAY_TOP + 0.1, front - 36, PROMENADE_N, carpet, Mat.Fabric)
	for i = 0, 5 do
		local x = x0 + 20 + 48 * i
		pillar(m, "FlagPole", 0.5, 30, Vector3.new(x, QUAY_TOP, QUAY_Z + 44), TRIM, Mat.Metal)
		local flagColor = if i % 2 == 0 then Color3.fromRGB(40, 90, 170) else WHITE
		local flagCf = CFrame.new(x + 4.75, QUAY_TOP + 27.5, QUAY_Z + 44)
		part(m, "Flag", Vector3.new(9, 5, 0.2), flagCf, flagColor, Mat.Fabric)
	end
	commit(m, art)

	-- The garden north of the hotel: hedges, a fountain and six palms.
	local g = newModel("HotelGarden")
	local gz = HOTEL.gardenZ
	box(g, "Hedge", x0, x0 + 2, base, base + 3, z1, gz, HEDGE, Mat.Grass, true)
	box(g, "Hedge", x1 - 2, x1, base, base + 3, z1, gz, HEDGE, Mat.Grass, true)
	box(g, "Hedge", x0, mid - 7, base, base + 3, gz - 2, gz, HEDGE, Mat.Grass, true)
	box(g, "Hedge", mid + 7, x1, base, base + 3, gz - 2, gz, HEDGE, Mat.Grass, true)
	fountain(g, Vector3.new(mid, base, (z1 + gz) / 2), 30)
	local spots = { { 30, 20 }, { 250, 20 }, { 30, 90 }, { 250, 90 }, { 90, 100 }, { 190, 100 } }
	for _, s in spots do
		palm(g, Vector3.new(x0 + s[1], base, z1 + s[2]), rng)
	end
	commit(g, art)
end

------------------------------------------------------------------------------------------------------------------
-- F. houses

local function columnsOf(w: number): (number, number, number)
	local count = math.max(2, math.floor(w / 11))
	local pitch = w / count
	local skipped = 0
	for c = 1, count do
		if math.abs((c - (count + 1) / 2) * pitch) < DOOR_CLEAR then
			skipped += 1
		end
	end
	return count, pitch, skipped
end

local function northWindows(s: HouseSpec, opt: Options): boolean
	return opt.north == 2 or (opt.north == 1 and s.northOn)
end

-- The exact number of parts buildHouse makes: body, 2 roof wedges, door, awning (5), 4 per window / balcony.
local function houseCost(s: HouseSpec, opt: Options): number
	local cols, _, skipped = columnsOf(s.w)
	local cost = 1 + 2 + 1 + 5 + 4 * (s.floors * cols - skipped)
	if s.chimney then
		cost += 1
	end
	if opt.balconyEvery > 0 then
		cost += 4 * math.floor((s.floors - 1) * cols / opt.balconyEvery)
	end
	if northWindows(s, opt) then
		cost += 4 * s.floors * cols
	end
	return cost
end

-- A framed window with two shutters on a wall at zFace facing nz.
local function houseWindow(parent: Instance, x: number, y: number, zFace: number, nz: number, shutter: Color3)
	pane(parent, x, y, 5, 7, zFace, nz, WINDOW_GLASS, 0.15, TRIM)
	for _, side in { -1, 1 } do
		local cf = CFrame.new(x + side * 3.75, y, zFace + nz * 0.1)
		part(parent, "Shutter", Vector3.new(1.6, 7, 0.3), cf, shutter, Mat.Wood)
	end
end

local function balcony(parent: Instance, x: number, floorY: number, zFace: number)
	local slab = Vector3.new(7, 0.5, 3)
	part(parent, "Balcony", slab, CFrame.new(x, floorY + 3.5, zFace - 1.5), BALUSTRADE, Mat.Concrete)
	local railY = floorY + 5.25
	-- Half see-through panels read as iron railings; solid ones look like black boxes from the street.
	local front = part(parent, "Rail", Vector3.new(7, 3, 0.2), CFrame.new(x, railY, zFace - 2.9), IRON, Mat.Metal)
	front.Transparency = 0.55
	for _, side in { -1, 1 } do
		local at = CFrame.new(x + side * 3.4, railY, zFace - 1.5)
		part(parent, "Rail", Vector3.new(0.2, 3, 3), at, IRON, Mat.Metal).Transparency = 0.55
	end
end

-- Five equal striped pieces, tilted 20 degrees down toward the street, 11 studs up.
local function awning(parent: Instance, cx: number, baseY: number, zFace: number, width: number, accent: Color3)
	local piece = width * 0.8 / 5
	local tilt = CFrame.Angles(math.rad(-20), 0, 0)
	for i = 1, 5 do
		local y = baseY + 11 - 3 * math.sin(math.rad(20))
		local at = Vector3.new(cx + (i - 3) * piece, y, zFace - 3 * math.cos(math.rad(20)))
		local color = if i % 2 == 1 then WHITE else accent
		part(parent, "Awning", Vector3.new(piece, 0.4, 6), CFrame.new(at) * tilt, color, Mat.Fabric)
	end
end

local function buildHouse(s: HouseSpec, opt: Options, blocks: Instance, art: Instance)
	local rng = Random.new(SEED + 100 * s.index)
	local wall = WALLS[rng:NextInteger(1, #WALLS)]
	local roofColor = ROOFS[rng:NextInteger(1, #ROOFS)]
	local shutter = SHUTTERS[rng:NextInteger(1, #SHUTTERS)]
	local accent = AWNING_ACCENTS[rng:NextInteger(1, #AWNING_ACCENTS)]
	local h = s.floors * 13
	local cx = s.x0 + s.w / 2
	local zS, zN = s.zFront, s.zFront + s.depth
	local cz = (zS + zN) / 2
	local top = s.base + h

	local shell = newModel("House")
	part(shell, "Building", Vector3.new(s.w, h, s.depth), CFrame.new(cx, s.base + h / 2, cz), wall, Mat.Plaster, true)
	shell.Parent = blocks

	local m = newModel("House")
	-- Gable roof along the longer side: two wedges meeting at the ridge, 1.5 studs of overhang all round.
	local alongX = s.w >= s.depth
	local length = (if alongX then s.w else s.depth) + 3
	local span = (if alongX then s.depth else s.w) + 3
	local rise = 9
	local lift = (s.index % 3) * 0.04 -- keeps neighbouring roofs from sharing a plane
	local yaw = if alongX then 0 else math.pi / 2
	local rc = CFrame.new(cx, top + rise / 2 + lift, cz) * CFrame.Angles(0, yaw, 0)
	local halfSize = Vector3.new(length, rise, span / 2)
	wedge(m, "Roof", halfSize, rc * CFrame.new(0, 0, -span / 4), roofColor, Mat.ClayRoofTiles, true)
	local back = rc * CFrame.new(0, 0, span / 4) * CFrame.Angles(0, math.pi, 0)
	wedge(m, "Roof", halfSize, back, roofColor, Mat.ClayRoofTiles, true)
	if s.chimney then
		local along = 0.2 * length
		local at = if alongX then Vector3.new(cx + along, 0, cz) else Vector3.new(cx, 0, cz + along)
		part(m, "Chimney", Vector3.new(3, 6, 3), CFrame.new(at.X, top + rise + 1.5, at.Z), BRICK, Mat.Brick)
	end

	-- Windows: south face with the door and an awning, balconies on every n-th upper window, optional north face.
	local cols, pitch = columnsOf(s.w)
	local upper = 0
	for f = 1, s.floors do
		local floorY = s.base + (f - 1) * 13
		for c = 1, cols do
			local u = (c - (cols + 1) / 2) * pitch
			if not (f == 1 and math.abs(u) < DOOR_CLEAR) then
				houseWindow(m, cx + u, floorY + 7.5, zS, -1, shutter)
				if f >= 2 then
					upper += 1
					if opt.balconyEvery > 0 and upper % opt.balconyEvery == 0 then
						balcony(m, cx + u, floorY, zS)
					end
				end
			end
			if northWindows(s, opt) then
				houseWindow(m, cx + u, floorY + 7.5, zN, 1, shutter)
			end
		end
	end
	part(m, "Door", Vector3.new(6, 10, 0.5), CFrame.new(cx, s.base + 5, zS - 0.15), shutter, Mat.Wood)
	awning(m, cx, s.base, zS, s.w, accent)
	commit(m, art)
end

-- Lays houses side by side along a row. Ranges in row.blocked are kept free; every 3rd or 4th house a 16-stud lane.
local function planRow(out: { HouseSpec }, rng: Random, row: Row)
	local x = row.xa
	local sinceGap = 0
	local gapAfter = rng:NextInteger(3, 4)
	while true do
		local fits: { number } = {}
		for _, w in WIDTHS do
			if x + w <= row.xb and not overlaps(row.blocked, x, x + w) then
				table.insert(fits, w)
			end
		end
		if #fits == 0 then
			local jumpTo: number? = nil
			for _, b in row.blocked do
				if x < b[2] and x + WIDTHS[1] > b[1] then
					jumpTo = math.max(jumpTo or b[2], b[2])
				end
			end
			if jumpTo == nil then
				break
			end
			x = jumpTo
			continue
		end
		local w = fits[rng:NextInteger(1, #fits)]
		local index = #out + 1
		local spec: HouseSpec = {
			index = index,
			x0 = x,
			w = w,
			zFront = row.zLine + row.setbacks[rng:NextInteger(1, #row.setbacks)],
			depth = row.depth,
			floors = row.floors[rng:NextInteger(1, #row.floors)],
			base = row.base,
			chimney = index % 2 == 0,
			northOn = index % 2 == 1,
		}
		table.insert(out, spec)
		x += w
		sinceGap += 1
		if sinceGap >= gapAfter then
			x += 16
			sinceGap = 0
			gapAfter = rng:NextInteger(3, 4)
		end
	end
end

------------------------------------------------------------------------------------------------------------------
-- I. terraces, J. stairways

-- A run of balustrade posts every ~6 studs along X from a to b at depth z, with one continuous rail on top.
local function railRunX(model: Instance, a: number, b: number, z: number, top: number)
	local len = b - a
	local n = math.max(1, math.round((len - 1) / 6))
	for k = 0, n do
		local x = a + 0.5 + (len - 1) * k / n
		box(model, "Post", x - 0.5, x + 0.5, top, top + 3, z, z + 1, BALUSTRADE, Mat.Concrete)
	end
	box(model, "Rail", a, b, top + 3, top + 3.6, z - 0.1, z + 1.1, BALUSTRADE, Mat.Concrete)
end

local function railRunZ(model: Instance, x: number, za: number, zb: number, top: number)
	local len = zb - za
	local n = math.max(1, math.round((len - 1) / 6))
	for k = 1, n do -- k = 0 is the corner post of the south run
		local z = za + 0.5 + (len - 1) * k / n
		box(model, "Post", x, x + 1, top, top + 3, z - 0.5, z + 0.5, BALUSTRADE, Mat.Concrete)
	end
	box(model, "Rail", x - 0.1, x + 1.1, top + 3, top + 3.6, za, zb, BALUSTRADE, Mat.Concrete)
end

-- The pieces of the terrace's south strip, between the stairway notches.
local function southSegments(t: Terrace): { { number } }
	local out: { { number } } = {}
	local from = TERRACE_X0
	for _, xs in t.stairs do
		table.insert(out, { from, xs - 10 })
		from = xs + 10
	end
	table.insert(out, { from, TERRACE_X1 })
	return out
end

local function buildTerrace(art: Instance, t: Terrace, n: number)
	local model = newModel(`Terrace{n}`)
	-- The body north of the notch line, tiled; then the south strip with a 20 x 28 notch at each stairway.
	for _, r in splitRange(TERRACE_X0, TERRACE_X1, 480) do
		box(model, "Terrace", r[1], r[2], -2, t.top, t.z0 + 28, t.z1, SANDSTONE, Mat.Sandstone, true)
	end
	for _, seg in southSegments(t) do
		box(model, "Terrace", seg[1], seg[2], -2, t.top, t.z0, t.z0 + 28, SANDSTONE, Mat.Sandstone, true)
	end
	if n > 1 then
		for _, xs in t.stairs do
			-- The notch floor is the top of the terrace below.
			box(model, "Terrace", xs - 10, xs + 10, -2, t.below, t.z0, t.z0 + 28, SANDSTONE, Mat.Sandstone, true)
		end
	end
	commit(model, art)

	local rail = newModel(`Balustrade{n}`)
	for _, seg in southSegments(t) do
		railRunX(rail, seg[1], seg[2], t.z0, t.top)
	end
	railRunZ(rail, TERRACE_X0, t.z0, t.z1, t.top)
	commit(rail, art)
end

local function buildStairs(art: Instance, t: Terrace, n: number)
	for k, xs in t.stairs do
		local m = newModel("Stairs")
		local zS = t.z0
		local function stepTop(i: number): number
			return t.below + i
		end
		local function stepZ(i: number): number
			return zS + 2 * (i - 1) + 1
		end
		for i = 1, 14 do
			-- Each step is a solid block down to the level below.
			local z = zS + 2 * (i - 1)
			box(m, "Step", xs - 10, xs + 10, t.below, stepTop(i), z, z + 2, STAIR_STONE, Mat.Marble, true)
		end
		for _, side in { -1, 1 } do
			local x = xs + side * 9.5
			for i = 1, 13, 2 do
				local y = stepTop(i)
				box(m, "Post", x - 0.5, x + 0.5, y, y + 3, stepZ(i) - 0.5, stepZ(i) + 0.5, BALUSTRADE, Mat.Concrete)
			end
			local a = Vector3.new(x, stepTop(1) + 3.3, stepZ(1))
			local b = Vector3.new(x, stepTop(13) + 3.3, stepZ(13))
			local len = (b - a).Magnitude
			part(m, "Rail", Vector3.new(1, 0.6, len), CFrame.lookAt((a + b) / 2, b), BALUSTRADE, Mat.Concrete)
			flowers(m, Vector3.new(x, stepTop(1) + 3, stepZ(1)), math.pi / 2)
		end
		m.Name = `Stairs{n}_{k}`
		commit(m, art)
	end
end

------------------------------------------------------------------------------------------------------------------
-- L. plaza, M. bell tower

local function buildPlaza(art: Instance, rng: Random)
	local model = newModel("Plaza")
	local top = TERRACES[1].top
	local cx, cz = 3720, TERRACES[1].z0 + 57
	fountain(model, Vector3.new(cx, top, cz), 20)
	local tables = { { -35, 17 }, { 35, 17 }, { -35, -17 }, { 35, -17 } }
	for i, t in tables do
		local at = Vector3.new(cx + t[1], top, cz + t[2])
		pillar(model, "UmbrellaPole", 0.3, 9, at, IRON, Mat.Metal)
		pillar(model, "CafeTable", 4, 0.4, at + Vector3.new(0, 3, 0), TRIM, Mat.Metal)
		local cloth = if i % 2 == 1 then WHITE else Color3.fromRGB(196, 60, 52)
		pillar(model, "Umbrella", 9, 0.4, at + Vector3.new(0, 9, 0), cloth, Mat.Fabric)
	end
	palm(model, Vector3.new(cx - 52, top, cz), rng)
	palm(model, Vector3.new(cx + 52, top, cz), rng)
	commit(model, art)
end

local function buildTower(blocks: Instance, art: Instance)
	local x0, x1, z0, z1 = 4040, 4064, -1600, -1576
	local base = TERRACES[3].top
	local shell = newModel("Tower")
	box(shell, "Building", x0, x1, base, base + 90, z0, z1, CREAM, Mat.Plaster, true)
	commit(shell, blocks)

	local m = newModel("Tower")
	local roof = base + 90
	for _, px in { x0, x1 - 3 } do
		for _, pz in { z0, z1 - 3 } do
			box(m, "BelfryPost", px, px + 3, roof, roof + 12, pz, pz + 3, CREAM, Mat.Plaster)
		end
	end
	local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
	box(m, "BelfryRoof", mx - 13.5, mx + 13.5, roof + 12, roof + 14, mz - 13.5, mz + 13.5, CREAM, Mat.Plaster)
	local clay = ROOFS[1]
	box(m, "Spire", mx - 13, mx + 13, roof + 14, roof + 16, mz - 13, mz + 13, clay, Mat.ClayRoofTiles)
	box(m, "Spire", mx - 8, mx + 8, roof + 16, roof + 22, mz - 8, mz + 8, clay, Mat.ClayRoofTiles)
	box(m, "Spire", mx - 3, mx + 3, roof + 22, roof + 30, mz - 3, mz + 3, clay, Mat.ClayRoofTiles)
	commit(m, art)
end

------------------------------------------------------------------------------------------------------------------
-- N. lanes, plants and lamps of the west quarter and the streets

local function buildLanes(art: Instance)
	local model = newModel("Lanes")
	for _, zl in LANE_FRONTS do
		local zs = math.max(zl - 30, HOTEL.gardenZ)
		box(model, "Lane", TOWN.x0 + 20, STREET_X - 40, 0, 0.4, zs, zl, LANE, Mat.Cobblestone, true)
		for i = 0, 3 do
			lamp(model, Vector3.new(2810 + 90 * i, 0.4, (zs + zl) / 2))
		end
	end
	-- Lamps every 90 studs along both sidewalks of the main street inside the pad.
	for i = 0, 7 do
		for _, side in { -1, 1 } do
			lamp(model, Vector3.new(STREET_X + side * 27, ROAD_IN + 0.5, PROMENADE_N + 40 + 90 * i))
		end
	end
	commit(model, art)
end

local function buildCypresses(art: Instance)
	local west = newModel("CypressWest")
	for i = 0, 8 do
		cypress(west, Vector3.new(TOWN.x0 + 12, PAVING_TOP, -1940 + 50 * i))
	end
	commit(west, art)
	for n, t in TERRACES do
		local model = newModel(`CypressTerrace{n}`)
		local x = TERRACE_X0 + 20
		while x <= TERRACE_X1 - 10 do
			cypress(model, Vector3.new(x, t.top, t.z0 + 96))
			x += 40
		end
		commit(model, art)
	end
end

------------------------------------------------------------------------------------------------------------------

function BuildOldTown.build(): string
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Workspace.Map is missing: run BuildIsland first")
	local old = map:FindFirstChild("OldTown")
	if old then
		old:Destroy()
	end
	made = 0
	wedgeFix = calibrateWedge()
	local rng = Random.new(SEED)

	local root = Instance.new("Folder")
	root.Name = "OldTown"
	local blocks = Instance.new("Folder")
	blocks.Name = "Blocks"
	blocks.Parent = root
	local art = Instance.new("Folder")
	art.Name = "Art"
	art.Parent = root
	root.Parent = map

	-- Ground, streets, quay, marina, hotel.
	buildPaving(art)
	buildStreet(art)
	buildQuay(art, rng)
	buildMarina(art)
	buildHotel(blocks, art, rng)
	-- Terraces, stairways, plaza, tower, plants, lamps.
	for n, t in TERRACES do
		buildTerrace(art, t, n)
		buildStairs(art, t, n)
	end
	buildPlaza(art, rng)
	buildTower(blocks, art)
	buildCypresses(art)
	buildLanes(art)

	-- Plan every house row, then pick the richest detail level that keeps the town under the part budget.
	local plan = Random.new(SEED + 1)
	local specs: { HouseSpec } = {}
	local harbour = { setbacks = { 0, 4, 8 }, floors = { 3, 4 }, depth = 60, base = PAVING_TOP, zLine = PROMENADE_N }
	planRow(specs, plan, {
		xa = TERRACE_X0, xb = TERRACE_X1, zLine = harbour.zLine, depth = harbour.depth, base = harbour.base,
		floors = harbour.floors, setbacks = harbour.setbacks, blocked = {},
	})
	planRow(specs, plan, {
		xa = TOWN.x0 + 20, xb = STREET_X - 40, zLine = harbour.zLine, depth = harbour.depth, base = harbour.base,
		floors = harbour.floors, setbacks = harbour.setbacks, blocked = { { HOTEL.x0 - 4, HOTEL.x1 + 4 } },
	})
	for n, t in TERRACES do
		local blocked: { { number } } = {}
		for _, xs in t.stairs do
			table.insert(blocked, { xs - 14, xs + 14 })
		end
		if n == 1 then
			table.insert(blocked, { 3660, 3780 }) -- the plaza
		end
		planRow(specs, plan, {
			xa = TERRACE_X0 + 6, xb = TERRACE_X1 - 8, zLine = t.z0 + 18, depth = 54, base = t.top,
			floors = { 2, 3 }, setbacks = { 0, 4, 8, 12 }, blocked = blocked,
		})
	end
	for _, zl in LANE_FRONTS do
		planRow(specs, plan, {
			xa = TOWN.x0 + 24, xb = STREET_X - 44, zLine = zl, depth = 54, base = PAVING_TOP,
			floors = { 2, 3 }, setbacks = { 0, 4, 8 }, blocked = {},
		})
	end
	local chosen = LADDER[#LADDER]
	local level = #LADDER
	for i, opt in LADDER do
		local total = made
		for _, s in specs do
			total += houseCost(s, opt)
		end
		if total <= PART_LIMIT then
			chosen, level = opt, i
			break
		end
	end
	for _, s in specs do
		buildHouse(s, chosen, blocks, art)
	end
	return `old town: {made} parts, {#specs} houses (detail level {level} of {#LADDER})`
end

return BuildOldTown
