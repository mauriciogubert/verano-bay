--!strict
-- Studio tool (GAME_PROMPT section 8): generates the gameplay-accurate graybox city into
-- Workspace.Map. Run from the Edit command bar, then save the place:
--   require(game.ServerStorage.Tools.GenerateGraybox).build()
-- Rebuilding replaces Workspace.Map. It also removes the old Baseplate, moves the
-- SpawnLocation to the Eastside new-player spawn, and rebuilds the Phase 1 test track.
--
-- The street network (intersections and segments) comes from Config.City.network():
-- Downtown's 7 x 7 grid, Eastside's 5 x 5 grid and the three connector roads.
--
-- What it makes (dimensions from Config.City):
--   Map.Ground          16 tiles of 2048 x 16 x 2048 (top at y = 0) covering +-4096
--   Map.Downtown        asphalt (top 0.05), block pads = sidewalks (top 0.55), towers
--   Map.Eastside        asphalt, low-rise blocks, the Eastside sites (Phase 3)
--   Map.Connectors      the three roads from Downtown to Eastside, with sidewalks
--   Map.Markings        lane lines and stop lines for every segment
--   Map.Lockup          the Verano County Lockup graybox (Phase 3)
--   Map.RoadGraph       RoadNode parts (Model, Persistent streaming), section 7.2
--   Map.WalkGraph       WalkNode parts (server only in practice)
--   Map.Intersections   one Model per intersection: traffic signals + walk signals
--   Map.Sites           tagged positions of gameplay sites
--   Map.Robberies       corner store robbery models (Phase 3)
-- Anything that blocks line of sight lives in a folder named "Blocks" or in Map.Lockup.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

export type NodeRec = {
	id: number,
	pos: Vector3,
	links: { number },
	intersection: string,
	kind: string, -- road: "entry" | "lane" | "stop" | "turn"; walk: "corner" | "walk"
	approach: string?, -- road stop nodes: "EW" | "NS"
	speed: number?, -- road nodes: speed limit
	road: string?, -- road nodes: named road ("Route9") or ""
	meta: { at: string, dir: number, lane: number }?,
}

local GenerateGraybox = {}

local ASPHALT = Color3.fromRGB(48, 48, 52)
local CONCRETE = Color3.fromRGB(165, 165, 160)
local WHITE = Color3.fromRGB(235, 235, 235)
local YELLOW = Color3.fromRGB(230, 190, 50)

local function key(id: string, dir: number, lane: number): string
	return `{id}_{dir}_{lane}`
end

local function center(int: City.Intersection, y: number): Vector3
	return Vector3.new(int.x, y, int.z)
end

-- Road graph as data. Every lane segment between two intersections gets an entry
-- node, middle nodes (about every 108 studs, at least two) and a stop node. At an
-- intersection the inner lane (1) goes straight or left, the outer lane goes straight
-- or right; where a lane has no option it may take any turn that exists. Each segment
-- has one lane change per direction (first middle node -> the other lane's second
-- middle node), which also keeps the two lanes one connected network.
function GenerateGraybox.roadNodes(): { NodeRec }
	local d = City.Downtown
	local ints, segs = City.network()
	local speedOf: { [string]: { speed: number, road: string } } = {}
	for _, s in segs do
		speedOf[`{s.a}>{s.dir}`] = { speed = s.speed, road = s.road }
		speedOf[`{s.b}>{(s.dir + 2) % 4}`] = { speed = s.speed, road = s.road }
	end
	local order: { string } = {}
	for id in ints do
		table.insert(order, id)
	end
	table.sort(order)

	local nodes: { NodeRec } = {}
	local entries: { [string]: NodeRec } = {}

	local function add(pos: Vector3, intersection: string, kind: string, info: { speed: number, road: string }): NodeRec
		local rec: NodeRec = { id = #nodes + 1, pos = pos, links = {}, intersection = intersection, kind = kind, speed = info.speed, road = info.road }
		table.insert(nodes, rec)
		return rec
	end

	for _, id in order do
		local int = ints[id]
		for dir = 0, 3 do
			local nbId = int.nb[dir]
			if nbId == nil then
				continue
			end
			local info = speedOf[`{id}>{dir}`]
			local h = City.heading(dir)
			local right = City.heading(City.rightOf(dir))
			local a = center(int, City.ROAD_TOP)
			local b = center(ints[nbId], City.ROAD_TOP)
			local length = (b - a).Magnitude - 2 * d.stopDistance
			local intervals = math.max(3, math.round(length / 108))
			local mids: { { NodeRec } } = {}
			-- Right turns arrive in the inner lane, so an outer lane with no straight-on
			-- feeder gets no entry node: it starts with a lane change from the inner
			-- lane's entry instead.
			local fed = int.nb[(dir + 2) % 4] ~= nil
			local firstEntry: NodeRec? = nil
			for lane = 1, d.lanesPerDirection do
				local offset = right * (d.laneWidth * (lane - 0.5))
				local p0 = a + h * d.stopDistance + offset
				local p3 = b - h * d.stopDistance + offset
				local laneMids: { NodeRec } = {}
				for k = 1, intervals - 1 do
					table.insert(laneMids, add(p0:Lerp(p3, k / intervals), "", "lane", info))
				end
				local stop = add(p3, nbId, "stop", info)
				stop.approach = City.axisOf(dir)
				stop.meta = { at = nbId, dir = dir, lane = lane }
				if lane == 1 or fed then
					local entry = add(p0, id, "entry", info)
					table.insert(entry.links, laneMids[1].id)
					entries[key(id, dir, lane)] = entry
					firstEntry = firstEntry or entry
				else
					table.insert((firstEntry :: NodeRec).links, laneMids[1].id)
				end
				for k = 1, #laneMids - 1 do
					table.insert(laneMids[k].links, laneMids[k + 1].id)
				end
				table.insert(laneMids[#laneMids].links, stop.id)
				mids[lane] = laneMids
			end
			for lane = 1, d.lanesPerDirection - 1 do
				table.insert(mids[lane][1].links, mids[lane + 1][2].id)
				table.insert(mids[lane + 1][1].links, mids[lane][2].id)
			end
		end
	end

	-- Right turns follow a 16-stud arc into the right street's inner lane, through two
	-- extra "turn" nodes: a straight chord from the outer lane would cut across the
	-- square curb corner. (Arc center, in forward/side coordinates from the
	-- intersection center: f = -o2 - R, s = o1 + R, where o1 and o2 are the lane offsets.)
	local TURN_RADIUS = 16
	local function rightTurn(stop: NodeRec, entry: NodeRec, dir: number, o1: number, o2: number): NodeRec
		local m = stop.meta :: { at: string, dir: number, lane: number }
		local c = center(ints[m.at], City.ROAD_TOP)
		local f = City.heading(dir)
		local s = City.heading(City.rightOf(dir))
		local function at(fc: number, sc: number): Vector3
			return c + f * fc + s * sc
		end
		local R = TURN_RADIUS
		local cf, cs = -o2 - R, o1 + R
		local info = { speed = entry.speed :: number, road = entry.road :: string }
		local first = add(at(cf, o1), m.at, "turn", info)
		local mid = add(at(cf + R * math.sqrt(0.5), cs - R * math.sqrt(0.5)), m.at, "turn", info)
		table.insert(first.links, mid.id)
		table.insert(mid.links, entry.id)
		return first
	end

	local outer = d.lanesPerDirection
	local stops: { NodeRec } = {}
	for _, rec in nodes do
		if rec.meta then
			table.insert(stops, rec)
		end
	end
	for _, stop in stops do
		local m = stop.meta :: { at: string, dir: number, lane: number }
		local o1 = d.laneWidth * (m.lane - 0.5)
		local function go(dir: number, lane: number)
			local e = entries[key(m.at, dir, lane)]
			if e == nil then
				return
			end
			if dir == City.rightOf(m.dir) then
				local first = rightTurn(stop, e, m.dir, o1, d.laneWidth * (lane - 0.5))
				table.insert(stop.links, first.id)
			else
				table.insert(stop.links, e.id)
			end
		end
		local before = #stop.links
		go(m.dir, m.lane)
		if m.lane == 1 then
			go(City.leftOf(m.dir), 1)
		elseif m.lane == outer then
			go(City.rightOf(m.dir), 1)
		end
		if #stop.links == before then
			go(City.rightOf(m.dir), 1)
			go(City.leftOf(m.dir), 1)
		end
	end
	return nodes
end

export type Block = { key: string, district: string, bx: number, bz: number, center: Vector3 }

-- Every city block (Downtown and Eastside), in a fixed order.
function GenerateGraybox.blocks(): { Block }
	local list: { Block } = {}
	local d = City.Downtown
	for bx = 0, d.blocks - 1 do
		for bz = 0, d.blocks - 1 do
			table.insert(list, { key = `Downtown_{bx}_{bz}`, district = "Downtown", bx = bx, bz = bz, center = City.blockCenter(bx, bz) })
		end
	end
	local e = City.Eastside
	for c = 0, e.cols - 1 do
		for r = 0, e.rows - 1 do
			table.insert(list, { key = `Eastside_{c}_{r}`, district = "Eastside", bx = c, bz = r, center = City.eastsideBlockCenter(c, r) })
		end
	end
	local h = City.Harborside
	for c = 0, h.cols - 1 do
		for r = 0, h.rows - 1 do
			table.insert(list, { key = `Harborside_{c}_{r}`, district = "Harborside", bx = c, bz = r, center = City.harborBlockCenter(c, r) })
		end
	end
	return list
end

-- Walk graph as data: a ring of 16 nodes around each block's sidewalk (corners plus
-- three between), two-way links, crosswalk links between facing block corners of the
-- same district, and a walkway along each connector road that joins the districts.
function GenerateGraybox.walkNodes(): { NodeRec }
	local d = City.Downtown
	local ints = City.network()
	local half = City.pitch() / 2
	local ring = d.blockSize / 2 + d.sidewalk / 2
	local nodes: { NodeRec } = {}
	local corners: { [string]: NodeRec } = {}
	local intAt: { [string]: string } = {}
	for id, int in ints do
		intAt[`{math.round(int.x)}_{math.round(int.z)}`] = id
	end

	local function link(a: NodeRec, b: NodeRec)
		table.insert(a.links, b.id)
		table.insert(b.links, a.id)
	end
	local function add(pos: Vector3, intersection: string, kind: string): NodeRec
		local rec: NodeRec = { id = #nodes + 1, pos = pos, links = {}, intersection = intersection, kind = kind }
		table.insert(nodes, rec)
		return rec
	end

	-- Corner order around a block: SW, SE, NE, NW as (sx, sz).
	local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
	local blocks = GenerateGraybox.blocks()
	for _, blk in blocks do
		local c = blk.center
		local ringNodes: { NodeRec } = {}
		for s = 1, 4 do
			local ca, cb = CORNERS[s], CORNERS[s % 4 + 1]
			local pa = Vector3.new(c.X + ca[1] * ring, City.SIDEWALK_TOP, c.Z + ca[2] * ring)
			local pb = Vector3.new(c.X + cb[1] * ring, City.SIDEWALK_TOP, c.Z + cb[2] * ring)
			for k = 0, 3 do
				local isCorner = k == 0
				local int = if isCorner then intAt[`{math.round(c.X + ca[1] * half)}_{math.round(c.Z + ca[2] * half)}`] or "" else ""
				local rec = add(pa:Lerp(pb, k / 4), int, if isCorner then "corner" else "walk")
				table.insert(ringNodes, rec)
				if isCorner then
					corners[`{blk.key}_{ca[1]}_{ca[2]}`] = rec
				end
			end
		end
		for k = 1, #ringNodes do
			link(ringNodes[k], ringNodes[k % #ringNodes + 1])
		end
	end

	local function corner(district: string, bx: number, bz: number, sx: number, sz: number): NodeRec?
		return corners[`{district}_{bx}_{bz}_{sx}_{sz}`]
	end
	for _, blk in blocks do
		local east = corner(blk.district, blk.bx + 1, blk.bz, -1, -1)
		if east then -- across the north-south street to the +X block
			link(corner(blk.district, blk.bx, blk.bz, 1, -1) :: NodeRec, east)
			link(corner(blk.district, blk.bx, blk.bz, 1, 1) :: NodeRec, corner(blk.district, blk.bx + 1, blk.bz, -1, 1) :: NodeRec)
		end
		local north = corner(blk.district, blk.bx, blk.bz + 1, -1, -1)
		if north then -- across the east-west street to the +Z block
			link(corner(blk.district, blk.bx, blk.bz, -1, 1) :: NodeRec, north)
			link(corner(blk.district, blk.bx, blk.bz, 1, 1) :: NodeRec, corner(blk.district, blk.bx, blk.bz + 1, 1, -1) :: NodeRec)
		end
	end

	-- Connector walkways: on the side of the road where both districts have a block.
	local n = d.blocks
	local e = City.Eastside
	for _, con in City.CONNECTORS do
		local r = con.row - e.rowStart -- Eastside street index of this road
		local side = if r < e.rows then 1 else -1
		local dtRow = if side == 1 then con.row else con.row - 1
		local esRow = if side == 1 then r else r - 1
		local dt = corner("Downtown", n - 1, dtRow, 1, -side) :: NodeRec
		local es = corner("Eastside", 0, esRow, -1, -side) :: NodeRec
		local z = City.streetCenter(con.row) + side * (d.streetWidth / 2 + d.sidewalk / 2)
		local x0 = City.streetCenter(n) + d.streetWidth / 2 + d.sidewalk / 2
		local x1 = City.eastsideStreetX(0) - d.streetWidth / 2 - d.sidewalk / 2
		local a = add(Vector3.new(x0, City.SIDEWALK_TOP, z), City.intersectionId(n, con.row), "corner")
		local b = add(Vector3.new(x1, City.SIDEWALK_TOP, z), `E0_{r}`, "corner")
		link(dt, a)
		local steps = math.max(2, math.round((x1 - x0) / 100))
		local prev = a
		for k = 1, steps - 1 do
			local mid = add(Vector3.new(x0 + (x1 - x0) * k / steps, City.SIDEWALK_TOP, z), "", "walk")
			link(prev, mid)
			prev = mid
		end
		link(prev, b)
		link(b, es)
	end
	local h = City.Harborside
	for _, con in City.WEST_CONNECTORS do
		local r = con.row - h.rowStart -- Harborside street index of this road
		local side = if r < h.rows then 1 else -1
		local dtRow = if side == 1 then con.row else con.row - 1
		local hbRow = if side == 1 then r else r - 1
		local dt = corner("Downtown", 0, dtRow, -1, -side) :: NodeRec
		local hb = corner("Harborside", h.cols - 1, hbRow, 1, -side) :: NodeRec
		local z = City.streetCenter(con.row) + side * (d.streetWidth / 2 + d.sidewalk / 2)
		local x0 = City.harborStreetX(h.cols) + d.streetWidth / 2 + d.sidewalk / 2
		local x1 = City.streetCenter(0) - d.streetWidth / 2 - d.sidewalk / 2
		local a = add(Vector3.new(x0, City.SIDEWALK_TOP, z), `H{h.cols}_{r}`, "corner")
		local b = add(Vector3.new(x1, City.SIDEWALK_TOP, z), City.intersectionId(0, con.row), "corner")
		link(hb, a)
		local steps = math.max(2, math.round((x1 - x0) / 100))
		local prev = a
		for k = 1, steps - 1 do
			local mid = add(Vector3.new(x0 + (x1 - x0) * k / steps, City.SIDEWALK_TOP, z), "", "walk")
			link(prev, mid)
			prev = mid
		end
		link(prev, b)
		link(b, dt)
	end
	return nodes
end

-- Instances -------------------------------------------------------------------------

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Flat marking on the road: no collision, no queries.
local function marking(parent: Instance, size: Vector3, cf: CFrame, color: Color3): Part
	local p = part(parent, "Mark", size, cf, color, Enum.Material.SmoothPlastic)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	return p
end

-- An invisible, non-colliding marker part.
local function marker(parent: Instance, name: string, size: Vector3, cf: CFrame, tag: string?): Part
	local p = part(parent, name, size, cf, Color3.fromRGB(255, 0, 255), Enum.Material.SmoothPlastic)
	p.Transparency = 1
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if tag then
		CollectionService:AddTag(p, tag)
	end
	return p
end

-- A sign with text on its front (-Z) face.
local function sign(parent: Instance, text: string, size: Vector3, cf: CFrame, color: Color3)
	local p = part(parent, "Sign", size, cf, color, Enum.Material.SmoothPlastic)
	p.CanCollide = false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Parent = gui
	gui.Parent = p
end

-- Collect parts into small folders and parent each one with a yield in between, so
-- Studio never freezes on one huge insert.
local Chunker = {}
Chunker.__index = Chunker

type Chunker = typeof(setmetatable({} :: { parent: Instance, name: string, size: number, count: number, current: Folder?, index: number }, Chunker))

function Chunker.new(parent: Instance, name: string, size: number): Chunker
	return setmetatable({ parent = parent, name = name, size = size, count = 0, current = nil :: Folder?, index = 0 }, Chunker)
end

function Chunker.folder(self: Chunker): Folder
	if self.current == nil or self.count >= self.size then
		self:flush()
		self.index += 1
		local f = Instance.new("Folder")
		f.Name = `{self.name}{self.index}`
		self.current = f
		self.count = 0
	end
	self.count += 1
	return self.current :: Folder
end

function Chunker.flush(self: Chunker)
	if self.current then
		self.current.Parent = self.parent
		self.current = nil
		task.wait()
	end
end

local function nodePart(parent: Instance, rec: NodeRec, tag: string): Part
	local p = Instance.new("Part")
	p.Name = `{tag}{rec.id}`
	p.Size = Vector3.new(1, 1, 1)
	p.Position = rec.pos
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p:SetAttribute("Id", rec.id)
	local links = {}
	for _, id in rec.links do
		table.insert(links, tostring(id))
	end
	p:SetAttribute("Links", table.concat(links, ","))
	p:SetAttribute("Intersection", rec.intersection)
	p:SetAttribute("Kind", rec.kind)
	if tag == "RoadNode" then
		p:SetAttribute("SpeedLimit", rec.speed or City.Downtown.speedLimit)
		p:SetAttribute("Lanes", City.Downtown.lanesPerDirection)
		if rec.road and rec.road ~= "" then
			p:SetAttribute("Road", rec.road)
		end
		if rec.approach then
			p:SetAttribute("Approach", rec.approach)
		end
	else
		p:SetAttribute("Crosswalk", rec.kind == "corner")
	end
	CollectionService:AddTag(p, tag)
	p.Parent = parent
	return p
end

local function buildGround(map: Instance)
	local ground = Instance.new("Folder")
	ground.Name = "Ground"
	for x = -3, 3, 2 do
		for z = -3, 3, 2 do
			part(ground, "Tile", Vector3.new(2048, 16, 2048), CFrame.new(x * 1024, City.GROUND_TOP - 8, z * 1024), Color3.fromRGB(95, 110, 85), Enum.Material.Grass)
		end
	end
	ground.Parent = map
	task.wait()
end

local function blockPad(parent: Instance, c: Vector3)
	local d = City.Downtown
	local pad = d.blockSize + 2 * d.sidewalk
	local padHeight = City.SIDEWALK_TOP - City.ROAD_TOP
	part(parent, "Sidewalk", Vector3.new(pad, padHeight, pad), CFrame.new(c.X, City.ROAD_TOP + padHeight / 2, c.Z), CONCRETE, Enum.Material.Concrete)
end

-- Downtown sites with a real building (Phase 4); their blocks get no towers.
local HEROES = { FirstVeranoBank = true, MarisolJewelers = true, CarDealership = true, VeranoPD = true }

local function buildDowntown(map: Instance)
	local d = City.Downtown
	local half = City.halfExtent()
	local downtown = Instance.new("Folder")
	downtown.Name = "Downtown"
	downtown.Parent = map

	-- Asphalt everywhere; the block pads sit on top of it as sidewalks.
	local asphalt = Instance.new("Folder")
	asphalt.Name = "Asphalt"
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			part(asphalt, "Asphalt", Vector3.new(half, 1, half), CFrame.new(sx * half / 2, City.ROAD_TOP - 0.5, sz * half / 2), ASPHALT, Enum.Material.Asphalt)
		end
	end
	asphalt.Parent = downtown
	task.wait()

	local plazas: { [string]: boolean } = {}
	for _, p in City.PLAZAS do
		plazas[`{p[1]}_{p[2]}`] = true
	end

	local heroes: { [string]: boolean } = {}
	for _, s in City.SITES do
		if HEROES[s.name] then
			heroes[`{s.block[1]}_{s.block[2]}`] = true
		end
	end

	local blocks = Instance.new("Folder")
	blocks.Name = "Blocks"
	blocks.Parent = downtown
	for bx = 0, d.blocks - 1 do
		for bz = 0, d.blocks - 1 do
			local c = City.blockCenter(bx, bz)
			local block = Instance.new("Model")
			block.Name = `Block_{bx}_{bz}`
			blockPad(block, c)
			local rng = Random.new(1000 + bx * 17 + bz * 131)
			if heroes[`{bx}_{bz}`] then
				-- Built by buildHeroes.
			elseif plazas[`{bx}_{bz}`] then
				part(block, "PlazaFloor", Vector3.new(d.blockSize, 0.2, d.blockSize), CFrame.new(c.X, City.SIDEWALK_TOP + 0.1, c.Z), Color3.fromRGB(190, 180, 165), Enum.Material.Pavement)
				for _, o in { { -90, -90 }, { 90, -90 }, { 90, 90 }, { -90, 90 } } do
					part(block, "Planter", Vector3.new(40, 3, 40), CFrame.new(c.X + o[1], City.SIDEWALK_TOP + 1.5, c.Z + o[2]), Color3.fromRGB(80, 120, 60), Enum.Material.Grass)
				end
				part(block, "Fountain", Vector3.new(30, 4, 30), CFrame.new(c.X, City.SIDEWALK_TOP + 2, c.Z), Color3.fromRGB(150, 160, 175), Enum.Material.Marble)
			else
				local size = (d.blockSize - 20) / 2
				for _, o in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
					local height = math.floor(60 + 340 * rng:NextNumber() ^ 2)
					local shade = rng:NextInteger(95, 175)
					local tint = rng:NextInteger(0, 20)
					part(
						block,
						"Building",
						Vector3.new(size, height, size),
						CFrame.new(c.X + o[1] * (size / 2 + 10), City.SIDEWALK_TOP + height / 2, c.Z + o[2] * (size / 2 + 10)),
						Color3.fromRGB(shade, shade, shade + tint),
						Enum.Material.Concrete
					)
				end
			end
			block.Parent = blocks
		end
		task.wait()
	end
end

-- Eastside site buildings. Each faces south (its door is on the -Z wall).
local Sites = {}

-- A hollow box building: floor, roof, three solid walls and a front wall with a
-- door gap. Returns the model and the building's center at floor level.
local function shell(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, door: number): Model
	local model = Instance.new("Model")
	model.Name = name
	local t = 1
	local w, h, dpt = size.X, size.Y, size.Z
	local up = CFrame.new(0, h / 2, 0)
	part(model, "Floor", Vector3.new(w, 0.4, dpt), cf * CFrame.new(0, 0.2, 0), Color3.fromRGB(200, 195, 185), Enum.Material.Concrete)
	part(model, "Roof", Vector3.new(w, t, dpt), cf * CFrame.new(0, h, 0), color, Enum.Material.Concrete)
	part(model, "WallBack", Vector3.new(w, h, t), cf * up * CFrame.new(0, 0, dpt / 2 - t / 2), color, Enum.Material.Concrete)
	part(model, "WallLeft", Vector3.new(t, h, dpt), cf * up * CFrame.new(-w / 2 + t / 2, 0, 0), color, Enum.Material.Concrete)
	part(model, "WallRight", Vector3.new(t, h, dpt), cf * up * CFrame.new(w / 2 - t / 2, 0, 0), color, Enum.Material.Concrete)
	local side = (w - door) / 2
	part(model, "WallFrontL", Vector3.new(side, h, t), cf * up * CFrame.new(-w / 2 + side / 2, 0, -dpt / 2 + t / 2), color, Enum.Material.Concrete)
	part(model, "WallFrontR", Vector3.new(side, h, t), cf * up * CFrame.new(w / 2 - side / 2, 0, -dpt / 2 + t / 2), color, Enum.Material.Concrete)
	part(model, "Lintel", Vector3.new(door, h - 10, t), cf * CFrame.new(0, 10 + (h - 10) / 2, -dpt / 2 + t / 2), color, Enum.Material.Concrete)
	model.Parent = parent
	return model
end

-- A corner store with a register and three cash piles, wrapped in a Robbery model.
local function store(robberies: Instance, blocks: Instance, name: string, label: string, cf: CFrame, color: Color3)
	local size = Vector3.new(70, 18, 50)
	local building = shell(blocks, name, cf, size, color, 12)
	sign(building, label, Vector3.new(40, 6, 1), cf * CFrame.new(0, size.Y + 3, -size.Z / 2) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(230, 120, 30))

	local robbery = Instance.new("Model")
	robbery.Name = name
	robbery:SetAttribute("RobberyId", name)
	robbery:SetAttribute("Kind", "CornerStore")
	robbery:SetAttribute("Label", label)
	CollectionService:AddTag(robbery, "Robbery")
	part(robbery, "Counter", Vector3.new(30, 4, 4), cf * CFrame.new(0, 2.4, size.Z / 2 - 12), Color3.fromRGB(120, 90, 60), Enum.Material.Wood)
	local register = part(robbery, "Register", Vector3.new(2.5, 1.5, 2), cf * CFrame.new(0, 5.2, size.Z / 2 - 12), Color3.fromRGB(40, 40, 45), Enum.Material.SmoothPlastic)
	register:SetAttribute("Step", "register")
	register:SetAttribute("Index", 1)
	CollectionService:AddTag(register, "RobberyStep")
	for k, x in { -28, 28, 0 } do
		local z = if k == 3 then size.Z / 2 - 3 else 0
		local pile = part(robbery, "CashPile", Vector3.new(3, 1.2, 2), cf * CFrame.new(x, 4.6, z), Color3.fromRGB(80, 160, 80), Enum.Material.SmoothPlastic)
		part(robbery, "Shelf", Vector3.new(6, 4, 6), cf * CFrame.new(x, 2, z), Color3.fromRGB(150, 150, 155), Enum.Material.Metal)
		pile:SetAttribute("Step", "grab")
		pile:SetAttribute("Index", k + 1)
		CollectionService:AddTag(pile, "RobberyStep")
	end
	local volume = marker(robbery, "Volume", size + Vector3.new(0, 4, 0), cf * CFrame.new(0, size.Y / 2, 0), "RobberyVolume")
	volume.Transparency = 1
	robbery.Parent = robberies
end

function Sites.build(eastside: Instance, robberies: Instance, sitesFolder: Instance, blocks: Instance, site: { name: string, block: { number }, kind: string }, center: Vector3?, district: string?)
	local c = center or City.eastsideBlockCenter(site.block[1], site.block[2])
	local districtName = district or "Eastside"
	local floor = City.SIDEWALK_TOP
	local siteMarker = marker(sitesFolder, site.name, Vector3.new(4, 4, 4), CFrame.new(c.X, floor + 2, c.Z), "Site")
	siteMarker:SetAttribute("Site", site.name)
	siteMarker:SetAttribute("Kind", site.kind)
	-- The south half of the block faces the street; a parking apron fills the rest.
	part(eastside, "Apron", Vector3.new(300, 0.2, 300), CFrame.new(c.X, floor + 0.1, c.Z), Color3.fromRGB(70, 70, 74), Enum.Material.Asphalt)
	if site.kind == "store" then
		store(robberies, blocks, site.name, site.label or "SUNNY MART", CFrame.new(c.X, floor, c.Z - 120), Color3.fromRGB(235, 220, 160))
	elseif site.kind == "gas" then
		store(robberies, blocks, site.name, "BAYLINE GAS", CFrame.new(c.X, floor, c.Z + 60), Color3.fromRGB(170, 200, 230))
		local canopy = Instance.new("Model")
		canopy.Name = "Canopy"
		part(canopy, "Roof", Vector3.new(70, 2, 40), CFrame.new(c.X, floor + 16, c.Z - 90), Color3.fromRGB(240, 240, 240), Enum.Material.SmoothPlastic)
		for _, o in { { -30, -15 }, { 30, -15 }, { -30, 15 }, { 30, 15 } } do
			part(canopy, "Pillar", Vector3.new(1.5, 16, 1.5), CFrame.new(c.X + o[1], floor + 8, c.Z - 90 + o[2]), Color3.fromRGB(200, 200, 200), Enum.Material.Metal)
		end
		for _, x in { -14, 14 } do
			part(canopy, "Pump", Vector3.new(3, 6, 2), CFrame.new(c.X + x, floor + 3, c.Z - 90), Color3.fromRGB(200, 60, 50), Enum.Material.SmoothPlastic)
		end
		canopy.Parent = eastside
	elseif site.kind == "safehouse" then
		local cf = CFrame.new(c.X, floor, c.Z - 100)
		local building = shell(blocks, site.name, cf, Vector3.new(60, 16, 50), Color3.fromRGB(120, 100, 90), 14)
		sign(building, "SAFEHOUSE", Vector3.new(24, 4, 1), cf * CFrame.new(0, 19, -25) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(40, 140, 90))
		local zone = marker(eastside, "SafehouseZone", Vector3.new(56, 14, 46), cf * CFrame.new(0, 7, 0), "SafehouseZone")
		zone:SetAttribute("Safehouse", districtName)
		local spawnPoint = marker(eastside, "SafehouseSpawn", Vector3.new(4, 1, 4), cf * CFrame.new(0, 3, -40), "SafehouseSpawn")
		spawnPoint:SetAttribute("Safehouse", districtName)
	elseif site.kind == "gunshop" then
		local cf = CFrame.new(c.X, floor, c.Z - 120)
		local building = shell(blocks, site.name, cf, Vector3.new(60, 18, 44), Color3.fromRGB(90, 95, 100), 12)
		sign(building, "AMMO & ARMS", Vector3.new(34, 6, 1), cf * CFrame.new(0, 21, -22) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(180, 40, 40))
		part(building, "Counter", Vector3.new(30, 4, 4), cf * CFrame.new(0, 2.4, 10), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
		local counter = part(building, "ShopCounter", Vector3.new(4, 1, 2), cf * CFrame.new(0, 4.9, 10), Color3.fromRGB(180, 40, 40), Enum.Material.SmoothPlastic)
		counter:SetAttribute("Shop", "GunShop")
		CollectionService:AddTag(counter, "ShopCounter")
	else
		local canopy = Instance.new("Model")
		canopy.Name = site.name
		part(canopy, "Shelter", Vector3.new(120, 2, 30), CFrame.new(c.X, floor + 14, c.Z - 120), Color3.fromRGB(200, 200, 205), Enum.Material.Metal)
		for _, x in { -55, 0, 55 } do
			part(canopy, "Post", Vector3.new(1.5, 14, 1.5), CFrame.new(c.X + x, floor + 7, c.Z - 130), Color3.fromRGB(150, 150, 150), Enum.Material.Metal)
			part(canopy, "Bench", Vector3.new(12, 2, 3), CFrame.new(c.X + x, floor + 1, c.Z - 112), Color3.fromRGB(120, 90, 60), Enum.Material.Wood)
		end
		canopy.Parent = eastside
	end
end

local function buildEastside(map: Instance, sitesFolder: Instance, robberies: Instance)
	local d = City.Downtown
	local e = City.Eastside
	local eastside = Instance.new("Folder")
	eastside.Name = "Eastside"
	eastside.Parent = map
	local x0 = City.eastsideStreetX(0) - d.streetWidth / 2
	local x1 = City.eastsideStreetX(e.cols) + d.streetWidth / 2
	local z0 = City.eastsideStreetZ(0) - d.streetWidth / 2
	local z1 = City.eastsideStreetZ(e.rows) + d.streetWidth / 2
	part(eastside, "Asphalt", Vector3.new(x1 - x0, 1, z1 - z0), CFrame.new((x0 + x1) / 2, City.ROAD_TOP - 0.5, (z0 + z1) / 2), ASPHALT, Enum.Material.Asphalt)

	local siteAt: { [string]: { name: string, block: { number }, kind: string } } = {}
	for _, s in City.EASTSIDE_SITES do
		siteAt[`{s.block[1]}_{s.block[2]}`] = s
	end
	local blocks = Instance.new("Folder")
	blocks.Name = "Blocks"
	blocks.Parent = eastside
	for c = 0, e.cols - 1 do
		for r = 0, e.rows - 1 do
			local center = City.eastsideBlockCenter(c, r)
			local block = Instance.new("Model")
			block.Name = `Block_{c}_{r}`
			blockPad(block, center)
			local site = siteAt[`{c}_{r}`]
			if site then
				block.Parent = eastside
				Sites.build(eastside, robberies, sitesFolder, blocks, site)
			else
				-- Low-rise: 2 x 2 buildings of one or two storeys around a yard.
				local rng = Random.new(5000 + c * 17 + r * 131)
				local size = (d.blockSize - 60) / 2
				for _, o in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
					local height = rng:NextInteger(14, 40)
					local hue = rng:NextNumber()
					part(
						block,
						"Building",
						Vector3.new(size, height, size),
						CFrame.new(center.X + o[1] * (size / 2 + 30), City.SIDEWALK_TOP + height / 2, center.Z + o[2] * (size / 2 + 30)),
						Color3.fromHSV(hue, 0.25, 0.85),
						Enum.Material.Concrete
					)
				end
				block.Parent = blocks
			end
		end
		task.wait()
	end
end

-- The three roads from Downtown to Eastside: asphalt, plus a sidewalk on each side.
local function buildConnectors(map: Instance)
	local d = City.Downtown
	local folder = Instance.new("Folder")
	folder.Name = "Connectors"
	local x0 = City.streetCenter(d.blocks) + d.streetWidth / 2
	local x1 = City.eastsideStreetX(0) - d.streetWidth / 2
	local padHeight = City.SIDEWALK_TOP - City.ROAD_TOP
	for _, con in City.CONNECTORS do
		local z = City.streetCenter(con.row)
		local road = part(folder, if con.road ~= "" then con.road else "Connector", Vector3.new(x1 - x0, 1, d.streetWidth), CFrame.new((x0 + x1) / 2, City.ROAD_TOP - 0.5, z), ASPHALT, Enum.Material.Asphalt)
		road:SetAttribute("Road", con.road)
		for _, side in { -1, 1 } do
			part(folder, "Sidewalk", Vector3.new(x1 - x0, padHeight, d.sidewalk), CFrame.new((x0 + x1) / 2, City.ROAD_TOP + padHeight / 2, z + side * (d.streetWidth / 2 + d.sidewalk / 2)), CONCRETE, Enum.Material.Concrete)
		end
		if con.road ~= "" then
			sign(folder, "ROUTE 9", Vector3.new(14, 6, 1), CFrame.new(x0 + 60, 12, z - 40), Color3.fromRGB(30, 110, 60))
		end
	end
	-- Phase 4: Harborside to Downtown's west edge.
	local xw0 = City.harborStreetX(City.Harborside.cols) + d.streetWidth / 2
	local xw1 = City.streetCenter(0) - d.streetWidth / 2
	for _, con in City.WEST_CONNECTORS do
		local z = City.streetCenter(con.row)
		local road = part(folder, if con.road ~= "" then con.road else "Connector", Vector3.new(xw1 - xw0, 1, d.streetWidth), CFrame.new((xw0 + xw1) / 2, City.ROAD_TOP - 0.5, z), ASPHALT, Enum.Material.Asphalt)
		road:SetAttribute("Road", con.road)
		for _, side in { -1, 1 } do
			part(folder, "Sidewalk", Vector3.new(xw1 - xw0, padHeight, d.sidewalk), CFrame.new((xw0 + xw1) / 2, City.ROAD_TOP + padHeight / 2, z + side * (d.streetWidth / 2 + d.sidewalk / 2)), CONCRETE, Enum.Material.Concrete)
		end
		if con.road ~= "" then
			sign(folder, "ROUTE 9", Vector3.new(14, 6, 1), CFrame.new(xw1 - 60, 12, z - 40), Color3.fromRGB(30, 110, 60))
		end
	end
	folder.Parent = map
	task.wait()
end

-- Markings per street segment: double yellow center line, white lane dividers, and
-- a stop line on every approach into an intersection.
local function buildMarkings(map: Instance)
	local d = City.Downtown
	local ints, segs = City.network()
	local folder = Instance.new("Folder")
	folder.Name = "Markings"
	folder.Parent = map
	local marks = Chunker.new(folder, "Markings", 300)
	local y = City.ROAD_TOP + 0.03
	for _, s in segs do
		local a = center(ints[s.a], y)
		local b = center(ints[s.b], y)
		local h = City.heading(s.dir)
		local right = City.heading(City.rightOf(s.dir))
		local segLength = (b - a).Magnitude - 2 * d.stopDistance
		local mid = (a + b) / 2
		local look = CFrame.lookAt(mid, mid + h)
		marking(marks:folder(), Vector3.new(0.35, 0.05, segLength), look * CFrame.new(-0.3, 0, 0), YELLOW)
		marking(marks:folder(), Vector3.new(0.35, 0.05, segLength), look * CFrame.new(0.3, 0, 0), YELLOW)
		for _, side in { -1, 1 } do
			marking(marks:folder(), Vector3.new(0.3, 0.05, segLength), CFrame.lookAt(mid + right * (side * d.laneWidth), mid + right * (side * d.laneWidth) + h), WHITE)
		end
	end
	for _, int in ints do
		local c = center(int, y)
		for dir = 0, 3 do
			if int.nb[(dir + 2) % 4] == nil then
				continue
			end
			local h = City.heading(dir)
			local right = City.heading(City.rightOf(dir))
			local at = c - h * (d.stopDistance - 0.8) + right * d.laneWidth
			marking(marks:folder(), Vector3.new(d.laneWidth * 2, 0.05, 1.2), CFrame.lookAt(at, at + h), WHITE)
		end
	end
	marks:flush()
end

-- The Verano County Lockup (graybox): a walled yard with a gate on the south side
-- facing Eastside, and a row of 8 closed cells along the north wall.
local function buildLockup(map: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Lockup"
	local c = City.LOCKUP_CENTER
	local s = City.LOCKUP_SIZE
	local floor = City.SIDEWALK_TOP
	local wallColor = Color3.fromRGB(150, 145, 135)
	part(folder, "Yard", Vector3.new(s, floor, s), CFrame.new(c.X, floor / 2, c.Z), Color3.fromRGB(175, 170, 160), Enum.Material.Concrete)
	local wallH, t, gate = 24, 2, 24
	part(folder, "WallN", Vector3.new(s, wallH, t), CFrame.new(c.X, floor + wallH / 2, c.Z + s / 2), wallColor, Enum.Material.Concrete)
	part(folder, "WallE", Vector3.new(t, wallH, s), CFrame.new(c.X + s / 2, floor + wallH / 2, c.Z), wallColor, Enum.Material.Concrete)
	part(folder, "WallW", Vector3.new(t, wallH, s), CFrame.new(c.X - s / 2, floor + wallH / 2, c.Z), wallColor, Enum.Material.Concrete)
	local side = (s - gate) / 2
	part(folder, "WallSW", Vector3.new(side, wallH, t), CFrame.new(c.X - s / 2 + side / 2, floor + wallH / 2, c.Z - s / 2), wallColor, Enum.Material.Concrete)
	part(folder, "WallSE", Vector3.new(side, wallH, t), CFrame.new(c.X + s / 2 - side / 2, floor + wallH / 2, c.Z - s / 2), wallColor, Enum.Material.Concrete)
	sign(folder, "VERANO COUNTY LOCKUP", Vector3.new(60, 6, 1), CFrame.new(c.X, floor + wallH + 4, c.Z - s / 2 - 1.5) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(40, 60, 110))

	-- Cells: 14 x 14 x 12, closed on every side; the front is bars.
	local cellW, cellD, cellH = 14, 14, 12
	local rowZ = c.Z + s / 2 - t - cellD / 2
	local count = 8
	local x0 = c.X - count * cellW / 2 + cellW / 2
	for i = 1, count do
		local x = x0 + (i - 1) * cellW
		local cell = Instance.new("Model")
		cell.Name = `Cell{i}`
		part(cell, "Ceiling", Vector3.new(cellW, 1, cellD), CFrame.new(x, floor + cellH + 0.5, rowZ), wallColor, Enum.Material.Concrete)
		part(cell, "WallL", Vector3.new(1, cellH, cellD), CFrame.new(x - cellW / 2, floor + cellH / 2, rowZ), wallColor, Enum.Material.Concrete)
		if i == count then
			part(cell, "WallR", Vector3.new(1, cellH, cellD), CFrame.new(x + cellW / 2, floor + cellH / 2, rowZ), wallColor, Enum.Material.Concrete)
		end
		for k = 0, 8 do
			part(cell, "Bar", Vector3.new(0.4, cellH, 0.4), CFrame.new(x - cellW / 2 + 0.8 + k * 1.55, floor + cellH / 2, rowZ - cellD / 2), Color3.fromRGB(70, 70, 75), Enum.Material.Metal)
		end
		local spot = marker(cell, "JailCell", Vector3.new(4, 1, 4), CFrame.new(x, floor + 3, rowZ + 2), "JailCell")
		spot:SetAttribute("Cell", i)
		cell.Parent = folder
	end
	-- The searchlight tower (visual only until the Phase 4 escape route).
	part(folder, "Tower", Vector3.new(8, 40, 8), CFrame.new(c.X + s / 2 - 10, floor + 20, c.Z - s / 2 + 10), wallColor, Enum.Material.Concrete)
	-- Phase 4 escape route (GAME_PROMPT 7.5): vent in each cell -> duct over the cell
	-- row -> laundry room (north-west corner) -> yard swept by the searchlight -> climb
	-- the wall at the south-west corner. The gate is closed.
	part(folder, "Gate", Vector3.new(gate, wallH, 1), CFrame.new(c.X, floor + wallH / 2, c.Z - s / 2), Color3.fromRGB(70, 70, 75), Enum.Material.DiamondPlate)
	local escape = Instance.new("Model")
	escape.Name = "EscapeRoute"
	local ductY = floor + cellH + 1 -- top of the cell ceilings
	for i = 1, count do
		local x = x0 + (i - 1) * cellW
		local vent = part(escape, "JailVent", Vector3.new(3, 2, 0.4), CFrame.new(x + 4, floor + 3, rowZ + cellD / 2 - 3.4), Color3.fromRGB(110, 110, 115), Enum.Material.DiamondPlate)
		vent.CanCollide = false
		vent:SetAttribute("Cell", i)
		CollectionService:AddTag(vent, "JailVent")
		local spot = marker(escape, "DuctSpot", Vector3.new(2, 1, 2), CFrame.new(x, ductY + 3, rowZ), "DuctSpot")
		spot:SetAttribute("Cell", i)
	end
	local lx0, lx1 = c.X - s / 2 + t, c.X - s / 2 + t + 44
	local lz0, lz1 = c.Z + s / 2 - t - 48, c.Z + s / 2 - t
	local ductWest, ductEast = (lx0 + lx1) / 2 - 4, x0 + (count - 1) * cellW + cellW / 2
	local ductLen = ductEast - ductWest
	local ductColor = Color3.fromRGB(120, 125, 130)
	part(escape, "DuctFloor", Vector3.new(x0 - cellW / 2 - lx1, 1, 7), CFrame.new((x0 - cellW / 2 + lx1) / 2, ductY - 0.5, rowZ), ductColor, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		part(escape, "DuctWall", Vector3.new(ductLen, 6, 0.5), CFrame.new((ductWest + ductEast) / 2, ductY + 3, rowZ + side * 3.5), ductColor, Enum.Material.Metal)
	end
	part(escape, "DuctRoof", Vector3.new(ductLen, 0.5, 7.5), CFrame.new((ductWest + ductEast) / 2, ductY + 6.25, rowZ), ductColor, Enum.Material.Metal)
	part(escape, "DuctCapE", Vector3.new(0.5, 6, 7), CFrame.new(ductEast, ductY + 3, rowZ), ductColor, Enum.Material.Metal)
	part(escape, "DuctCapW", Vector3.new(0.5, 6, 7), CFrame.new(ductWest, ductY + 3, rowZ), ductColor, Enum.Material.Metal)
	marker(escape, "DuctExit", Vector3.new(6, 6, 6), CFrame.new(ductWest + 4, ductY + 3, rowZ), "DuctExit")
	-- Laundry room: walls on the east and south sides (door to the yard), roof at 12.
	local laundryColor = Color3.fromRGB(190, 185, 170)
	local lh = 12
	part(escape, "LaundryWallE", Vector3.new(1, lh, lz1 - lz0), CFrame.new(lx1, floor + lh / 2, (lz0 + lz1) / 2), laundryColor, Enum.Material.Concrete)
	local doorX, doorW = (lx0 + lx1) / 2, 8
	local segW = (lx1 - lx0 - doorW) / 2
	part(escape, "LaundryWallS", Vector3.new(segW, lh, 1), CFrame.new(lx0 + segW / 2, floor + lh / 2, lz0), laundryColor, Enum.Material.Concrete)
	part(escape, "LaundryWallS", Vector3.new(segW, lh, 1), CFrame.new(lx1 - segW / 2, floor + lh / 2, lz0), laundryColor, Enum.Material.Concrete)
	part(escape, "LaundryLintel", Vector3.new(doorW, 2, 1), CFrame.new(doorX, floor + lh - 1, lz0), laundryColor, Enum.Material.Concrete)
	part(escape, "LaundryRoof", Vector3.new(lx1 - lx0, 1, lz1 - lz0), CFrame.new((lx0 + lx1) / 2, floor + lh + 0.5, (lz0 + lz1) / 2), laundryColor, Enum.Material.Concrete)
	for k = 0, 2 do
		part(escape, "Washer", Vector3.new(4, 4, 4), CFrame.new(lx0 + 6, floor + 2, lz0 + 12 + k * 8), Color3.fromRGB(235, 235, 240), Enum.Material.SmoothPlastic)
	end
	local drop = marker(escape, "LaundryDrop", Vector3.new(4, 1, 4), CFrame.new(doorX, floor + 3, (lz0 + lz1) / 2), "LaundryDrop")
	drop:SetAttribute("Yard", true)
	-- Searchlight: a tower in the yard; the beam (a stepped cone on the ground) is
	-- turned by ArrestService. Range and HalfAngle are read from the model.
	local lightPos = Vector3.new(c.X - 40, floor, c.Z - 20)
	part(escape, "SearchTower", Vector3.new(6, 20, 6), CFrame.new(lightPos + Vector3.new(0, 10, 0)), Color3.fromRGB(90, 90, 95), Enum.Material.Metal)
	local beam = Instance.new("Model")
	beam.Name = "Searchlight"
	beam:SetAttribute("Range", 150)
	beam:SetAttribute("HalfAngle", 7)
	beam:SetAttribute("Period", 12)
	CollectionService:AddTag(beam, "Searchlight")
	local pivot = marker(beam, "Pivot", Vector3.new(1, 1, 1), CFrame.new(lightPos + Vector3.new(0, 0.4, 0)), nil)
	beam.PrimaryPart = pivot
	for k = 1, 5 do
		local dist = 30 * k - 15
		local seg = part(beam, "Beam", Vector3.new(30, 0.1, 2 * math.tan(math.rad(7)) * dist), pivot.CFrame * CFrame.new(dist, 0, 0), Color3.fromRGB(255, 240, 160), Enum.Material.Neon)
		seg.Transparency = 0.7
		seg.CanCollide = false
		seg.CanQuery = false
		seg.CanTouch = false
	end
	beam.Parent = escape
	local wallClimb = part(escape, "JailWall", Vector3.new(4, 8, 4), CFrame.new(c.X - s / 2 + 4, floor + 4, c.Z - s / 2 + 4), Color3.fromRGB(110, 80, 50), Enum.Material.Wood)
	CollectionService:AddTag(wallClimb, "JailWall")
	marker(escape, "JailWallOut", Vector3.new(4, 1, 4), CFrame.new(c.X - s / 2 - 12, floor + 3, c.Z - s / 2 - 12), "JailWallOut")
	escape.Parent = folder
	marker(folder, "JailExit", Vector3.new(4, 1, 4), CFrame.new(c.X, floor + 3, c.Z - s / 2 - 12), "JailExit")
	folder.Parent = map
	task.wait()
end

-- Phase 4: Harborside, a 3 x 3 low-rise grid on the water with docks.
local function buildHarborside(map: Instance, sitesFolder: Instance, robberies: Instance)
	local d = City.Downtown
	local h = City.Harborside
	local harbor = Instance.new("Folder")
	harbor.Name = "Harborside"
	harbor.Parent = map
	local x0 = City.harborStreetX(0) - d.streetWidth / 2
	local x1 = City.harborStreetX(h.cols) + d.streetWidth / 2
	local z0 = City.harborStreetZ(0) - d.streetWidth / 2
	local z1 = City.harborStreetZ(h.rows) + d.streetWidth / 2
	part(harbor, "Asphalt", Vector3.new(x1 - x0, 1, z1 - z0), CFrame.new((x0 + x1) / 2, City.ROAD_TOP - 0.5, (z0 + z1) / 2), ASPHALT, Enum.Material.Asphalt)

	local siteAt: { [string]: { name: string, block: { number }, kind: string } } = {}
	for _, s in City.HARBORSIDE_SITES do
		siteAt[`{s.block[1]}_{s.block[2]}`] = s
	end
	local docks: { [string]: boolean } = {}
	for _, b in City.HARBORSIDE_DOCKS do
		docks[`{b[1]}_{b[2]}`] = true
	end
	local blocks = Instance.new("Folder")
	blocks.Name = "Blocks"
	blocks.Parent = harbor
	local containerColors = { Color3.fromRGB(180, 60, 40), Color3.fromRGB(40, 90, 160), Color3.fromRGB(60, 130, 70), Color3.fromRGB(200, 150, 40) }
	for c = 0, h.cols - 1 do
		for r = 0, h.rows - 1 do
			local center = City.harborBlockCenter(c, r)
			local block = Instance.new("Model")
			block.Name = `Block_{c}_{r}`
			blockPad(block, center)
			local site = siteAt[`{c}_{r}`]
			if site then
				block.Parent = harbor
				Sites.build(harbor, robberies, sitesFolder, blocks, site, center, "Harborside")
				continue
			elseif docks[`{c}_{r}`] then
				local rng = Random.new(7000 + c * 17 + r * 131)
				for row = 0, 3 do
					for col = 0, 4 do
						for k = 1, rng:NextInteger(1, 3) do
							part(block, "Container", Vector3.new(16, 8.5, 40), CFrame.new(center.X - 120 + col * 60, City.SIDEWALK_TOP + 4.25 + (k - 1) * 8.5, center.Z - 110 + row * 66), containerColors[rng:NextInteger(1, 4)], Enum.Material.Metal)
						end
					end
				end
				local crane = Color3.fromRGB(230, 180, 40)
				for _, sx in { -40, 40 } do
					part(block, "CraneLeg", Vector3.new(4, 80, 4), CFrame.new(center.X + sx, City.SIDEWALK_TOP + 40, center.Z + 140), crane, Enum.Material.Metal)
				end
				part(block, "CraneBeam", Vector3.new(6, 6, 120), CFrame.new(center.X, City.SIDEWALK_TOP + 83, center.Z + 120), crane, Enum.Material.Metal)
			else
				local rng = Random.new(6000 + c * 17 + r * 131)
				local w = (d.blockSize - 50) / 2
				for _, sx in { -1, 1 } do
					local height = rng:NextInteger(20, 40)
					part(block, "Warehouse", Vector3.new(w, height, d.blockSize - 60), CFrame.new(center.X + sx * (w / 2 + 15), City.SIDEWALK_TOP + height / 2, center.Z), Color3.fromHSV(0.55 + rng:NextNumber() * 0.1, 0.15, 0.55 + rng:NextNumber() * 0.25), Enum.Material.Metal)
				end
			end
			block.Parent = blocks
		end
		task.wait()
	end
	for _, w in City.WATER do
		local water = part(harbor, "Water", Vector3.new(w[3] - w[1], 0.2, w[4] - w[2]), CFrame.new((w[1] + w[3]) / 2, City.GROUND_TOP + 0.15, (w[2] + w[4]) / 2), Color3.fromRGB(40, 95, 140), Enum.Material.Glass)
		water.CanCollide = false
		water.Transparency = 0.15
	end
end

-- Phase 4 Downtown buildings. Each faces south (door on the -Z wall).
local function siteCenter(name: string): Vector3
	for _, s in City.SITES do
		if s.name == name then
			return City.blockCenter(s.block[1], s.block[2])
		end
	end
	error(`no site {name}`)
end

local function stepPart(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, step: string, index: number, material: Enum.Material?): Part
	local p = part(parent, name, size, cf, color, material or Enum.Material.SmoothPlastic)
	p:SetAttribute("Step", step)
	p:SetAttribute("Index", index)
	CollectionService:AddTag(p, "RobberyStep")
	return p
end

local function robberyModel(robberies: Instance, name: string, kind: string, label: string): Model
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("RobberyId", name)
	m:SetAttribute("Kind", kind)
	m:SetAttribute("Label", label)
	CollectionService:AddTag(m, "Robbery")
	m.Parent = robberies
	return m
end

local function frontSign(building: Instance, text: string, width: number, cf: CFrame, size: Vector3, color: Color3)
	sign(building, text, Vector3.new(width, 6, 1), cf * CFrame.new(0, size.Y + 3, -size.Z / 2) * CFrame.Angles(0, math.pi, 0), color)
end

local function buildBank(blocks: Instance, robberies: Instance)
	local c = siteCenter("FirstVeranoBank")
	local cf = CFrame.new(c.X, City.SIDEWALK_TOP, c.Z)
	local size = Vector3.new(120, 30, 90)
	local stone = Color3.fromRGB(205, 200, 185)
	local building = shell(blocks, "FirstVeranoBank", cf, size, stone, 16)
	frontSign(building, "FIRST VERANO BANK", 60, cf, size, Color3.fromRGB(30, 70, 120))
	-- Wall between the lobby and the vault, with the vault door in a 12-stud gap.
	local wallZ = 5
	local side = (size.X - 2 - 12) / 2
	for _, sx in { -1, 1 } do
		part(building, "VaultWall", Vector3.new(side, size.Y - 1, 2), cf * CFrame.new(sx * (6 + side / 2), (size.Y - 1) / 2, wallZ), stone, Enum.Material.Concrete)
	end
	part(building, "VaultLintel", Vector3.new(12, size.Y - 15, 2), cf * CFrame.new(0, 14 + (size.Y - 15) / 2, wallZ), stone, Enum.Material.Concrete)
	part(building, "Teller", Vector3.new(60, 4, 3), cf * CFrame.new(0, 2.4, -20), Color3.fromRGB(110, 80, 55), Enum.Material.Wood)
	local robbery = robberyModel(robberies, "FirstVeranoBank", "Bank", "FIRST VERANO BANK")
	part(robbery, "VaultDoor", Vector3.new(12, 14, 2), cf * CFrame.new(0, 7, wallZ), Color3.fromRGB(120, 125, 135), Enum.Material.DiamondPlate)
	stepPart(robbery, "Keypad", Vector3.new(1.5, 2, 0.5), cf * CFrame.new(9, 5, wallZ - 1.3), Color3.fromRGB(30, 30, 35), "keypad", 1)
	stepPart(robbery, "DrillMount", Vector3.new(2, 2, 1), cf * CFrame.new(0, 5, wallZ - 1.5), Color3.fromRGB(200, 160, 40), "drill", 2)
	local k = 0
	for row = 0, 3 do
		for col = 0, 4 do
			k += 1
			stepPart(robbery, "Cart", Vector3.new(4, 3, 3), cf * CFrame.new(-40 + col * 20, 2, 14 + row * 8), Color3.fromRGB(80, 160, 80), "cart", 2 + k)
		end
	end
	local volume = marker(robbery, "Volume", size + Vector3.new(0, 4, 0), cf * CFrame.new(0, size.Y / 2, 0), "RobberyVolume")
	volume.Transparency = 1
end

local function buildJewelers(blocks: Instance, robberies: Instance)
	local c = siteCenter("MarisolJewelers")
	local cf = CFrame.new(c.X, City.SIDEWALK_TOP, c.Z)
	local size = Vector3.new(90, 20, 70)
	local color = Color3.fromRGB(60, 45, 70)
	local building = shell(blocks, "MarisolJewelers", cf, size, color, 14)
	frontSign(building, "MARISOL JEWELERS", 44, cf, size, Color3.fromRGB(200, 170, 60))
	-- Back wall with an 8-stud door gap at x = 30, and the wall between the showroom
	-- and the back room (z = 10) with a doorway at the same x.
	local back = building:FindFirstChild("WallBack")
	if back then
		back:Destroy()
	end
	local doorX, doorW = 30, 8
	local bz = size.Z / 2 - 0.5
	local lw = doorX - doorW / 2 + size.X / 2
	local rw = size.X / 2 - (doorX + doorW / 2)
	part(building, "WallBackL", Vector3.new(lw, size.Y, 1), cf * CFrame.new(-size.X / 2 + lw / 2, size.Y / 2, bz), color, Enum.Material.Concrete)
	part(building, "WallBackR", Vector3.new(rw, size.Y, 1), cf * CFrame.new(size.X / 2 - rw / 2, size.Y / 2, bz), color, Enum.Material.Concrete)
	part(building, "BackLintel", Vector3.new(doorW, size.Y - 10, 1), cf * CFrame.new(doorX, 10 + (size.Y - 10) / 2, bz), color, Enum.Material.Concrete)
	local iz = 10
	local il = doorX - doorW / 2 + size.X / 2 - 1
	local ir = size.X / 2 - 1 - (doorX + doorW / 2)
	part(building, "BackRoomWall", Vector3.new(il, size.Y - 1, 1), cf * CFrame.new(-size.X / 2 + 1 + il / 2, (size.Y - 1) / 2, iz), color, Enum.Material.Concrete)
	part(building, "BackRoomWall", Vector3.new(ir, size.Y - 1, 1), cf * CFrame.new(doorX + doorW / 2 + ir / 2, (size.Y - 1) / 2, iz), color, Enum.Material.Concrete)
	part(building, "BackRoomLintel", Vector3.new(doorW, size.Y - 11, 1), cf * CFrame.new(doorX, 10 + (size.Y - 11) / 2, iz), color, Enum.Material.Concrete)

	local robbery = robberyModel(robberies, "MarisolJewelers", "Jewelry", "MARISOL JEWELERS")
	local glass = stepPart(robbery, "FrontGlass", Vector3.new(14, 10, 0.6), cf * CFrame.new(0, 5, -size.Z / 2 + 0.5), Color3.fromRGB(170, 210, 230), "glass", 1, Enum.Material.Glass)
	glass.Transparency = 0.5
	stepPart(robbery, "BackDoor", Vector3.new(doorW, 10, 1), cf * CFrame.new(doorX, 5, bz), Color3.fromRGB(90, 70, 50), "lockpick", 1, Enum.Material.Wood)
	for _, z in { -15, 0 } do
		for k = 0, 7 do
			local case = stepPart(robbery, "Case", Vector3.new(5, 3.5, 3), cf * CFrame.new(-35 + k * 10, 2.2, z), Color3.fromRGB(200, 230, 240), "case", 2, Enum.Material.Glass)
			case.Transparency = 0.3
		end
	end
	stepPart(robbery, "Safe", Vector3.new(4, 5, 4), cf * CFrame.new(-38, 3, 30), Color3.fromRGB(70, 70, 75), "safe", 3, Enum.Material.Metal)
	-- Laser grid: two crossed bars on a pivot in the back room, turned by RobberyService.
	local pivot = marker(robbery, "LaserPivot", Vector3.new(1, 1, 1), cf * CFrame.new(0, 2.5, 22.5), "LaserPivot")
	for k = 0, 1 do
		local bar = part(robbery, "LaserBar", Vector3.new(24, 0.3, 0.3), pivot.CFrame * CFrame.Angles(0, k * math.pi / 2, 0), Color3.fromRGB(255, 30, 30), Enum.Material.Neon)
		bar.CanCollide = false
		bar.CanQuery = false
		bar.CanTouch = false
		bar:SetAttribute("Offset", k * 90)
	end
	local volume = marker(robbery, "Volume", size + Vector3.new(0, 4, 0), cf * CFrame.new(0, size.Y / 2, 0), "RobberyVolume")
	volume.Transparency = 1
end

local DEALER_CARS = { "BrandtArlo", "HaldenHauler", "HaldenBrawler", "BrandtKestrel" }

local function buildDealership(blocks: Instance)
	local c = siteCenter("CarDealership")
	local cf = CFrame.new(c.X, City.SIDEWALK_TOP, c.Z)
	local size = Vector3.new(140, 24, 80)
	local building = shell(blocks, "CarDealership", cf, size, Color3.fromRGB(225, 228, 232), 40)
	frontSign(building, "BAYVIEW MOTORS", 50, cf, size, Color3.fromRGB(40, 90, 160))
	part(building, "ShowroomFloor", Vector3.new(size.X - 2, 0.2, size.Z - 2), cf * CFrame.new(0, 0.5, 0), Color3.fromRGB(240, 240, 245), Enum.Material.Marble)
	for k, id in DEALER_CARS do
		local spec = (Vehicles :: any)[id]
		local x = -51 + (k - 1) * 34
		part(building, "Pad", Vector3.new(24, 0.6, 28), cf * CFrame.new(x, 0.9, 8), Color3.fromRGB(60, 60, 65), Enum.Material.SmoothPlastic)
		part(building, `Display_{id}`, spec.size, cf * CFrame.new(x, 1.2 + spec.size.Y / 2, 8) * CFrame.Angles(0, math.rad(25), 0), spec.color, Enum.Material.SmoothPlastic)
		sign(building, `{spec.displayName}  ${spec.price}`, Vector3.new(22, 3, 0.5), cf * CFrame.new(x, 14, -8) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(30, 30, 35))
	end
	local counter = part(building, "DealerCounter", Vector3.new(6, 4, 3), cf * CFrame.new(0, 2.5, 32), Color3.fromRGB(40, 90, 160), Enum.Material.SmoothPlastic)
	CollectionService:AddTag(counter, "DealerCounter")
end

local function buildPD(blocks: Instance, map: Instance)
	local d = City.Downtown
	local c = siteCenter("VeranoPD")
	local cf = CFrame.new(c.X, City.SIDEWALK_TOP, c.Z)
	local size = Vector3.new(100, 24, 70)
	local building = shell(blocks, "VeranoPD", cf, size, Color3.fromRGB(70, 90, 130), 16)
	frontSign(building, "VERANO PD", 36, cf, size, Color3.fromRGB(30, 60, 140))
	part(building, "FrontDesk", Vector3.new(30, 4, 4), cf * CFrame.new(0, 2.4, 10), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
	local desk = part(building, "DutyDesk", Vector3.new(4, 1, 2), cf * CFrame.new(0, 4.9, 10), Color3.fromRGB(40, 90, 200), Enum.Material.SmoothPlastic)
	CollectionService:AddTag(desk, "PoliceStation")
	marker(building, "PoliceSpawn", Vector3.new(4, 1, 4), cf * CFrame.new(0, 3, -10), "PoliceSpawn")
	-- Cruisers spawn in the westbound outer lane of the street south of the station.
	local zs = c.Z - City.pitch() / 2 + d.laneWidth * 1.5
	local at = Vector3.new(c.X, City.ROAD_TOP + 3, zs)
	marker(map, "CruiserSpawn", Vector3.new(4, 1, 4), CFrame.lookAt(at, at - Vector3.new(10, 0, 0)), "CruiserSpawn")
end

local function buildHeroes(map: Instance, robberies: Instance)
	local downtown = map:FindFirstChild("Downtown") :: Instance
	local blocks = downtown:FindFirstChild("Blocks") :: Instance
	buildBank(blocks, robberies)
	buildJewelers(blocks, robberies)
	buildDealership(blocks)
	buildPD(blocks, map)
	task.wait()
end

local function buildGraph(map: Instance, name: string, tag: string, nodes: { NodeRec }, persistent: boolean)
	local holder: Instance
	if persistent then
		local model = Instance.new("Model")
		model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		holder = model
	else
		holder = Instance.new("Folder")
	end
	holder.Name = name
	holder.Parent = map
	local chunks = Chunker.new(holder, "Nodes", 400)
	for _, rec in nodes do
		nodePart(chunks:folder(), rec, tag)
	end
	chunks:flush()
end

-- Traffic and walk signals, one Model per intersection. The server sets the model's
-- Phase attribute; TrafficLightController colors the lamps on each client.
local function buildIntersections(map: Instance, walk: { NodeRec })
	local d = City.Downtown
	local ints = City.network()
	local folder = Instance.new("Folder")
	folder.Name = "Intersections"
	folder.Parent = map

	local crossings: { [string]: { { Vector3 } } } = {}
	local byId: { [number]: NodeRec } = {}
	for _, rec in walk do
		byId[rec.id] = rec
	end
	for _, rec in walk do
		if rec.kind ~= "corner" then
			continue
		end
		for _, id in rec.links do
			local other = byId[id]
			if other.kind == "corner" and other.intersection == rec.intersection and other.id > rec.id then
				crossings[rec.intersection] = crossings[rec.intersection] or {}
				table.insert(crossings[rec.intersection], { rec.pos, other.pos })
			end
		end
	end

	local order: { string } = {}
	for id in ints do
		table.insert(order, id)
	end
	table.sort(order)
	for n, id in order do
		local int = ints[id]
		local model = Instance.new("Model")
		model.Name = id
		model:SetAttribute("Id", id)
		model:SetAttribute("Offset", ((math.round(int.x / City.pitch()) + math.round(int.z / City.pitch())) * 4) % 50)
		model:SetAttribute("Phase", "AR")
		model:SetAttribute("District", int.district)
		CollectionService:AddTag(model, "Intersection")
		local c = center(int, City.SIDEWALK_TOP)

		for dir = 0, 3 do
			if int.nb[(dir + 2) % 4] == nil then
				continue -- no approach from this side
			end
			local h = City.heading(dir)
			local right = City.heading(City.rightOf(dir))
			local base = c + h * 30 + right * 30 -- far-right corner, facing the driver
			local signal = Instance.new("Model")
			signal.Name = `Signal_{City.axisOf(dir)}_{dir}`
			signal:SetAttribute("Axis", City.axisOf(dir))
			CollectionService:AddTag(signal, "TrafficSignal")
			part(signal, "Pole", Vector3.new(0.8, 16, 0.8), CFrame.new(base + Vector3.new(0, 8, 0)), Color3.fromRGB(60, 60, 65), Enum.Material.Metal)
			local headCf = CFrame.lookAt(base + Vector3.new(0, 14, 0), base + Vector3.new(0, 14, 0) - h)
			part(signal, "Head", Vector3.new(1.8, 5.2, 1.2), headCf, Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic)
			for k, lamp in { "Red", "Yellow", "Green" } do
				local l = part(signal, lamp, Vector3.new(1.2, 1.2, 0.3), headCf * CFrame.new(0, 1.6 * (2 - k), -0.65), Color3.fromRGB(40, 40, 40), Enum.Material.SmoothPlastic)
				l.Shape = Enum.PartType.Cylinder
				l.Size = Vector3.new(0.3, 1.2, 1.2)
				l.CFrame = headCf * CFrame.new(0, 1.6 * (2 - k), -0.65) * CFrame.Angles(0, math.rad(90), 0)
				l.CanCollide = false
				l.CanQuery = false
			end
			signal.Parent = model
		end

		for _, pair in crossings[id] or {} do
			local a, b = pair[1], pair[2]
			-- No crosswalk over a closed street: it is a promenade there.
			local lx, lz = (a.X + b.X) / 2 - int.x, (a.Z + b.Z) / 2 - int.z
			local leg = if math.abs(lx) > math.abs(lz) then (if lx > 0 then 0 else 2) else (if lz > 0 then 1 else 3)
			if int.nb[leg] == nil then
				continue
			end
			local along = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local crosses = if math.abs(along.X) > math.abs(along.Z) then "NS" else "EW"
			local mid = Vector3.new((a.X + b.X) / 2, City.ROAD_TOP + 0.03, (a.Z + b.Z) / 2)
			marking(model, Vector3.new(d.crosswalkWidth, 0.05, d.streetWidth), CFrame.lookAt(mid, mid + along.Unit), WHITE).Transparency = 0.25
			for _, p in { a, b } do
				local walkSignal = part(model, "WalkSignal", Vector3.new(1, 1.4, 1), CFrame.new(p + Vector3.new(0, 8, 0)), Color3.fromRGB(230, 120, 30), Enum.Material.Neon)
				walkSignal.CanCollide = false
				walkSignal:SetAttribute("Crosses", crosses)
				CollectionService:AddTag(walkSignal, "WalkSignal")
			end
		end
		model.Parent = folder
		if n % 8 == 0 then
			task.wait()
		end
	end
end

local function buildSites(map: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Sites"
	for _, site in City.SITES do
		local c = City.blockCenter(site.block[1], site.block[2])
		local m = part(folder, site.name, Vector3.new(4, 4, 4), CFrame.new(c.X, City.SIDEWALK_TOP + 2, c.Z), Color3.fromRGB(255, 0, 255), Enum.Material.Neon)
		m.Transparency = 0.6
		m.CanCollide = false
		m.CanQuery = false
		m:SetAttribute("Site", site.name)
		CollectionService:AddTag(m, "Site")
	end
	-- Respawn point outside St. Ines Medical Center: the north sidewalk of its block.
	local d = City.Downtown
	local ring = d.blockSize / 2 + d.sidewalk / 2
	for _, site in City.SITES do
		if site.name == "StInesMedical" then
			local c = City.blockCenter(site.block[1], site.block[2])
			local spot = marker(folder, "HospitalSpawn", Vector3.new(4, 1, 4), CFrame.new(c.X, City.SIDEWALK_TOP + 3, c.Z + ring), "HospitalSpawn")
			spot:SetAttribute("Site", "HospitalSpawn")
		end
	end
	folder.Parent = map
	return folder
end

function GenerateGraybox.build(): { [string]: number }
	local old = Workspace:FindFirstChild("Map")
	if old then
		old:Destroy()
	end
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = Workspace

	buildGround(map)
	buildDowntown(map)
	local sites = buildSites(map)
	local robberies = Instance.new("Folder")
	robberies.Name = "Robberies"
	robberies.Parent = map
	buildEastside(map, sites, robberies)
	buildHarborside(map, sites, robberies)
	buildHeroes(map, robberies)
	buildConnectors(map)
	buildMarkings(map)
	buildLockup(map)
	local road = GenerateGraybox.roadNodes()
	local walk = GenerateGraybox.walkNodes()
	buildGraph(map, "RoadGraph", "RoadNode", road, true)
	buildGraph(map, "WalkGraph", "WalkNode", walk, false)
	buildIntersections(map, walk)

	-- New players spawn on the south sidewalk of Eastside block (1, 2), by the bus stop.
	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		local d = City.Downtown
		local c = City.eastsideBlockCenter(1, 2)
		local ring = d.blockSize / 2 + d.sidewalk / 2
		spawn.CFrame = CFrame.new(c.X, City.SIDEWALK_TOP + spawn.Size.Y / 2, c.Z - ring)
		local np = marker(sites, "NewPlayerSpawn", Vector3.new(4, 1, 4), spawn.CFrame, "Site")
		np:SetAttribute("Site", "NewPlayerSpawn")
	end

	-- The Phase 1 test track, rebuilt south of Downtown.
	local track = require(ServerStorage.Tools.BuildTestTrack:Clone()) :: any
	track.build()

	local count = 0
	for _, inst in map:GetDescendants() do
		if inst:IsA("BasePart") then
			count += 1
		end
	end
	return { parts = count, roadNodes = #road, walkNodes = #walk }
end

-- For BendCity: only the streets (markings, signals, graphs), on the straight plan.
function GenerateGraybox.buildStreets(map: Instance)
	buildMarkings(map)
	local walk = GenerateGraybox.walkNodes()
	buildGraph(map, "RoadGraph", "RoadNode", GenerateGraybox.roadNodes(), true)
	buildGraph(map, "WalkGraph", "WalkNode", walk, false)
	buildIntersections(map, walk)
end

return GenerateGraybox
