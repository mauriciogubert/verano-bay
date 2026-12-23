--!strict
-- Studio tool: bends the straight city plan into curved streets with City.warp and turns the City.CLOSED streets into
-- promenades. Run once, after GenerateGraybox + DressCity, from the Edit command bar, then save the place:
--   require(game.ServerStorage.Tools.BendCity).build()
-- Roads, pavements, markings, signals and both graphs are rebuilt through the warp. Buildings are never distorted:
-- everything belonging to one building moves and turns with that building. Map attribute "Bent" stops a second run.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)

local BendCity = {}

local ASPHALT = Color3.fromRGB(48, 48, 52)
local CONCRETE = Color3.fromRGB(165, 165, 160)
local PAVING = Color3.fromRGB(190, 180, 165)
local APRON = Color3.fromRGB(70, 70, 74)
local BLOCK_HALF = City.Downtown.blockSize / 2
local PAD_HALF = BLOCK_HALF + City.Downtown.sidewalk

-- Where a rigid thing whose reference point is (x, z) goes: old CFrame -> new CFrame.
local function mover(x: number, z: number): (CFrame) -> CFrame
	local nx, nz = City.warp(x, z)
	local move = CFrame.new(nx, 0, nz) * CFrame.Angles(0, City.warpYaw(x, z), 0) * CFrame.new(-x, 0, -z)
	return function(cf: CFrame): CFrame
		return move * cf
	end
end

local function wedge(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.Size = size
	w.CFrame = cf
	w.Color = color
	w.Material = material
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.CastShadow = false
	w.Parent = parent
end

-- A flat triangle (all corners at the same height) as two wedges lying on their sides; `top` is the upper face.
local function triangle(parent: Instance, name: string, a: Vector3, b: Vector3, c: Vector3, top: number, thick: number, color: Color3, material: Enum.Material)
	local ab, ac, bc = b - a, c - a, c - b
	if ab:Dot(ab) > ac:Dot(ac) and ab:Dot(ab) > bc:Dot(bc) then
		c, a = a, c
	elseif ac:Dot(ac) > bc:Dot(bc) and ac:Dot(ac) > ab:Dot(ab) then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cross = ac:Cross(ab)
	if cross.Magnitude < 1e-3 then
		return
	end
	local right = cross.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local y = Vector3.new(0, top - thick / 2 - a.Y, 0)
	wedge(parent, name, Vector3.new(thick, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2 + y, right, up, back), color, material)
	wedge(parent, name, Vector3.new(thick, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2 + y, -right, up, -back), color, material)
end

-- The plan rectangle x0..x1, z0..z1 as bent ground, cut into nx by nz cells.
local function sheet(parent: Instance, name: string, x0: number, z0: number, x1: number, z1: number, nx: number, nz: number, top: number, thick: number, color: Color3, material: Enum.Material)
	local function at(i: number, j: number): Vector3
		local x, z = City.warp(x0 + (x1 - x0) * i / nx, z0 + (z1 - z0) * j / nz)
		return Vector3.new(x, 0, z)
	end
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local a, b, c, d = at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)
			triangle(parent, name, a, b, c, top, thick, color, material)
			triangle(parent, name, a, c, d, top, thick, color, material)
		end
	end
end

type Anchor = { x: number, z: number, hx: number, hz: number }

-- Moves every part under `root` with the nearest building it touches, or by itself (street furniture).
local function moveParts(root: Instance, buildings: { Anchor }, whole: Anchor?)
	local cache: { [Anchor]: (CFrame) -> CFrame } = {}
	local parts: { BasePart } = {}
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
		end
	end
	if root:IsA("BasePart") then
		table.insert(parts, root)
	end
	local list: { BasePart }, frames: { CFrame } = {}, {}
	for _, p in parts do
		local pos = p.Position
		local owner: Anchor? = nil
		if whole and math.abs(pos.X - whole.x) <= whole.hx and math.abs(pos.Z - whole.z) <= whole.hz then
			owner = whole
		else
			local best = 9
			for _, b in buildings do
				local gap = math.max(math.abs(pos.X - b.x) - b.hx, math.abs(pos.Z - b.z) - b.hz)
				if gap < best then
					best, owner = gap, b
				end
			end
		end
		local f: (CFrame) -> CFrame
		if owner then
			f = cache[owner] or mover(owner.x, owner.z)
			cache[owner] = f
		else
			f = mover(pos.X, pos.Z)
		end
		table.insert(list, p)
		table.insert(frames, f(p.CFrame))
	end
	Workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireAllEvents)
end

local function blockAnchor(c: Vector3): Anchor
	return { x = c.X, z = c.Z, hx = BLOCK_HALF, hz = BLOCK_HALF }
end

-- Every block centre of the two bent districts.
local function centers(): { Vector3 }
	local list = {}
	for bx = 0, City.Downtown.blocks - 1 do
		for bz = 0, City.Downtown.blocks - 1 do
			table.insert(list, City.blockCenter(bx, bz))
		end
	end
	for c = 0, City.Eastside.cols - 1 do
		for r = 0, City.Eastside.rows - 1 do
			table.insert(list, City.eastsideBlockCenter(c, r))
		end
	end
	return list
end

local function nearestCenter(list: { Vector3 }, p: Vector3): Vector3?
	for _, c in list do
		if math.abs(p.X - c.X) <= PAD_HALF and math.abs(p.Z - c.Z) <= PAD_HALF then
			return c
		end
	end
	return nil
end

local function bendBlock(block: Model)
	local pad = block:FindFirstChild("Sidewalk") :: BasePart
	local c = pad.Position
	local buildings: { Anchor } = {}
	for _, b in block:GetChildren() do
		if b.Name == "Building" and b:IsA("BasePart") then
			table.insert(buildings, { x = b.Position.X, z = b.Position.Z, hx = b.Size.X / 2, hz = b.Size.Z / 2 })
		end
	end
	local floor = block:FindFirstChild("PlazaFloor") :: BasePart?
	pad:Destroy()
	if floor then
		floor:Destroy()
	end
	moveParts(block, buildings, if #buildings == 0 then blockAnchor(c) else nil)
	local ground = Instance.new("Model")
	ground.Name = "Pavement"
	local thick = City.SIDEWALK_TOP - City.ROAD_TOP
	sheet(ground, "Sidewalk", c.X - PAD_HALF, c.Z - PAD_HALF, c.X + PAD_HALF, c.Z + PAD_HALF, 4, 4, City.SIDEWALK_TOP, thick, CONCRETE, Enum.Material.Concrete)
	if floor then
		sheet(ground, "PlazaFloor", c.X - BLOCK_HALF, c.Z - BLOCK_HALF, c.X + BLOCK_HALF, c.Z + BLOCK_HALF, 4, 4, City.SIDEWALK_TOP + 0.2, 0.2, PAVING, Enum.Material.Pavement)
	end
	ground.Parent = block
end

-- A closed street between two intersections: paving level with the pavements, lawns, trees, benches and bollards.
local function promenade(parent: Instance, ax: number, az: number, bx: number, bz: number)
	local model = Instance.new("Model")
	model.Name = "Promenade"
	local alongX = math.abs(bx - ax) > math.abs(bz - az)
	local w = City.Downtown.streetWidth / 2
	local cx, cz = (ax + bx) / 2, (az + bz) / 2
	local half = City.pitch() / 2 - w
	-- u runs along the street, v across it.
	local function plan(u: number, v: number): (number, number)
		if alongX then
			return cx + u, cz + v
		end
		return cx + v, cz + u
	end
	local function area(name: string, u0: number, v0: number, u1: number, v1: number, n: number, top: number, thick: number, color: Color3, material: Enum.Material)
		local x0, z0 = plan(u0, v0)
		local x1, z1 = plan(u1, v1)
		sheet(model, name, x0, z0, x1, z1, if alongX then n else 1, if alongX then 1 else n, top, thick, color, material)
	end
	local function piece(name: string, size: Vector3, u: number, v: number, y: number, color: Color3, material: Enum.Material, turn: number?): Part
		local x, z = plan(u, v)
		local wx, wz = City.warp(x, z)
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = CFrame.new(wx, y, wz) * CFrame.Angles(0, City.warpYaw(x, z) + (if alongX then 0 else math.pi / 2) + (turn or 0), 0)
		p.Color = color
		p.Material = material
		p.Parent = model
		return p
	end
	local floorY = City.SIDEWALK_TOP
	area("Paving", -half, -w, half, w, 4, floorY, floorY - City.ROAD_TOP, PAVING, Enum.Material.Pavement)
	local rng = Random.new(math.round(ax * 7 + az * 3))
	for _, side in { -1, 1 } do
		for k = -1, 1 do
			local u = k * 100
			area("Lawn", u - 36, side * 14 - 6, u + 36, side * 14 + 6, 1, floorY + 0.6, 0.6, Color3.fromRGB(84, 124, 62), Enum.Material.Grass)
			for _, du in { -22, 0, 22 } do
				local tall = rng:NextNumber(11, 16)
				piece("Trunk", Vector3.new(1.3, tall, 1.3), u + du, side * 14, floorY + tall / 2, Color3.fromRGB(94, 70, 50), Enum.Material.Wood)
				for _, crown in { { 0, 0, 11 }, { 3, 2, 8 }, { -3, -2, 8 } } do
					local ball = piece("Crown", Vector3.one * crown[3], u + du + crown[1], side * 14 + crown[2], floorY + tall + 2 + rng:NextNumber(-1, 1), Color3.fromRGB(62 + rng:NextInteger(0, 24), 108 + rng:NextInteger(0, 22), 52), Enum.Material.Grass)
					ball.Shape = Enum.PartType.Ball
					ball.CanCollide = false
				end
			end
		end
		for _, u in { -50, 50 } do
			piece("BenchSeat", Vector3.new(9, 0.5, 2.2), u, side * 10, floorY + 1.6, Color3.fromRGB(126, 88, 56), Enum.Material.WoodPlanks)
			piece("BenchBack", Vector3.new(9, 1.8, 0.4), u, side * 11.2, floorY + 2.7, Color3.fromRGB(126, 88, 56), Enum.Material.WoodPlanks)
			piece("BenchBase", Vector3.new(7, 1.4, 1.4), u, side * 10, floorY + 0.7, Color3.fromRGB(60, 62, 66), Enum.Material.Metal)
		end
	end
	for _, u in { -half + 2, half - 2 } do
		for v = -20, 20, 8 do
			piece("Bollard", Vector3.new(1, 3.4, 1), u, v, floorY + 1.7, Color3.fromRGB(44, 46, 50), Enum.Material.Metal)
		end
	end
	model.Parent = parent
end

local function clearNamed(parent: Instance, names: { string })
	for _, name in names do
		local c = parent:FindFirstChild(name)
		if c then
			c:Destroy()
		end
	end
end

function BendCity.build(): { [string]: number }
	local map = Workspace:FindFirstChild("Map") :: any
	assert(map:GetAttribute("Bent") ~= true, "the city is already bent")
	map:SetAttribute("Bent", true)
	local half = City.halfExtent()
	local list = centers()

	-- Ground: bent asphalt under each district. Harborside keeps its own.
	map.Downtown.Asphalt:ClearAllChildren()
	sheet(map.Downtown.Asphalt, "Asphalt", -half, -half, half, half, 20, 20, City.ROAD_TOP, 1, ASPHALT, Enum.Material.Asphalt)
	task.wait()
	local w = City.Downtown.streetWidth / 2
	local ex0, ex1 = City.eastsideStreetX(0) - w, City.eastsideStreetX(City.Eastside.cols) + w
	local ez0, ez1 = City.eastsideStreetZ(0) - w, City.eastsideStreetZ(City.Eastside.rows) + w
	map.Eastside.Asphalt:Destroy()
	local eastAsphalt = Instance.new("Folder")
	eastAsphalt.Name = "Asphalt"
	sheet(eastAsphalt, "Asphalt", ex0, ez0, ex1, ez1, 14, 14, City.ROAD_TOP, 1, ASPHALT, Enum.Material.Asphalt)
	eastAsphalt.Parent = map.Eastside
	task.wait()

	-- Blocks, then the separate shop and hero buildings (each stands on its block's centre).
	local blocks = 0
	for _, folder in { map.Downtown.Blocks, map.Eastside.Blocks, map.Eastside } do
		for _, b in folder:GetChildren() do
			if b:IsA("Model") and b:FindFirstChild("Sidewalk") then
				bendBlock(b)
				blocks += 1
				task.wait()
			elseif b.Name == "Apron" then
				local p, s = b.Position, b.Size / 2
				b:Destroy()
				sheet(folder, "Apron", p.X - s.X, p.Z - s.Z, p.X + s.X, p.Z + s.Z, 4, 4, City.SIDEWALK_TOP + 0.2, 0.2, APRON, Enum.Material.Asphalt)
			elseif not b:IsA("Folder") and not b:IsA("WedgePart") then
				local at = b:FindFirstChildWhichIsA("BasePart", true) or b
				local c = nearestCenter(list, (at :: BasePart).Position)
				moveParts(b, {}, if c then blockAnchor(c) else nil)
			end
		end
	end
	for _, folder in { map.Sites, map.Robberies } do
		for _, m in folder:GetChildren() do
			local at = if m:IsA("BasePart") then m else m:FindFirstChildWhichIsA("BasePart", true)
			local c = nearestCenter(list, (at :: BasePart).Position)
			if c then
				moveParts(m, {}, blockAnchor(c))
			end
		end
	end
	moveParts(map.CruiserSpawn, {}, nil)
	local lock = City.LOCKUP_CENTER
	moveParts(map.Lockup, {}, { x = lock.X, z = lock.Z, hx = 400, hz = 400 })
	local spawn = Workspace:FindFirstChildOfClass("SpawnLocation")
	if spawn then
		moveParts(spawn, {}, nil)
	end

	-- Connector roads.
	local con = map.Connectors
	for _, p in con:GetChildren() do
		if p.Name == "Sign" then
			moveParts(p, {}, nil)
			continue
		end
		local pos, s = p.Position, p.Size
		local walk = p.Name == "Sidewalk"
		local road = p:GetAttribute("Road")
		local name = p.Name
		p:Destroy()
		local strip = Instance.new("Model")
		strip.Name = name
		if road then
			strip:SetAttribute("Road", road)
		end
		sheet(strip, name, pos.X - s.X / 2, pos.Z - s.Z / 2, pos.X + s.X / 2, pos.Z + s.Z / 2, 12, 1, pos.Y + s.Y / 2, s.Y, if walk then CONCRETE else ASPHALT, if walk then Enum.Material.Concrete else Enum.Material.Asphalt)
		strip.Parent = con
	end
	task.wait()

	-- Streets again on the straight plan (now without the closed ones), then through the warp.
	clearNamed(map, { "Markings", "RoadGraph", "WalkGraph", "Intersections" })
	local streets = (require :: any)(ServerStorage.Tools.GenerateGraybox:Clone())
	streets.buildStreets(map)
	task.wait()
	for _, name in { "RoadGraph", "WalkGraph" } do
		for _, p in map[name]:GetDescendants() do
			if p:IsA("BasePart") then
				p.Position = City.warpPoint(p.Position)
			end
		end
		task.wait()
	end
	local ints, segs = City.network()
	for _, m in map.Intersections:GetChildren() do
		local it = ints[m.Name]
		moveParts(m, {}, { x = it.x, z = it.z, hx = 60, hz = 60 })
	end
	task.wait()
	-- Long lane lines become short pieces that follow the curve.
	for _, chunk in map.Markings:GetChildren() do
		for _, m in chunk:GetChildren() do
			local long = m.Size.Z
			if long < 60 then
				moveParts(m, {}, nil)
				continue
			end
			local n = math.ceil(long / 40)
			local from = m.CFrame * CFrame.new(0, 0, long / 2)
			for k = 1, n do
				local a = City.warpPoint((from * CFrame.new(0, 0, -long * (k - 1) / n)).Position)
				local b = City.warpPoint((from * CFrame.new(0, 0, -long * k / n)).Position)
				local piece = m:Clone()
				piece.Size = Vector3.new(m.Size.X, m.Size.Y, (b - a).Magnitude + 0.1)
				piece.CFrame = CFrame.lookAt((a + b) / 2, b)
				piece.Parent = chunk
			end
			m:Destroy()
		end
		task.wait()
	end

	-- Closed streets.
	local folder = Instance.new("Folder")
	folder.Name = "Promenades"
	folder.Parent = map
	local closed = 0
	for pair in City.CLOSED do
		local ids = string.split(pair, ">")
		local a, b = ints[ids[1]], ints[ids[2]]
		promenade(folder, a.x, a.z, b.x, b.z)
		closed += 1
		task.wait()
	end
	return { blocks = blocks, closed = closed, segments = #segs }
end

return BendCity
