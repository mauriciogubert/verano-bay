--!strict
-- Studio tool: fills what the city generator leaves bare. Each function replaces only its own earlier output.
--   plazas()   open paved ground gets round lawns, trees, fountains, kiosks and seating, packed like pebbles (no grid)
--   roofs()    flat roofs get plant, tanks, vents, dishes and sun decks
--   roadside() homes, motels, stores, fuel stops and yards along the open roads, facing the road
-- Everything is placed by looking at the live map (rays and box checks), so it never stands in a road or a doorway.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent and script.Parent:FindFirstChild("HeistKit") or game.ServerStorage.Tools.HeistKit) :: any
local C = Kit.C
local M = Enum.Material

local DressLots = {}

local down = RaycastParams.new()
local clearParams = OverlapParams.new()
clearParams.FilterType = Enum.RaycastFilterType.Exclude
clearParams.FilterDescendantsInstances = { Workspace.Terrain }

local function home(name: string): Folder
	local map = Workspace:FindFirstChild("Map") :: any
	local old = map:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = map
	return folder
end

local function rayDown(x: number, z: number, from: number, to: number): RaycastResult?
	return Workspace:Raycast(Vector3.new(x, from, z), Vector3.new(0, to - from, 0), down)
end

local function boxClear(cf: CFrame, size: Vector3): boolean
	return #Workspace:GetPartBoundsInBox(cf, size, clearParams) == 0
end

-- Things players use (spawns, shops, prompts, traffic nodes): dressing keeps this far away.
local IGNORED = { NightNeon = true, NightLight = true, NightWindow = true, NightSearchlight = true, WalkNode = true, RoadNode = true, GuardPost = true }
local function busySpots(): { Vector3 }
	local spots = {}
	for _, tag in CollectionService:GetAllTags() do
		if IGNORED[tag] then
			continue
		end
		for _, d in CollectionService:GetTagged(tag) do
			if d:IsA("BasePart") and d:IsDescendantOf(Workspace) and d.Size.Magnitude < 60 then
				table.insert(spots, d.Position)
			end
		end
	end
	return spots
end

local function farFrom(spots: { Vector3 }, x: number, z: number, gap: number): boolean
	for _, s in spots do
		local dx, dz = s.X - x, s.Z - z
		if dx * dx + dz * dz < gap * gap then
			return false
		end
	end
	return true
end

-- Plazas ------------------------------------------------------------------------------------------

local PAVED = { Sidewalk = true, Paving = true, Plaza = true, Pavement = true, Apron = true, Lawn = true }

local function lawn(s: any, r: number, rng: Random)
	s:post("LawnKerb", r, 0.7, 0, 0, 0, C.CONCRETE, M.Concrete)
	s:post("Lawn", r - 0.6, 0.9, 0, 0, 0, C.LEAF:Lerp(Color3.fromRGB(112, 142, 76), rng:NextNumber()), M.Grass)
	local trees = if r > 11 then rng:NextInteger(3, 5) else rng:NextInteger(1, 2)
	for k = 1, trees do
		local a = (k + rng:NextNumber() * 0.5) / trees * math.pi * 2
		local d = if trees == 1 then 0 else r * rng:NextNumber(0.35, 0.62)
		if rng:NextNumber() < 0.3 then
			s:palm(math.cos(a) * d, 0.8, math.sin(a) * d, rng:NextNumber(18, 27))
		else
			s:tree(math.cos(a) * d, 0.8, math.sin(a) * d, rng:NextNumber(13, 21))
		end
	end
	for _ = 1, rng:NextInteger(2, 4) do
		local a, d = rng:NextNumber() * math.pi * 2, r * rng:NextNumber(0.3, 0.8)
		local w = rng:NextNumber(2, 4)
		s:box("Shrub", w, w * 0.7, w, math.cos(a) * d, 0.7, math.sin(a) * d, C.LEAF:Lerp(Color3.fromRGB(150, 90, 110), if rng:NextNumber() < 0.3 then 0.6 else 0), M.Grass, { solid = false, shape = Enum.PartType.Ball })
	end
	for k = 0, 1 do
		local a = rng:NextNumber() * math.pi * 2 + k * math.pi
		local x, z = math.cos(a) * (r + 2.4), math.sin(a) * (r + 2.4)
		s:bench(x, 0, z, math.deg(math.atan2(-x, -z)) + 0)
	end
end

local function fountain(s: any, r: number)
	local WATER = Color3.fromRGB(70, 150, 170)
	s:post("BasinWall", r, 2, 0, 0, 0, C.CREAM, M.Limestone)
	s:post("Basin", r - 0.8, 0.3, 0, 1.75, 0, WATER, M.Glass, { solid = false, clear = 0.15 })
	s:post("BasinTier", r * 0.42, 4.4, 0, 0, 0, C.CREAM, M.Limestone)
	s:post("TierWater", r * 0.42 - 0.5, 0.3, 0, 4.2, 0, WATER, M.Glass, { solid = false, clear = 0.15 })
	s:post("BasinStem", 0.9, 9, 0, 0, 0, C.BRASS, M.Metal)
	local jet = s:box("Jet", 0.6, 0.6, 0.6, 0, 9, 0, C.WHITE, M.Metal, { solid = false })
	local e = Instance.new("ParticleEmitter")
	e.Rate, e.Lifetime, e.Speed = 30, NumberRange.new(1, 1.4), NumberRange.new(12, 16)
	e.Acceleration = Vector3.new(0, -34, 0)
	e.SpreadAngle = Vector2.new(24, 24)
	e.Size = NumberSequence.new(0.6, 1.5)
	e.Transparency = NumberSequence.new(0.5, 1)
	e.Color = ColorSequence.new(Color3.fromRGB(214, 236, 244))
	e.Parent = jet
	for k = 0, 5 do
		local a = k / 6 * math.pi * 2
		local x, z = math.cos(a) * (r + 5), math.sin(a) * (r + 5)
		s:bench(x, 0, z, math.deg(math.atan2(-x, -z)))
	end
end

local KIOSKS = { { "CAFE LUMA", C.TEAL }, { "PRENSA", C.RUST }, { "HELADOS PICO", Color3.fromRGB(196, 96, 120) }, { "MANGO CART", Color3.fromRGB(214, 142, 48) } }
local function kiosk(s: any, rng: Random)
	local k = KIOSKS[rng:NextInteger(1, #KIOSKS)]
	s:box("KioskBase", 9, 3.6, 7, 0, 0, 0, C.CREAM, M.Concrete)
	s:box("KioskCounter", 9.6, 0.3, 8, 0, 3.6, 0, C.WALNUT, M.Wood)
	s:box("KioskBack", 9, 5, 1, 0, 3.9, 3, k[2], M.WoodPlanks)
	for _, x in { -4.2, 4.2 } do
		s:box("KioskPost", 0.4, 5, 0.4, x, 3.9, -3.2, C.CHARCOAL, M.Metal)
	end
	s:box("KioskAwning", 11.4, 0.5, 10, 0, 8.9, 0, k[2], M.Fabric)
	s:sign(k[1] :: string, 8, 1.6, 0, 7.2, -3.6, C.WHITE, k[2] :: Color3)
	for _, p in { { -10, -5 }, { 9, -8 } } do
		s:post("TableTop", 1.8, 0.25, p[1], 2.6, p[2], C.WHITE, M.Marble)
		s:post("TableStem", 0.2, 2.6, p[1], 0, p[2], C.CHARCOAL, M.Metal)
		s:post("ParasolPole", 0.15, 8, p[1], 2.6, p[2], C.WHITE, M.Metal)
		s:post("Parasol", 4, 0.5, p[1], 9, p[2], k[2], M.Fabric, { solid = false })
		for side = -1, 1, 2 do
			s:box("Chair", 1.6, 1.6, 1.6, p[1] + side * 3, 0, p[2], C.WALNUT, M.Wood)
		end
	end
end

local function sculpture(s: any, rng: Random)
	s:post("PlinthWide", 8, 0.8, 0, 0, 0, C.CONCRETE, M.Concrete)
	s:post("Plinth", 4, 3, 0, 0.8, 0, C.CHARCOAL, M.Granite)
	local tint = if rng:NextNumber() < 0.5 then C.RUST else Color3.fromRGB(206, 64, 52)
	local turn = rng:NextNumber() * 180
	for k = 0, 8 do
		local t = k / 8
		s:box("Ribbon", 7 - t * 4, 1, 1.6, 0, 4 + k * 1.9, 0, tint, M.Metal, { yaw = turn + k * 19 })
	end
end

function DressLots.plazas(seed: number?): { [string]: number }
	local folder = home("PlazaDressing")
	local rng = Random.new(seed or 11)
	local busy = busySpots()
	local made = { lawn = 0, fountain = 0, kiosk = 0, sculpture = 0, tries = 0, parts = 0 }
	local function open(x: number, z: number, r: number): number?
		local hit = rayDown(x, z, 60, -5)
		if hit == nil or not PAVED[hit.Instance.Name] or hit.Position.Y > 3 then
			return nil
		end
		local y = hit.Position.Y
		for k = 0, 11 do
			local a = k / 12 * math.pi * 2
			for _, d in { r * 0.5, r + 9 } do
				local h = rayDown(x + math.cos(a) * d, z + math.sin(a) * d, 60, -5)
				if h == nil or not PAVED[h.Instance.Name] or math.abs(h.Position.Y - y) > 0.25 then
					return nil
				end
			end
		end
		local w = (r + 4) * 2
		if not boxClear(CFrame.new(x, y + 12, z), Vector3.new(w, 23, w)) or not farFrom(busy, x, z, r + 12) then
			return nil
		end
		return y
	end
	local areas = { { -1350, 960, -1300, 1240 }, { 1980, 3300, -960, 900 } }
	-- Large first, then smaller ones between them: that packing is what makes it look unplanned.
	for pass, r0 in { 15, 11, 8 } do
		for _, a in areas do
			local tries = math.floor((a[2] - a[1]) * (a[4] - a[3]) / 700)
			for k = 1, tries do
				if k % 400 == 0 then
					task.wait()
				end
				local x, z = rng:NextNumber(a[1], a[2]), rng:NextNumber(a[3], a[4])
				local r = r0 + rng:NextNumber(-1, 2)
				local y = open(x, z, r)
				if y == nil then
					continue
				end
				local s = Kit.site("Plaza", CFrame.new(x, y, z) * CFrame.Angles(0, rng:NextNumber() * math.pi * 2, 0))
				local roll = rng:NextNumber()
				local kind = if pass == 1 and roll < 0.16
					then "fountain"
					elseif pass == 1 and roll < 0.28 then "sculpture"
					elseif pass == 2 and roll < 0.28 then "kiosk"
					else "lawn"
				if kind == "fountain" then
					fountain(s, 9)
				elseif kind == "sculpture" then
					sculpture(s, rng)
				elseif kind == "kiosk" then
					kiosk(s, rng)
				else
					lawn(s, r, rng)
				end
				made[kind] += 1
				made.parts += s.count
				s.decor.Name = kind
				s.decor.Parent = folder
			end
		end
	end
	return made
end

-- Roofs -------------------------------------------------------------------------------------------

local function roofItem(s: any, rng: Random)
	local roll = rng:NextNumber()
	if roll < 0.4 then
		s:box("AirUnit", 7, 4, 5, 0, 0.4, 0, C.STEEL, M.Metal)
		s:post("AirFan", 1.8, 0.3, -1.6, 4.4, 0, C.CHARCOAL, M.Metal, { solid = false })
		s:box("Duct", 9, 1.4, 1.4, 7, 0.6, 0, C.STEEL, M.Metal, { solid = false })
	elseif roll < 0.55 then
		s:post("WaterTank", 3.4, 8, 0, 3, 0, C.WALNUT, M.WoodPlanks)
		s:post("TankLid", 3.8, 0.7, 0, 11, 0, C.CHARCOAL, M.Metal)
		for _, p in { { -2, -2 }, { 2, -2 }, { -2, 2 }, { 2, 2 } } do
			s:box("TankLeg", 0.5, 3, 0.5, p[1], 0, p[2], C.CHARCOAL, M.Metal)
		end
	elseif roll < 0.72 then
		for k = -1, 1 do
			s:post("Vent", 0.8, 3 + k, k * 3, 0, 0, C.STEEL, M.Metal)
		end
	elseif roll < 0.84 then
		local dish = s:post("Dish", 3, 0.5, 0, 3.2, 0, C.WHITE, M.Metal, { solid = false })
		dish.CFrame *= CFrame.Angles(0, math.rad(35), 0)
		s:post("DishPole", 0.3, 3.4, 0, 0, 0, C.CHARCOAL, M.Metal)
	else
		for k = -1, 1 do
			s:box("SolarPanel", 5, 0.25, 8, k * 5.6, 1.4, 0, Color3.fromRGB(26, 34, 62), M.Glass, { tilt = CFrame.Angles(math.rad(16), 0, 0) })
		end
	end
end

function DressLots.roofs(seed: number?): { [string]: number }
	local folder = home("RoofDressing")
	local rng = Random.new(seed or 23)
	local made = { items = 0, parts = 0 }
	for _, a in { { -1350, 960, -1300, 1240 }, { 1980, 3300, -960, 900 } } do
		local n = 0
		for x = a[1], a[2], 27 do
			for z = a[3], a[4], 27 do
				n += 1
				if n % 400 == 0 then
					task.wait()
				end
				local px, pz = x + rng:NextNumber(-9, 9), z + rng:NextNumber(-9, 9)
				local hit = rayDown(px, pz, 900, 0)
				if hit == nil or hit.Position.Y < 18 or hit.Normal.Y < 0.99 or hit.Instance.Material == M.Neon or rng:NextNumber() > 0.62 then
					continue
				end
				local y, flat = hit.Position.Y, true
				for k = 0, 7 do
					local t = k / 8 * math.pi * 2
					local h = rayDown(px + math.cos(t) * 12, pz + math.sin(t) * 12, 900, 0)
					if h == nil or math.abs(h.Position.Y - y) > 0.2 then
						flat = false
						break
					end
				end
				if not flat then
					continue
				end
				local turn = hit.Instance.CFrame
				local yaw = select(2, turn:ToOrientation())
				local s = Kit.site("Roof", CFrame.new(px, y, pz) * CFrame.Angles(0, yaw + math.rad(90 * rng:NextInteger(0, 3)), 0))
				roofItem(s, rng)
				s.decor.Name = "RoofPlant"
				s.decor.Parent = folder
				made.items += 1
				made.parts += s.count
			end
		end
	end
	return made
end

-- Roadside ----------------------------------------------------------------------------------------

local WALLS = { Color3.fromRGB(238, 224, 198), Color3.fromRGB(226, 172, 140), Color3.fromRGB(170, 200, 196), Color3.fromRGB(240, 210, 130), Color3.fromRGB(214, 214, 208), Color3.fromRGB(198, 142, 130) }
local ROOFS = { Color3.fromRGB(150, 76, 54), Color3.fromRGB(110, 62, 50), Color3.fromRGB(78, 84, 92), Color3.fromRGB(128, 100, 74) }

local function window(s: any, w: number, h: number, x: number, y: number, z: number, rng: Random, side: boolean?)
	local p = s:box("Window", if side then 0.3 else w, h, if side then w else 0.3, x, y, z, Color3.fromRGB(30, 40, 64), M.Glass, { solid = false })
	p:SetAttribute("NightColor", C.WARM)
	p:SetAttribute("NightOn", rng:NextNumber() < 0.6)
	CollectionService:AddTag(p, "NightWindow")
end

-- A pitched roof whose ridge runs along X.
local function gable(s: any, w: number, d: number, y: number, z: number, color: Color3, wall: Color3, x: number?)
	local rise = d * 0.28
	local cx = x or 0
	local slope = math.atan2(rise, d / 2)
	local len = math.sqrt(rise * rise + d * d / 4) + 2
	for _, side in { -1, 1 } do
		s:box("Roof", w + 3, 0.7, len, cx, y + rise / 2 - 0.2, z + side * (d / 4 + 0.4), color, M.RoofShingles, { tilt = CFrame.Angles(side * slope, 0, 0) })
	end
	for _, side in { -1, 1 } do
		for _, half in { -1, 1 } do
			local g = Instance.new("WedgePart")
			g.Name, g.Anchored, g.Color, g.Material = "Gable", true, wall, M.Concrete
			g.Size = Vector3.new(1, rise, d / 2)
			g.CFrame = s.origin * CFrame.new(cx + side * (w / 2 - 0.5), y + rise / 2, z + half * d / 4) * CFrame.Angles(0, if half > 0 then math.pi else 0, 0)
			g.Parent = s.decor
			s.count += 1
		end
	end
end

local function house(s: any, rng: Random)
	local wall, roof = WALLS[rng:NextInteger(1, #WALLS)], ROOFS[rng:NextInteger(1, #ROOFS)]
	local w, d, h = rng:NextInteger(30, 40), rng:NextInteger(22, 27), if rng:NextNumber() < 0.35 then 20 else 11
	s:box("Yard", 66, 3, 58, 0, -2.8, 2, C.LEAF:Lerp(Color3.fromRGB(150, 146, 92), rng:NextNumber() * 0.5), M.Grass)
	s:box("Driveway", 11, 3, 34, w / 2 + 6 - 12, -2.7, -20, C.CONCRETE, M.Concrete)
	s:box("House", w, h, d, -4, 0, 8, wall, M.Concrete)
	gable(s, w, d, h, 8, roof, wall, -4)
	local front = 8 - d / 2 - 0.1
	s:box("Porch", 12, 0.8, 7, -10, 0, front - 3.4, C.CONCRETE, M.Concrete)
	s:box("PorchRoof", 13, 0.6, 8, -10, 9.4, front - 3.6, roof, M.RoofShingles)
	for _, x in { -15.4, -4.6 } do
		s:box("PorchPost", 0.6, 8.8, 0.6, x, 0.6, front - 6.6, C.WHITE, M.Wood)
	end
	s:box("Door", 3.6, 7.4, 0.3, -10, 0.8, front, C.TEAL:Lerp(C.RUST, rng:NextNumber()), M.Wood, { solid = false })
	s:box("GarageDoor", 9, 8, 0.3, w / 2 - 10, 0, front, C.WHITE, M.CorrodedMetal, { solid = false }).Material = M.Metal
	window(s, 5, 4, 1, 4, front, rng)
	for _, z in { 3, 13 } do
		window(s, 5, 4, -4 - w / 2 - 0.1, 4, z, rng, true)
		window(s, 5, 4, -4 + w / 2 + 0.1, 4, z, rng, true)
	end
	if h > 12 then
		for _, x in { -14, -4, 6 } do
			window(s, 5, 4.4, x, 13, front, rng)
		end
	end
	s:box("Chimney", 3, 9, 3, w / 2 - 12, h, 12, C.RUST, M.Brick)
	if rng:NextNumber() < 0.5 then
		s:palm(-26, 0, -12, rng:NextNumber(16, 24))
	else
		s:tree(-25, 0, -10, rng:NextNumber(14, 20))
	end
	s:tree(24, 0, 22, rng:NextNumber(12, 18))
	for _, x in { -32.5, 32.5 } do
		s:box("Fence", 0.5, 4, 46, x, 0, 8, C.WHITE, M.WoodPlanks)
	end
	s:box("Fence", 65, 4, 0.5, 0, 0, 30.5, C.WHITE, M.WoodPlanks)
	s:box("Mailbox", 1, 4, 1.6, -4, 0, -25, C.CHARCOAL, M.Metal)
	if rng:NextNumber() < 0.35 then
		s:box("Pool", 16, 0.4, 10, 14, -0.1, 24 - 0.5, Color3.fromRGB(64, 170, 190), M.Glass, { solid = false })
	end
end

local STORES = { { "MANGO ROW MARKET", C.RUST }, { "PIER 9 TACKLE", C.TEAL }, { "DON BETO TIRES", Color3.fromRGB(196, 60, 48) }, { "SOL Y SAL DINER", Color3.fromRGB(214, 142, 48) }, { "VERANO SURF CO", Color3.fromRGB(60, 110, 160) } }
local function store(s: any, rng: Random)
	local k = STORES[rng:NextInteger(1, #STORES)]
	s:box("Lot", 86, 3, 66, 0, -2.75, 0, C.ASPHALT, M.Asphalt)
	for x = -36, 36, 9 do
		s:box("Bay", 0.4, 0.06, 14, x, 0.25, -14, C.WHITE, nil, { solid = false })
	end
	s:box("Store", 70, 14, 28, 0, 0, 16, C.CREAM, M.Concrete)
	s:box("StoreParapet", 72, 4, 30, 0, 14, 16, k[2], M.Concrete)
	s:box("StoreWalk", 74, 0.8, 7, 0, 0, -1, C.CONCRETE, M.Concrete)
	s:box("StoreAwning", 72, 0.6, 7, 0, 10.4, -1.2, k[2], M.Fabric)
	for x = -28, 28, 14 do
		if x ~= 0 then
			window(s, 11, 6.4, x, 2.6, 1.8, rng)
		end
	end
	s:box("StoreDoor", 7, 8, 0.3, 0, 0.8, 1.8, C.GLASS, M.Glass, { solid = false })
	s:sign(k[1] :: string, 46, 4, 0, 14, 0.6, C.WHITE, k[2] :: Color3)
	s:box("RoofUnit", 8, 4, 6, 18, 18, 20, C.STEEL, M.Metal)
	s:lamp(-40, 0, -26)
	s:palm(40, 0, -27, 20)
end

local function fuel(s: any, _rng: Random)
	s:box("Lot", 92, 3, 66, 0, -2.75, 0, C.CONCRETE, M.Concrete)
	s:box("FuelCanopy", 46, 2.4, 28, -10, 16, -10, C.WHITE, M.Metal)
	s:neon("FuelBand", 46.4, 0.8, 28.4, -10, 16.6, -10, Color3.fromRGB(255, 150, 50))
	for _, x in { -24, 4 } do
		s:box("CanopyPost", 1.6, 16, 1.6, x, 0, -10, C.STEEL, M.Metal)
		s:box("PumpIsland", 4, 0.8, 16, x, 0, -10, C.CONCRETE, M.Concrete)
		for _, z in { -15, -5 } do
			s:box("Pump", 2, 5.4, 2.6, x, 0.8, z, Color3.fromRGB(214, 90, 40), M.Metal)
		end
		s:panel(4, 4, x, 15.6, -10, 30)
	end
	s:box("FuelShop", 34, 12, 20, 24, 0, 20, C.CREAM, M.Concrete)
	s:box("FuelShopBand", 35, 2.4, 21, 24, 11, 20, Color3.fromRGB(214, 90, 40), M.Metal)
	s:box("FuelShopGlass", 26, 7, 0.4, 24, 1.4, 9.9, C.GLASS, M.Glass, { clear = 0.3 })
	s:sign("SOLANA FUEL", 24, 4, 24, 13, 9.4, C.WHITE, Color3.fromRGB(214, 90, 40))
	s:box("Totem", 9, 24, 2, -40, 0, -27, C.CHARCOAL, M.Metal)
	s:sign("SOLANA", 8.4, 4, -40, 18, -28.2, C.WHITE, Color3.fromRGB(214, 90, 40))
end

local function motel(s: any, rng: Random)
	s:box("Lot", 92, 3, 74, 0, -2.75, 4, C.ASPHALT, M.Asphalt)
	s:box("MotelWing", 84, 22, 20, 0, 0, 28, Color3.fromRGB(238, 196, 168), M.Concrete)
	s:box("MotelSide", 20, 22, 34, -32, 0, 1, Color3.fromRGB(238, 196, 168), M.Concrete)
	s:box("MotelRoof", 87, 1, 23, 0, 22, 27.5, C.TEAL, M.Metal)
	s:box("MotelRoof", 23, 1, 36, -32, 22, 0, C.TEAL, M.Metal)
	s:box("MotelWalk", 64, 0.7, 5, 10, 11, 15.6, C.CONCRETE, M.Concrete)
	s:box("MotelRail", 64, 3, 0.3, 10, 11.6, 13.3, C.WHITE, M.Metal, { clear = 0.3 })
	for k = 0, 5 do
		local x = -16 + k * 10.4
		for _, y in { 0.2, 11.7 } do
			s:box("RoomDoor", 3.4, 7.4, 0.3, x, y, 17.9, C.TEAL, M.Wood, { solid = false })
			window(s, 4.4, 4, x + 4.6, y + 2.6, 17.9, rng)
		end
	end
	s:box("Pool", 26, 0.3, 14, 12, 0.2, -10, Color3.fromRGB(64, 170, 190), M.Glass, { solid = false })
	s:box("PoolDeck", 32, 0.2, 20, 12, 0.2, -10, C.CREAM, M.Pavement)
	s:box("MotelTotem", 3, 32, 3, 40, 0, -28, C.CHARCOAL, M.Metal)
	s:sign("LA BRISA MOTEL", 24, 7, 32, 24, -30, Color3.fromRGB(255, 210, 120), Color3.fromRGB(150, 50, 70))
	s:palm(-8, 0, -14, 24)
	s:palm(30, 0, 4, 20)
end

local function yard(s: any, rng: Random)
	s:box("Lot", 92, 3, 72, 0, -2.75, 2, C.CONCRETE, M.Concrete)
	s:box("Warehouse", 60, 20, 36, -10, 0, 18, C.STEEL:Lerp(C.TEAL, rng:NextNumber() * 0.5), M.CorrodedMetal)
	gable(s, 60, 36, 20, 18, C.CHARCOAL, C.STEEL, -10)
	for k = 0, 2 do
		s:box("DockDoor", 12, 13, 0.4, -29 + k * 19, 0, -0.2, C.WHITE, M.Metal, { solid = false })
		s:box("DockLight", 3, 0.5, 1, -29 + k * 19, 14.4, -0.6, C.WARM, M.Neon, { solid = false })
	end
	s:sign("PIER 9 STORAGE", 34, 3.6, -10, 15.4, -0.6, C.WHITE)
	for k = 0, 4 do
		s:box("Container", 9, 9, 24, 32 + (k % 2) * 0.4, (k // 3) * 9, -14 + (k % 3) * 15 + (k // 3) * 6, ({ C.RUST, C.TEAL, C.GOLD, C.WINE, C.STEEL })[k + 1], M.CorrodedMetal, { yaw = 90 })
	end
	for _, x in { -46, 46 } do
		s:box("YardFence", 0.4, 7, 70, x, 0, 3, C.STEEL, M.DiamondPlate, { clear = 0.5 })
	end
	s:lamp(-40, 0, -28)
end

function DressLots.roadside(seed: number?): { [string]: number }
	local folder = home("Roadside")
	local rng = Random.new(seed or 37)
	local Island = require(game:GetService("ReplicatedStorage").Shared.Config.Island) :: any
	local busy = busySpots()
	local made = { house = 0, store = 0, fuel = 0, motel = 0, yard = 0, parts = 0, tried = 0 }
	local placed: { Vector3 } = {}
	local order: { { pos: Vector3, dir: Vector3, side: number } } = {}
	for _, samples in Island.roadSamples() do
		for i = 1, #samples, 3 do
			for _, side in { -1, 1 } do
				table.insert(order, { pos = samples[i].pos, dir = samples[i].dir, side = side })
			end
		end
	end
	rng:Shuffle(order)
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { Workspace.Terrain }
	for n, e in order do
		if n % 100 == 0 then
			task.wait()
		end
		if #placed >= 120 then
			break
		end
		local p = e.pos
		-- Open country only: the districts have their own blocks.
		local town = (p.X > -1420 and p.X < 1040 and p.Z > -1360 and p.Z < 1300) or (p.X > 1940 and p.X < 3360 and p.Z > -1000 and p.Z < 1240) or (p.X > 2700 and p.Z < -1440 and p.X < 4250)
		if town then
			continue
		end
		local dir = Vector3.new(e.dir.X, 0, e.dir.Z).Unit
		local right = Vector3.new(-dir.Z, 0, dir.X) * e.side
		local at = p + right * rng:NextNumber(66, 78)
		made.tried += 1
		if not farFrom(placed, at.X, at.Z, 118) or not farFrom(busy, at.X, at.Z, 90) then
			continue
		end
		local frame = CFrame.lookAt(Vector3.new(at.X, 0, at.Z), Vector3.new(p.X, 0, p.Z))
		local lo, hi = math.huge, -math.huge
		for _, ox in { -44, 0, 44 } do
			for _, oz in { -34, 0, 36 } do
				local w = frame * Vector3.new(ox, 0, oz)
				local h = Workspace:Raycast(Vector3.new(w.X, 300, w.Z), Vector3.new(0, -400, 0), ground)
				local y = if h and h.Material ~= M.Water then h.Position.Y else -100
				lo, hi = math.min(lo, y), math.max(hi, y)
			end
		end
		-- Level ground above the tide, near the height of the road, with nothing on it.
		if hi - lo > 8 or lo < -1.6 or math.abs(p.Y - hi) > 7 then
			continue
		end
		local trees: { Instance } = {}
		local blocked = false
		for _, q in Workspace:GetPartBoundsInBox(frame + Vector3.new(0, hi + 14, 0), Vector3.new(94, 34, 74), clearParams) do
			if q:FindFirstAncestor("Nature") then
				table.insert(trees, q)
			else
				blocked = true
				break
			end
		end
		if blocked then
			continue
		end
		-- Clear only the trees standing on the lot (trunk and crown together), not the whole grove.
		for _, q in trees do
			local grove = q.Parent
			if grove then
				for _, other in grove:GetChildren() do
					if other:IsA("BasePart") then
						local dx, dz = other.Position.X - q.Position.X, other.Position.Z - q.Position.Z
						if dx * dx + dz * dz < 25 then
							other:Destroy()
						end
					end
				end
			end
		end
		local s = Kit.site("Lot", frame + Vector3.new(0, hi + 0.35, 0))
		local roll = rng:NextNumber()
		local kind = if roll < 0.6 then "house" elseif roll < 0.76 then "store" elseif roll < 0.83 then "fuel" elseif roll < 0.9 then "motel" else "yard"
		local build = ({ house = house, store = store, fuel = fuel, motel = motel, yard = yard } :: any)[kind]
		build(s, rng)
		-- A retaining base where the ground falls away, and a drive down (or up) to the road's edge.
		s:box("Foundation", 92, hi - lo + 3, 66, 0, lo - hi - 5.5, 1, C.CONCRETE, M.Rock)
		local out = (Vector3.new(at.X, 0, at.Z) - Vector3.new(p.X, 0, p.Z)).Magnitude
		local near, far = Vector3.new(6, 0.12, -27), Vector3.new(6, p.Y + 0.55 - (hi + 0.35), -(out - 19))
		local drive = s:box("Drive", 13, 0.8, (far - near).Magnitude + 1, 0, 0, 0, C.CONCRETE, M.Concrete)
		drive.CFrame = s.origin * CFrame.lookAt((near + far) / 2 - Vector3.new(0, 0.4, 0), far - Vector3.new(0, 0.4, 0))
		made[kind] += 1
		made.parts += s.count
		s.decor.Name = kind
		s.decor.Parent = folder
		table.insert(placed, at)
	end
	return made
end

return DressLots
