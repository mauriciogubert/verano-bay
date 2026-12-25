--!strict
-- Studio tool: the railway round the island (Config/Railway, Logic/TrackPath), its viaducts and ramps, and its freight
-- train. Run from the Edit command bar with HeistKit, SiteKit and BuildHaul beside it, then save the place:
--   require(game.ServerStorage.Tools.BuildRailway).build()            everything, a few seconds
--   ....build("track") / .build("ramps") / .build("train")             one part of it ("ramps" needs the track first)
--   ....survey()                                                       changes nothing: counts, and what is in the way
-- Replaces only its own output: Map.Railway (one model per 1000 studs of track, one per ramp), the train in
-- Map.Robberies.SouthShoreFreight and, once, the old straight track in Map.HeistSites.RailwayDecor. The two freight
-- sheds in there stay (Kit_Heroes dresses them) and are only built when they are missing.
--   * Low ground gets a ballast bed down to the soil, everything else a concrete deck on pillars that keep off roads.
--   * Trees, lamps and yard clutter in the way of the train or a ramp are removed and counted in the summary. Anything
--     else in the way is never touched: it is listed as BLOCKED, and POINTS in Config/Railway has to move.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City) :: any
local Railway = require(ReplicatedStorage.Shared.Config.Railway)
local TrackPath = require(ReplicatedStorage.Shared.Logic.TrackPath)
local Kit = require(script.Parent and script.Parent:FindFirstChild("HeistKit") or ServerStorage.Tools.HeistKit) :: any
local C = Kit.C
local M = Enum.Material

local BuildRailway = {}

local TRACK_Z = -1372 -- the straight stretch south of Downtown
local GROUND = 0.4
local DECK = Railway.DECK
local FRONT = CFrame.Angles(0, math.pi / 2, 0) -- a car's own frame has its front along +X
local STRETCH = 1000
-- Take-offs across the straight stretch for the motorbikes, x of each lip; all run the way the train does.
BuildRailway.BIKE_RAMPS = { -700, 250, 1750, 2350 }
local WATER = -3

local BALLAST = Color3.fromRGB(116, 110, 104)
local TIMBER = Color3.fromRGB(82, 66, 54)
local ORANGE = Color3.fromRGB(236, 120, 40)

-- What may be cleared away for the line: trees, street furniture, food stands, parked cars and yard stock.
local CLEAR_FOLDERS = { Nature = true, ["Street furniture"] = true, Parked = true }
local CLEAR_NAMES = { "^TR_", "^ST_", "^FT_", "^SX_", "^LS_", "^PC_", "^IN_Containers", "^IN_Yard", "^FM_Windmill" }
-- Two filler buildings stand right across the end of the straight stretch.
local CLEAR_BUILDINGS = {
	{ name = "NB_Clinic", x = 3092, z = -1389 },
	{ name = "IN_Warehouse_B", x = 3250, z = -1380 },
}
-- Looked through altogether: streets are crossed, the rest is invisible helpers or replaced here.
local LOOK_THROUGH = { "RoadGraph", "WalkGraph", "Guide", "Sites", "Railway", "Intersections", "StopSigns" }

local function map(): any
	return (Workspace :: any).Map
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, mat
	p.Anchored, p.CanTouch = true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function thin(p: Part): Part
	p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
	return p
end

-- Looking at the ground -------------------------------------------------------------------------------------------

local function hidden(): { Instance }
	local list: { Instance } = { map().Robberies }
	for _, name in LOOK_THROUGH do
		table.insert(list, map():FindFirstChild(name))
	end
	table.insert(list, map().HeistSites:FindFirstChild("RailwayDecor"))
	return list
end

local rays = RaycastParams.new()
local boxes = OverlapParams.new()

local function lookAgain()
	local list = hidden()
	rays.FilterType, rays.FilterDescendantsInstances, rays.IgnoreWater = Enum.RaycastFilterType.Exclude, list, true
	rays:AddToFilter(map().Nature)
	table.insert(list, Workspace.Terrain)
	boxes.FilterType, boxes.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, list
	boxes.MaxParts = 400
end

-- Height of the first thing under a point.
local function under(pos: Vector3): number
	local hit = Workspace:Raycast(pos, Vector3.new(0, -500, 0), rays)
	return if hit then hit.Position.Y else -60
end

-- The thing a part belongs to: the highest model (or bare part) below the folders. Also the map folder it is in.
local function ownerOf(p: BasePart): (Instance, string)
	local owner: Instance, at: Instance = p, p
	while at.Parent and at.Parent ~= Workspace and at.Parent ~= map() do
		at = at.Parent
		if at:IsA("Model") then
			owner = at
		end
	end
	return owner, at.Name
end

local function mayClear(owner: Instance, folder: string): boolean
	if CLEAR_FOLDERS[folder] then
		return true
	end
	for _, pattern in CLEAR_NAMES do
		if string.match(owner.Name, pattern) then
			return true
		end
	end
	for _, b in CLEAR_BUILDINGS do
		if owner.Name == b.name and owner:IsA("Model") then
			local pos = owner:GetPivot().Position
			if math.abs(pos.X - b.x) < 30 and math.abs(pos.Z - b.z) < 30 then
				return true
			end
		end
	end
	return false
end

-- Everything in a box: what may be cleared, what may not, and whether a street is in it. Things that end below `floor`
-- (kerbs, paving) do not count.
type Found = { clear: { [Instance]: string }, blocked: { [Instance]: string }, street: boolean }
local function find(cf: CFrame, size: Vector3, floor: number, into: Found?): Found
	local found: Found = into or { clear = {}, blocked = {}, street = false }
	for _, p in Workspace:GetPartBoundsInBox(cf, size, boxes) do
		local owner, folder = ownerOf(p)
		local r = p.CFrame
		local s = p.Size
		local half = math.abs(r.RightVector.Y) * s.X + math.abs(r.UpVector.Y) * s.Y + math.abs(r.LookVector.Y) * s.Z
		if folder == "Streets" or p.Name == "Road" or p.Name == "Sidewalk" then
			found.street = true
		elseif p.Position.Y + half / 2 > floor then
			local list = if mayClear(owner, folder) then found.clear else found.blocked
			list[owner] = `{folder}/{owner.Name}`
		end
	end
	return found
end

-- The plan ----------------------------------------------------------------------------------------------------------

type Piece = { s: number, len: number, a: Vector3, b: Vector3, up: Vector3, low: number, bridge: boolean }

local path = TrackPath.main()

-- How far a straight piece may be from the curve it stands for.
local function strays(s: number, len: number): boolean
	local a, b = path:at(s).Position, path:at(s + len).Position
	for _, t in { 0.25, 0.5, 0.75 } do
		if (path:at(s + len * t).Position - a:Lerp(b, t)).Magnitude > 0.5 then
			return true
		end
	end
	return false
end

local function pieces(): { Piece }
	local list: { Piece } = {}
	local s = 0
	while s < path.length - 0.5 do
		local len = math.min(200, path.length - s)
		while len > 16 and strays(s, len) do
			len *= 0.85
		end
		if path.length - s - len < 8 then
			len = path.length - s
		end
		local low = math.huge
		for t = 0, 1, 0.25 do
			local cf = path:at(s + len * t)
			for _, x in { -7, 0, 7 } do
				low = math.min(low, under((cf * CFrame.new(x, 2, 0)).Position))
			end
		end
		local mid = path:at(s + len / 2)
		local a, b = path:at(s).Position, path:at(s + len).Position
		local bridge = math.min(a.Y, b.Y, mid.Position.Y) - low > 7
		table.insert(list, { s = s, len = len, a = a, b = b, up = mid.UpVector, low = low, bridge = bridge })
		s += len
	end
	return list
end

-- Does this thing itself reach into the box? The box query goes by bounding boxes, and a house with a crooked garden
-- fence has a big one; rays along the track feel for its real shape.
local function reaches(owner: Instance, box: CFrame, size: Vector3): boolean
	local only = RaycastParams.new()
	only.FilterType, only.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { owner }
	for x = -size.X / 2, size.X / 2, 2 do
		for y = -size.Y / 2, size.Y / 2, 2 do
			for _, way in { -1, 1 } do
				local from = (box * CFrame.new(x, y, -way * size.Z / 2)).Position
				if Workspace:Raycast(from, box.LookVector * -way * size.Z, only) then
					return true
				end
			end
		end
	end
	return false
end

-- The room a train needs over one piece: 20 wide, 21 high.
local function clearance(p: Piece, into: Found)
	local base = CFrame.lookAt((p.a + p.b) / 2, p.b, p.up)
	local down = if p.bridge then 2 else 0
	local size = Vector3.new(20, 21 + down, p.len + 1)
	local box = base * CFrame.new(0, (21 - down) / 2, 0)
	local found = find(box, size, math.min(p.a.Y, p.b.Y) - down + 0.8)
	for owner, name in found.clear do
		-- Trees are cleared generously (their crowns cannot be felt with rays), larger things only when really hit.
		if string.match(name, "^Nature/") or reaches(owner, box, size) then
			into.clear[owner] = name
		end
	end
	for owner, name in found.blocked do
		if reaches(owner, box, size) then
			local at = (p.a + p.b) / 2
			into.blocked[owner] = `{name} at {math.floor(at.X)}, {math.floor(at.Z)}`
		end
	end
end

-- Ramps -------------------------------------------------------------------------------------------------------------

local RAMP_WIDTH = 14
local RAMP_GAP = 2.2 -- between the train's side and the platform
local RAMP_SLOPE = 0.22
local PLATFORM = 56
local EVERY = 400 -- studs between ramps where there is room

type Ramp = { s: number, side: number, spans: { { Vector3 } }, found: Found }

-- A spot beside the track, level: x studs to the right of its middle.
local function beside(s: number, x: number): CFrame
	local cf = path:at(s)
	local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	return CFrame.lookAt(cf.Position, cf.Position + flat) * CFrame.new(x, 0, 0)
end

local function between(s: number, from: number, to: number): boolean
	return (s - from) % path.length < (to - from) % path.length
end

-- Stretches of track that keep their sides free: { from, to, side (0 = both) }.
local function reserved(): { { number } }
	local list: { { number } } = {}
	local function around(x: number, z: number, before: number, after: number, side: number)
		local s = path:nearest(Vector3.new(x, GROUND, z))
		table.insert(list, { s - before, s + after, side })
	end
	for _, at in Railway.STATIONS do
		around(at[1], at[2], 212, 212, 0)
	end
	for _, c in Railway.CROSSINGS do
		around(c.at[1], c.at[2], 60, 60, 0)
	end
	for _, c in City.CROSSINGS do
		around(c[1], c[2], 60, 60, 0)
	end
	for _, x in BuildRailway.BIKE_RAMPS do
		around(x, TRACK_Z, 490, 40, 1)
	end
	return list
end

local function tryRamp(s: number, side: number, busy: { { number } }): Ramp?
	local x = side * (Railway.HALF_WIDTH + RAMP_GAP + RAMP_WIDTH / 2)
	-- The flatcars have a rail along their left side, so a platform there is high enough to go over it.
	local lift = DECK + (if side > 0 then 0.2 else 3.9)
	for _, r in busy do
		if (r[3] == 0 or r[3] == side) and (between(s, r[1], r[2] + 200) or between(s + PLATFORM + 60, r[1], r[2])) then
			return nil
		end
	end
	local ramp: Ramp = { s = s, side = side, spans = {}, found = { clear = {}, blocked = {}, street = false } }

	-- Out at sea a ramp comes up out of the water, for swimmers and boats.
	local function soil(pos: Vector3): number
		return math.max(under(pos), WATER - 2)
	end
	-- From the end of the platform at `from` down to the ground, going back (way = -1) or on (way = 1).
	local function descend(from: number, way: number): { Vector3 }?
		local top = beside(from, x).Position.Y + lift
		local function spot(d: number): Vector3
			local p = beside(from + way * d, x).Position
			return Vector3.new(p.X, top - RAMP_SLOPE * d, p.Z)
		end
		local joints: { Vector3 } = { spot(0) }
		local last = 0
		for d = 4, 200, 4 do
			local p = spot(d)
			local g = soil(p + Vector3.new(0, 4, 0))
			if path:radius(from + way * d) < 450 then
				return nil
			end
			if p.Y <= g then
				table.insert(joints, Vector3.new(p.X, g - 0.8, p.Z))
				return joints
			elseif d - last >= 60 then
				table.insert(joints, p)
				last = d
			end
		end
		return nil
	end

	local a, b = beside(s, x).Position, beside(s + PLATFORM, x).Position
	if path:radius(s + PLATFORM / 2) < 450 then
		return nil
	end
	local gb = soil(b + Vector3.new(0, 2, 0))
	local up = Vector3.new(0, lift, 0)
	table.insert(ramp.spans, { a + up, b + up })
	local back = descend(s, -1)
	if back == nil then
		return nil
	end
	local ways = { back }
	if b.Y + lift - gb < 13 then
		local on = descend(s + PLATFORM, 1)
		if on then
			table.insert(ways, on)
		end
	end
	for _, joints in ways do
		for i = 2, #joints do
			table.insert(ramp.spans, { joints[i], joints[i - 1] })
		end
	end
	for _, span in ramp.spans do
		local mid = (span[1] + span[2]) / 2
		local low = math.min(under(span[1] + Vector3.new(0, 3, 0)), under(span[2] + Vector3.new(0, 3, 0)))
		local run = CFrame.lookAt(mid, Vector3.new(span[2].X, mid.Y, span[2].Z))
		local len = ((span[2] - span[1]) * Vector3.new(1, 0, 1)).Magnitude
		local high = math.max(span[1].Y, span[2].Y) + 12
		local cf = run + Vector3.new(0, (low + high) / 2 - mid.Y, 0)
		find(cf, Vector3.new(RAMP_WIDTH + 4, high - low, len + 4), low + 1.6, ramp.found)
		if ramp.found.street or next(ramp.found.blocked) then
			return nil
		end
		-- Soil standing above the planks would swallow the ramp.
		for t = 0.2, 0.8, 0.3 do
			for _, q in { -RAMP_WIDTH / 2, RAMP_WIDTH / 2 } do
				local at = (run * CFrame.new(q, 0, 0)).Position + (span[2] - span[1]) * (t - 0.5)
				if under(at + Vector3.new(0, 30, 0)) > at.Y + 1.5 then
					return nil
				end
			end
		end
	end
	return ramp
end

local function ramps(): { Ramp }
	local list: { Ramp } = {}
	local busy = reserved()
	local side = 1
	local lastEnd = -math.huge
	for k = 0, math.floor(path.length / EVERY) - 1 do
		local home = (k + 0.5) * EVERY
		local ramp: Ramp? = nil
		for _, shift in { 0, 50, -50, 100, -100, 150, -150 } do
			for _, way in { side, -side } do
				if ramp == nil and home + shift - lastEnd > 200 then
					ramp = tryRamp(home + shift, way, busy)
				end
			end
		end
		if ramp then
			table.insert(list, ramp)
			lastEnd = ramp.s
			side = -ramp.side
		end
		if k % 10 == 0 then
			task.wait()
		end
	end
	return list
end

-- Where pillars stand: { s, foot }. They keep off streets and out of buildings.
local function pillars(list: { Piece }): { { number } }
	local out: { { number } } = {}
	local from = 0
	for _, p in list do
		if not p.bridge then
			from = p.s + p.len + 30
			continue
		end
		while from < p.s + p.len do
			local s = math.max(from, p.s)
			for _, shift in { 0, 14, -14, 28, -28, 42 } do
				local cf = beside(s + shift, 0)
				local foot = under(cf.Position)
				local top = cf.Position.Y - 2
				local box = CFrame.new(0, (foot + top) / 2 - cf.Position.Y, 0)
				local found = find(cf * box, Vector3.new(16, math.max(top - foot, 1), 14), foot + 2.5)
				if not found.street and next(found.blocked) == nil and top - foot > 3 then
					table.insert(out, { s + shift, foot })
					break
				end
			end
			from = s + 96
		end
	end
	return out
end

-- Building ----------------------------------------------------------------------------------------------------------

-- What has to make room is kept in ServerStorage.SetAside (attribute From: where it stood), not thrown away.
local function setAside(thing: Instance)
	local store = game:GetService("ServerStorage")
	local aside = store:FindFirstChild("SetAside")
	if aside == nil then
		aside = Instance.new("Folder")
		aside.Name = "SetAside"
		aside.Parent = store
	end
	thing:SetAttribute("From", (thing.Parent :: Instance):GetFullName())
	thing.Parent = aside
end

local function removeAll(found: Found): { [string]: number }
	local gone: { [string]: number } = {}
	for owner, name in found.clear do
		gone[name] = (gone[name] or 0) + 1
		setAside(owner)
	end
	return gone
end

local function listed(names: { [string]: number }): string
	local list: { string } = {}
	for name, n in names do
		table.insert(list, if n > 1 then `{name} x{n}` else name)
	end
	table.sort(list)
	return if #list == 0 then "none" else table.concat(list, ", ")
end

local function count(names: { [Instance]: string }): { [string]: number }
	local out: { [string]: number } = {}
	for _, name in names do
		out[name] = (out[name] or 0) + 1
	end
	return out
end

local function home(): Instance
	local folder = map():FindFirstChild("Railway")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "Railway"
		folder.Parent = map()
	end
	return folder
end

-- A model of our own by this name, empty. It goes into the map once it is finished.
local function fresh(name: string): Model
	local old = home():FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = name
	return m
end

-- The two freight sheds, open at both ends: the stations of the straight stretch.
local function sheds()
	local r = Kit.site("Railway", CFrame.new(0, GROUND, TRACK_Z))
	for _, at in Railway.STATIONS do
		local x = at[1]
		for _, z in { -14, 14 } do
			r:box("ShedWall", 360, 26, 2, x, 0, z, Color3.fromRGB(134, 82, 66), M.Brick)
		end
		for k = -8, 8 do
			for _, z in { -15.4, 15.4 } do
				r:box("ShedPilaster", 3, 27, 1.4, x + k * 21, 0, z, C.CREAM, M.Limestone, { solid = false })
			end
		end
		r:box("ShedRoof", 366, 1.4, 34, x, 26, 0, C.STEEL, M.CorrodedMetal)
		r:box("ShedMonitor", 340, 5, 12, x, 27, 0, C.TEAL, M.Glass)
		r:sign("SOUTH SHORE FREIGHT", 120, 9, x, 13, 16.6, C.WHITE, C.TEAL, 180)
	end
	r.decor.Parent = map().HeistSites
end

local OLD_TRACK = {
	"Ballast",
	"Rail",
	"Sleeper",
	"SignalPost",
	"SignalArm",
	"SignalLight",
	"Buffer",
	"RampPlank",
	"BikeRamp",
	"RampPost",
	"RunUp",
	"Marker",
	"BikePad",
}

local function clearOldTrack()
	local decor = map().HeistSites:FindFirstChild("RailwayDecor")
	if decor == nil then
		sheds()
		return
	end
	for _, d in decor:GetChildren() do
		if table.find(OLD_TRACK, d.Name) then
			d:Destroy()
		end
	end
end

-- A level crossing from the road kit: a deck between the rails and a gate on the right of each approach.
local function crossings()
	local m = fresh("Crossings")
	local kit = ServerStorage:FindFirstChild("Kit")
	local deck, gate = kit and kit:FindFirstChild("RD_Crossing"), kit and kit:FindFirstChild("RD_Gate")
	for _, c in Railway.CROSSINGS do
		local at = Vector3.new(c.at[1], City.ROAD_TOP, c.at[2])
		local street = CFrame.lookAt(at, at - Vector3.new(c.along[1], 0, c.along[2]))
		if deck and gate then
			local d = deck:Clone()
			d:PivotTo(street)
			d.Parent = m
			for _, turn in { 0, math.pi } do
				local g = gate:Clone()
				g:PivotTo(street * CFrame.Angles(0, turn, 0) * CFrame.new(-25, 0, -30))
				g.Parent = m
			end
		else
			warn("[Railway] no RD_Crossing or RD_Gate in ServerStorage.Kit: the crossings have no deck")
		end
	end
	m.Parent = home()
end

local function buildTrack(): string
	clearOldTrack()
	lookAgain()
	local list = pieces()
	local found: Found = { clear = {}, blocked = {}, street = false }
	for _, p in list do
		clearance(p, found)
	end
	local gone = removeAll(found)
	list = pieces() -- once more, now the ground under what was cleared is in sight
	local posts = pillars(list)

	for _, old in home():GetChildren() do -- a shorter route has fewer stretches than the last one built
		if string.match(old.Name, "^Stretch%d") then
			old:Destroy()
		end
	end
	local stretches: { Model } = {}
	local function stretch(s: number): Model
		local k = math.floor((s % path.length) / STRETCH) + 1
		local m = stretches[k]
		if m == nil then
			m = fresh(string.format("Stretch%02d", k))
			stretches[k] = m
		end
		return m
	end
	for _, p in list do
		local m = stretch(p.s)
		local base = CFrame.lookAt((p.a + p.b) / 2, p.b, p.up)
		local len = (p.b - p.a).Magnitude + 0.7 -- the ends overlap, so a bend shows no wedge of daylight
		if p.bridge then
			part(m, "Deck", Vector3.new(17, 2.6, len), base * CFrame.new(0, -0.7, 0), C.CONCRETE, M.Concrete)
		else
			local deep = math.max(3, base.Position.Y + 0.6 - p.low + 1.5)
			part(m, "Ballast", Vector3.new(15, deep, len), base * CFrame.new(0, 0.6 - deep / 2, 0), BALLAST, M.Pebble)
		end
		thin(part(m, "Sleepers", Vector3.new(10, 0.3, len), base * CFrame.new(0, 0.7, 0), TIMBER, M.WoodPlanks))
		for _, x in { -3.2, 3.2 } do
			thin(part(m, "Rail", Vector3.new(0.4, 0.5, len), base * CFrame.new(x, 1.15, 0), C.STEEL, M.Metal))
		end
	end
	for _, q in posts do
		local cf = beside(q[1], 0)
		local top, foot = cf.Position.Y - 1.8, q[2] - 4
		local at = cf + Vector3.new(0, (top + foot) / 2 - cf.Position.Y, 0)
		part(stretch(q[1]), "Pillar", Vector3.new(9, top - foot, 4.5), at, C.CONCRETE, M.Concrete)
	end
	for _, m in stretches do
		m.Parent = home()
	end
	crossings()
	return `track: {math.floor(path.length)} studs, {#list} pieces, {#posts} pillars, {#stretches} stretches`
		.. `\nremoved: {listed(gone)}\nBLOCKED: {listed(count(found.blocked))}`
end

-- The take-offs of the straight stretch: a dirt run-up beside the line, then a kicker angled across it on to the train.
local function bikeRamps()
	local r = Kit.site("BikeRamps", CFrame.new(0, GROUND, TRACK_Z))
	for _, x in BuildRailway.BIKE_RAMPS do
		local dir = 1
		local yaw = math.rad(25)
		local lip = r.origin * CFrame.new(x, 0, 15.5) -- the lip's inner corner clears the train by 1.8
		local heading = Vector3.new(dir * math.cos(yaw), 0, -math.sin(yaw))
		-- A curved take-off: planks that steepen bit by bit, so a bike rides up it instead of hitting its foot.
		local W, PLANK = 12, 7
		local angles = { 1.5, 3, 4.5, 6, 7.5, 9, 10.5, 12, 13.5, 15, 16, 17, 18 }
		local L, H = 0, 0
		for _, a in angles do
			L += PLANK * math.cos(math.rad(a))
			H += PLANK * math.sin(math.rad(a))
		end
		local foot = lip.Position - heading * L
		local at, y = 0, -1.45
		for k, a in angles do
			local run, rise = PLANK * math.cos(math.rad(a)), PLANK * math.sin(math.rad(a))
			local low = foot + heading * at + Vector3.new(0, y, 0)
			local high = low + heading * run + Vector3.new(0, rise, 0)
			local plank = r:box(if k == #angles then "BikeRamp" else "RampPlank", W, 1, PLANK + 0.3, 0, 0, 0, C.WALNUT, M.WoodPlanks)
			plank.CFrame = CFrame.lookAt((low + high) / 2, high) * CFrame.new(0, -0.5, 0)
			if high.Y > 2.5 then
				for _, side in { -W / 2 + 0.6, W / 2 - 0.6 } do
					local post = r:box("RampPost", 0.8, high.Y + 1, 0.8, 0, 0, 0, C.RUST, M.Metal, { solid = false })
					local across = Vector3.new(-heading.Z, 0, heading.X) * side
					post.CFrame = CFrame.new(high.X + across.X, (high.Y - 3) / 2, high.Z + across.Z)
				end
			end
			at += run
			y += rise
		end
		local pad = foot + Vector3.new(-dir * 330, 0, 0)
		local run = r:box("RunUp", 372, 0.3, 24, 0, 0, 0, Color3.fromRGB(150, 122, 88), M.Ground)
		run.CFrame = CFrame.new((foot + pad) / 2 + Vector3.new(dir * 6, -1.3, 0))
		for k = 0, 5 do
			local at = foot + Vector3.new(-dir * (20 + k * 60), -1.4, -13)
			local arrow = r:box("Marker", 1, 5, 1, 0, 0, 0, if k % 2 == 0 then Color3.fromRGB(236, 120, 40) else C.WHITE, M.SmoothPlastic, { solid = false })
			arrow.CFrame = CFrame.new(at + Vector3.new(0, 2.5, 0))
		end
		local bikePad = r:box("BikePad", 8, 0.4, 12, 0, 0, 0, C.CHARCOAL, M.Asphalt)
		bikePad.CFrame = CFrame.lookAt(pad + Vector3.new(0, -1.2, 0), pad + Vector3.new(dir, -1.2, 0))
		CollectionService:AddTag(bikePad, "BikePad")
	end
	local old = home():FindFirstChild("BikeRamps")
	if old then
		old:Destroy()
	end
	r.decor.Name = "BikeRamps"
	r.decor.Parent = home()
end

-- Signals on the left of the line where the bed is low, away from ramps and streets.
local function signals(list: { Ramp })
	local m = fresh("Signals")
	for s = 250, path.length, 800 do
		local cf = beside(s, -11.5)
		local foot = under(cf.Position + Vector3.new(0, 2, 0))
		local free = cf.Position.Y - foot < 4
		for _, ramp in list do
			free = free and (ramp.side > 0 or not between(s, ramp.s - 210, ramp.s + 270))
		end
		local at = CFrame.new(cf.Position.X, foot, cf.Position.Z) * cf.Rotation
		local found = find(at * CFrame.new(0, 10, 0), Vector3.new(4, 22, 4), foot + 1)
		if free and not found.street and next(found.blocked) == nil and next(found.clear) == nil then
			thin(part(m, "SignalPost", Vector3.new(0.7, 20, 0.7), at * CFrame.new(0, 10, 0), C.CHARCOAL, M.Metal))
			thin(part(m, "SignalArm", Vector3.new(1.6, 3.6, 0.6), at * CFrame.new(0.6, 18, 0), C.CHARCOAL, M.Metal))
			local green = Color3.fromRGB(80, 220, 120)
			thin(part(m, "SignalLight", Vector3.new(0.9, 0.9, 0.3), at * CFrame.new(0.6, 18.6, 0.4), green, M.Neon))
		end
	end
	m.Parent = home()
end

local function buildRamps(): string
	lookAgain()
	for _, m in home():GetChildren() do
		if string.match(m.Name, "^Ramp%d") then
			m:Destroy()
		end
	end
	local list = ramps()
	local gone: { [string]: number } = {}
	for k, ramp in list do
		for name, n in removeAll(ramp.found) do
			gone[name] = (gone[name] or 0) + n
		end
		local m = fresh(string.format("Ramp%02d", k))
		for i, span in ramp.spans do
			local from, to = span[1], span[2]
			local base = CFrame.lookAt((from + to) / 2, to)
			local size = Vector3.new(RAMP_WIDTH, 1, (to - from).Magnitude + 0.5)
			part(m, if i == 1 then "Platform" else "Plank", size, base * CFrame.new(0, -0.5, 0), C.WALNUT, M.WoodPlanks)
			for _, top in if i == 1 then { from, to } else { from } do -- a trestle under every joint
				local foot = under(top - Vector3.new(0, 1.2, 0))
				local high = top.Y - 1 - foot
				if high > 5 then
					local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
					local at = Vector3.new(top.X, foot + high / 2 - 1, top.Z)
					local trestle = Vector3.new(RAMP_WIDTH - 3, high + 2, 1.4)
					part(m, "Trestle", trestle, CFrame.lookAt(at, at + flat), C.RUST, M.Metal)
				end
			end
			if i == 1 then
				local edge = base * CFrame.new(-ramp.side * (RAMP_WIDTH / 2 - 0.4), 0.05, 0)
				thin(part(m, "Edge", Vector3.new(0.6, 0.12, size.Z), edge, ORANGE, M.Neon))
			elseif under(from + Vector3.new(0, 3, 0)) > from.Y then
				for _, x in { -RAMP_WIDTH / 2 - 0.8, RAMP_WIDTH / 2 + 0.8 } do -- posts either side of the foot
					local at = (CFrame.lookAt(from, Vector3.new(to.X, from.Y, to.Z)) * CFrame.new(x, 2.5, 0))
					thin(part(m, "Marker", Vector3.new(0.9, 6, 0.9), at, ORANGE, M.SmoothPlastic))
				end
			end
		end
		m.Parent = home()
	end
	signals(list)
	bikeRamps()
	return `ramps: {#list} along the loop and {#BuildRailway.BIKE_RAMPS} take-offs\nremoved for ramps: {listed(gone)}`
end

-- The train ---------------------------------------------------------------------------------------------------------

-- Built in its own space (local +X = front, the middle of the vault car = 0) standing at the first station, then every
-- part is welded to the root of its car. It stays anchored for the editor; TrainService sets it free.
local function buildTrain(): string
	local old = map().Robberies:FindFirstChild("SouthShoreFreight")
	if old then
		old:Destroy()
	end
	local first = Railway.STATIONS[1]
	local origin = path:at((path:nearest(Vector3.new(first[1], GROUND, first[2])))) * FRONT
	local t = Kit.site("SouthShoreFreight", origin, "Train", "SOUTH SHORE FREIGHT")
	t.decor:Destroy()
	local cars = Instance.new("Model")
	cars.Name = "Cars"
	t.decor = cars
	local S = Railway.CAR_LENGTH
	local roots: { [number]: BasePart } = {}
	for _, car in Railway.CARS do
		local root = t:box("Root" .. car.name, S - 6, 1.4, 6, car.at, 2.8, 0, C.CHARCOAL, M.Metal)
		root.CustomPhysicalProperties = PhysicalProperties.new(4, 0.3, 0, 1, 1)
		root:SetAttribute("Seat", CFrame.new(0, 3.5, 0)) -- where it sits in its car's own frame
		root.RootPriority = 127
		roots[math.floor(car.at / S + 0.5)] = root
	end
	local function bogies(x: number)
		for _, bx in { x - 19, x + 19 } do
			t:box("Bogie", 11, 1.8, 7, bx, 1.4, 0, C.CHARCOAL, M.Metal, { solid = false })
			for _, wx in { -3.4, 3.4 } do
				for _, wz in { -3.3, 3.3 } do
					local w = t:box("Wheel", 0.8, 2.8, 2.8, bx + wx, 1.4 - 0.2, wz, C.STEEL, M.Metal, { solid = false })
					w.Shape = Enum.PartType.Cylinder
					w.CFrame *= CFrame.Angles(0, math.rad(90), 0)
				end
			end
		end
	end
	local function deck(x: number, w: number, color: Color3): Part
		local d = t:box("Deck", w, 1.4, 16, x, DECK - 1.4, 0, color, M.DiamondPlate)
		for _, z in { -7.6, 7.6 } do
			t:box("DeckSill", w, 1.6, 0.8, x, DECK - 2.4, z, C.CHARCOAL, M.Metal, { solid = false })
		end
		bogies(x)
		return d
	end
	-- Locomotive (x = 120).
	deck(2 * S, 58, C.TEAL)
	t:box("LocoHood", 36, 9, 10, 2 * S - 8, DECK, 0, C.TEAL, M.Metal)
	t:box("LocoStripe", 36.2, 1.4, 10.2, 2 * S - 8, DECK + 4, 0, C.GOLD, M.SmoothPlastic, { solid = false })
	t:box("LocoCab", 11, 13, 13, 2 * S + 14, DECK, 0, C.TEAL, M.Metal)
	t:box("LocoGlass", 11.3, 3.4, 12, 2 * S + 14, DECK + 8, 0, Color3.fromRGB(36, 46, 56), M.Glass, { solid = false })
	t:box("LocoNose", 8, 7, 10, 2 * S + 23, DECK, 0, C.TEAL, M.Metal)
	t:box("LocoPlow", 3, 4, 13, 2 * S + 28.5, 0.8, 0, Color3.fromRGB(196, 60, 48), M.Metal, { solid = false })
	for _, z in { -3, 3 } do
		local lamp = t:box("Headlamp", 0.4, 1.4, 1.4, 2 * S + 27.1, DECK + 4.6, z, C.WARM, M.Neon, { solid = false })
		local beam = Instance.new("SpotLight")
		beam.Face, beam.Range, beam.Angle, beam.Brightness = Enum.NormalId.Right, 60, 50, 4
		beam.Parent = lamp
	end
	for k = 0, 3 do
		t:post("LocoFan", 2.2, 0.8, 2 * S - 22 + k * 8, DECK + 9, 0, C.CHARCOAL, M.Metal, { solid = false })
	end
	-- Two landing flatcars either side of the vault car.
	for _, x in { S, -S } do
		deck(x, 58, C.RUST)
		-- The bike take-offs are on the right (+Z), so a rail on the left catches bikes that land long.
		t:box("CatchRail", 58, 3.4, 0.6, x, DECK, -7.7, C.CHARCOAL, M.Metal)
		for k = -4, 4 do
			t:box("RailStake", 0.6, 3.8, 0.9, x + k * 7, DECK, -7.8, C.GOLD, M.Metal, { solid = false })
		end
		for k = -3, 3 do
			t:box("DeckPlank", 5, 0.12, 15, x + k * 8, DECK, 0, C.WALNUT, M.WoodPlanks, { solid = false })
		end
	end
	t:box("Tarp", 12, 5, 10, S + 20, DECK, 0, Color3.fromRGB(86, 96, 70), M.Fabric)
	t:box("SpoolStack", 10, 6, 10, -S - 22, DECK, 0, C.WALNUT, M.WoodPlanks)
	-- The vault car (x = 0): armoured walls, a hatch at each end.
	deck(0, 58, C.CHARCOAL)
	for _, z in { -7.2, 7.2 } do
		t:box("VaultWall", 54, 11, 1, 0, DECK, z, C.STEEL, M.DiamondPlate)
		for k = -4, 4 do
			t:box("VaultRib", 1.2, 11, 0.6, k * 6.4, DECK, z + (if z > 0 then 0.7 else -0.7), C.CHARCOAL, M.Metal, { solid = false })
		end
	end
	t:box("VaultRoof", 55, 1, 15.4, 0, DECK + 11, 0, C.STEEL, M.DiamondPlate)
	for _, side in { -1, 1 } do
		for _, z in { -5.1, 5.1 } do
			t:box("VaultEnd", 1, 11, 4.2, side * 26.6, DECK, z, C.STEEL, M.DiamondPlate)
		end
		t:box("VaultLintel", 1, 2.6, 6.2, side * 26.6, DECK + 8.4, 0, C.STEEL, M.DiamondPlate)
		t:step(if side < 0 then "hatchA" else "hatchB", 0.8, 8.4, 6, side * 26.6, DECK, 0, C.GOLD, M.CorrodedMetal)
	end
	for k = 0, 2 do
		t:panel(4, 1.4, -16 + k * 16, DECK + 10.6, 0, 20)
	end
	for k = 0, 5 do
		local x, z = -15 + (k % 3) * 15, if k < 3 then -4.6 else 4.6
		t:box("BullionRack", 6, 1.2, 3.4, x, DECK, z, C.CHARCOAL, M.Metal)
		t:step("bullion", 5, 1.6, 2.8, x, DECK + 1.2, z, C.GOLD, M.Foil, { solid = false })
	end
	-- Caboose (x = -120) with the signal box.
	deck(-2 * S, 58, C.RUST)
	t:box("Caboose", 30, 10, 12, -2 * S - 8, DECK, 0, C.RUST, M.Metal)
	t:box("CabooseRoof", 33, 1, 14, -2 * S - 8, DECK + 10, 0, C.CHARCOAL, M.Metal)
	t:box("CabooseGlass", 22, 3, 12.3, -2 * S - 8, DECK + 5, 0, Color3.fromRGB(36, 46, 56), M.Glass, { solid = false })
	t:step("flare", 2, 3.4, 2, -S + 20, DECK, 5.4, Color3.fromRGB(214, 60, 48), M.Metal)
	local pickup = t:box("PickupDeck", 2, 0.2, 2, -S + 4, DECK + 0.1, 0, C.WHITE, nil, { solid = false, clear = 1 })
	pickup.CanQuery = false
	-- Walkways over the couplings, each fixed to the car in front of it.
	for k = -1.5, 1.5 do
		t:box("Walkway", 6, 0.6, 7, k * S, DECK - 0.6, 0, C.STEEL, M.DiamondPlate)
	end
	-- One robbery volume round each car: on a bend a single box would leave the ends of the train outside.
	local vault: BasePart? = nil
	for _, car in Railway.CARS do
		local volume = t:volume(S + 4, 60, 40, car.at, -4, 0)
		if car.at == 0 then
			vault = volume
		end
	end
	t.model.PrimaryPart = vault -- the vault car stands for the train on the map
	t.model:SetAttribute("Moving", true)
	for _, g in { { S + 6, 0, -90 }, { -S - 8, 3, 90 }, { -2 * S + 14, 0, -90 } } do
		t:guard(g[1], DECK + 0.1, g[2], g[3], nil):SetAttribute("Static", true)
	end
	;(require(script.Parent.BuildHaul) :: any).train(t) -- the models over these blocks
	cars.Parent = t.model
	for _, d in t.model:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("Seat") == nil then
			local x = origin:PointToObjectSpace(d.Position).X
			local root = roots[math.clamp(math.floor((x + S / 2 + 0.05) / S), -2, 2)]
			d.Massless = true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = root, d
			weld.Parent = d
		end
	end
	t.model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(t.model, "HeistTrain")
	t.model.Parent = map().Robberies
	return `train: {t.count} blocks in {#Railway.CARS} cars`
end

function BuildRailway.build(only: string?): string
	local out: { string } = {}
	if only == nil or only == "track" then
		table.insert(out, buildTrack())
		task.wait()
	end
	if only == nil or only == "ramps" then
		table.insert(out, buildRamps())
		task.wait()
	end
	if only == nil or only == "train" then
		table.insert(out, buildTrain())
	end
	local made = 0
	for _, d in home():GetDescendants() do
		if d:IsA("BasePart") then
			made += 1
		end
	end
	table.insert(out, `Map.Railway: {made} parts`)
	return table.concat(out, "\n")
end

-- A dry run: what build() would make, remove and find in its way.
function BuildRailway.survey(): string
	lookAgain()
	local list = pieces()
	local found: Found = { clear = {}, blocked = {}, street = false }
	local bridge = 0
	for _, p in list do
		clearance(p, found)
		bridge += if p.bridge then p.len else 0
	end
	local posts = pillars(list)
	local out = {
		`{math.floor(path.length)} studs, {#list} pieces, {math.floor(bridge)} on viaducts, {#posts} pillars`,
		`removes: {listed(count(found.clear))}`,
		`BLOCKED: {listed(count(found.blocked))}`,
	}
	local made, last = 0, 0
	for _, r in ramps() do
		local top = r.spans[1][1]
		made += #r.spans
		local side = if r.side > 0 then "right" else "left"
		local up, x, z = math.floor(top.Y - under(top)), math.floor(top.X), math.floor(top.Z)
		table.insert(
			out,
			`ramp at {r.s} (+{r.s - last}) {side}, {#r.spans} spans, {up} up, x {x} z {z}`
				.. ` clears {listed(count(r.found.clear))}`
		)
		last = r.s
	end
	table.insert(out, `{made} ramp spans`)
	return table.concat(out, "\n")
end

return BuildRailway
