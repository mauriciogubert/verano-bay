--!strict
-- Studio tool: the casino, the exotic car showroom with its delivery garage, and the airfield.
--   require(game.ServerStorage.Tools.BuildSites:Clone()).casino() / .showroom() / .garage() / .airfield()
-- Each one replaces its own earlier build (Map.Robberies.<name> and Map.HeistSites.<name>Decor) and nothing else.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent and script.Parent:FindFirstChild("HeistKit") or game.ServerStorage.Tools.HeistKit) :: any
local C = Kit.C
local M = Enum.Material

local BuildSites = {}

local function place(site: any)
	local map = Workspace:FindFirstChild("Map") :: any
	local home = map:FindFirstChild("HeistSites")
	if home == nil then
		home = Instance.new("Folder")
		home.Name = "HeistSites"
		home.Parent = map
	end
	local old = home:FindFirstChild(site.decor.Name)
	if old then
		old:Destroy()
	end
	site.decor.Parent = home
	if #site.model:GetChildren() > 0 then
		local before = map.Robberies:FindFirstChild(site.model.Name)
		if before then
			before:Destroy()
		end
		site.model.Parent = map.Robberies
	end
	return site.count
end

-- Parking bays along X, cars facing Z.
local function bays(s: any, x0: number, x1: number, z: number)
	s:box("Lot", x1 - x0 + 4, 0.2, 48, (x0 + x1) / 2, 0, z, C.ASPHALT, M.Asphalt)
	for x = x0, x1, 10 do
		s:box("BayLine", 0.4, 0.06, 18, x, 0.2, z - 14, C.WHITE, M.SmoothPlastic, { solid = false })
		s:box("BayLine", 0.4, 0.06, 18, x, 0.2, z + 14, C.WHITE, M.SmoothPlastic, { solid = false })
	end
end

function BuildSites.casino(): number
	local s = Kit.site("GoldenTern", CFrame.new(1585, 0.6, 400), "Casino", "GOLDEN TERN")
	local H = 28
	-- Ground: slab, forecourt drive from Route 9, parking.
	s:box("Slab", 270, 1.6, 300, 0, -1.6, 0, C.CONCRETE, M.Pavement)
	s:box("Drive", 30, 1.6, 236, -70, -1.55, -260, C.ASPHALT, M.Asphalt)
	s:box("Drive", 30, 1.6, 236, 70, -1.55, -260, C.ASPHALT, M.Asphalt)
	s:box("DriveLoop", 170, 0.15, 26, 0, 0, -86, C.ASPHALT, M.Asphalt)
	s:box("Lawn", 104, 1.5, 200, 0, -1.6, -250, C.LEAF, M.Grass)
	bays(s, -125, -95, -20)
	bays(s, 95, 125, -20)
	for z = -340, -170, 34 do
		for _, x in { -46, 46 } do
			s:palm(x, 0, z, 26)
		end
		s:lamp(-90, 0, z)
		s:lamp(90, 0, z)
	end
	-- Fountain.
	s:post("FountainWall", 22, 2, 0, 0, -122, C.CREAM, M.Marble)
	s:post("FountainWater", 20.5, 0.4, 0, 1.8, -122, Color3.fromRGB(70, 150, 170), M.Glass, { solid = false, clear = 0.2 })
	s:post("FountainTier", 7, 5, 0, 1, -122, C.CREAM, M.Marble)
	s:post("FountainTop", 2, 9, 0, 1, -122, C.BRASS, M.Metal)
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		local jet = s:box("Jet", 0.6, 0.6, 0.6, math.cos(a) * 14, 2, -122 + math.sin(a) * 14, C.WHITE, M.Metal, { solid = false })
		local e = Instance.new("ParticleEmitter")
		e.Rate, e.Lifetime, e.Speed = 14, NumberRange.new(1, 1.3), NumberRange.new(20, 24)
		e.Acceleration = Vector3.new(0, -36, 0)
		e.SpreadAngle = Vector2.new(4, 4)
		e.Size = NumberSequence.new(0.8, 1.6)
		e.Transparency = NumberSequence.new(0.5, 1)
		e.Color = ColorSequence.new(Color3.fromRGB(214, 236, 244))
		e.Parent = jet
	end

	-- Hall shell: x -90..90, z -60..60. Entrance in front, staff door at the back.
	s:box("Carpet", 178, 0.15, 73, 0, 0, -22, C.WINE, M.Carpet)
	s:box("BackFloor", 178, 0.15, 44, 0, 0, 37, C.CREAM, M.Marble)
	s:wall("WallFront", -91, 91, -60, 0, H, 2, C.CREAM, M.Limestone, false, { { 0, 34, 16 } })
	s:wall("WallSide", -60, 60, -90, 0, H, 2, C.CREAM, M.Limestone, true)
	s:wall("WallSide", -60, 60, 90, 0, H, 2, C.CREAM, M.Limestone, true)
	s:wall("WallBack", -91, 91, 60, 0, H, 2, C.CREAM, M.Limestone, false, { { 20, 8, 10 } })
	s:box("Roof", 184, 2, 124, 0, H, 0, C.CHARCOAL, M.Concrete)
	s:box("Parapet", 186, 4, 2, 0, H + 1, -62, C.BRASS, M.Metal)
	s:neon("RoofEdge", 186, 0.8, 0.6, 0, H + 5, -62.5, Color3.fromRGB(255, 196, 88))
	for x = -84, 84, 12 do
		if math.abs(x) > 18 then
			s:box("Fin", 1.6, H, 3, x, 0, -62, C.BRASS, M.Metal)
			s:box("FrontGlass", 7, 18, 0.4, x + 6 * (if x < 0 then 1 else -1), 5, -61.3, C.TEAL, M.Glass, { solid = false, clear = 0.15 })
		end
	end
	-- Porte-cochere and sign.
	s:box("Canopy", 74, 2.4, 40, 0, 17, -82, C.CREAM, M.Limestone)
	s:box("CanopyTrim", 76, 1, 42, 0, 19.4, -82, C.BRASS, M.Metal)
	for _, x in { -33, 33 } do
		for _, z in { -98, -68 } do
			s:post("CanopyColumn", 1.8, 17, x, 0, z, C.CREAM, M.Marble)
			s:post("ColumnFoot", 2.6, 1.2, x, 0, z, C.BRASS, M.Metal)
		end
	end
	for x = -24, 24, 12 do
		s:panel(4, 4, x, 16.6, -82, if x % 24 == 0 then 30 else nil)
	end
	s:sign("GOLDEN TERN", 90, 13, 0, H + 6, -61, C.GOLD, C.CHARCOAL)
	s:sign("CASINO  ·  HOTEL", 40, 4, 0, 14.6, -102.4, C.GOLD, C.CHARCOAL)

	-- Hotel tower behind the hall: bands of glass between limestone floors, brass fins.
	local TZ, TH = 98, 252
	s:box("Tower", 150, TH, 46, 0, 0, TZ, Color3.fromRGB(58, 92, 104), M.Glass)
	for y = 0, TH, 12 do
		s:box("FloorBand", 153, 3, 49, 0, y, TZ, C.CREAM, M.Limestone, { solid = false })
	end
	for x = -75, 75, 15 do
		s:box("TowerFin", 1.2, TH + 8, 51, x, 0, TZ, if x % 30 == 15 or x % 30 == -15 then C.BRASS else C.CREAM, M.Metal, { solid = false })
	end
	s:box("Penthouse", 110, 16, 34, 0, TH + 3, TZ, C.CHARCOAL, M.Concrete)
	s:neon("TowerCrown", 154, 1.2, 50, 0, TH + 4, TZ, Color3.fromRGB(255, 196, 88))
	s:sign("GOLDEN TERN", 100, 15, 0, TH + 6, TZ - 19, C.GOLD, C.CHARCOAL)

	-- Inner wall: office (right), cashier's cage (middle), vault (left).
	s:wall("InnerWall", -89, 89, 15, 0, H, 1.6, C.WALNUT, M.Wood, false, { { -58, 9, 11 }, { 0, 40, 11 }, { 58, 8, 11 } })
	s:wall("Divider", 16, 59, -28, 0, H, 1.2, C.CREAM, M.Plaster, true)
	s:wall("Divider", 16, 59, 30, 0, H, 1.2, C.CREAM, M.Plaster, true)
	-- Cage.
	s:box("CageCounter", 40, 4, 3, 0, 0, 14, C.WALNUT, M.Wood)
	s:box("CageTop", 41, 0.4, 4, 0, 4, 14, C.BRASS, M.Metal)
	for x = -19, 19, 2 do
		if math.abs(x % 8) > 0.5 then
			s:box("CageBar", 0.3, 6.6, 0.3, x, 4.4, 15, C.BRASS, M.Metal)
		end
	end
	s:sign("CASHIER", 18, 2.6, 0, 11.6, 13.8, C.GOLD)
	for k = 0, 4 do
		s:step("cage", 2, 1, 1.4, -16 + k * 8, 4.4, 13.2, if k % 2 == 0 then C.WINE else C.TEAL, M.SmoothPlastic, { solid = false })
	end
	-- Manager's office.
	s:box("OfficeRug", 34, 0.1, 24, 60, 0.15, 38, C.TEAL, M.Carpet, { solid = false })
	s:box("Desk", 14, 3.6, 6, 60, 0, 44, C.WALNUT, M.Wood)
	s:box("DeskChair", 3.4, 6, 3, 60, 0, 51, C.CHARCOAL, M.Leather)
	s:box("Monitor", 4, 2.4, 0.3, 57, 3.8, 44, C.CHARCOAL, M.SmoothPlastic, { solid = false })
	s:step("keycard", 1.2, 0.3, 0.8, 63, 3.6, 43, C.GOLD, M.SmoothPlastic, { solid = false })
	for k = 0, 3 do
		s:box("SecurityScreen", 6, 4, 0.4, 46 + k * 9, 8, 58.6, Color3.fromRGB(96, 150, 168), M.Neon, { solid = false })
	end
	for _, x in { 38, 82 } do
		s:box("Cabinet", 4, 8, 12, x, 0, 38, C.WALNUT, M.Wood)
	end
	s:panel(8, 8, 60, H - 0.4, 38, 34)
	s:panel(8, 8, 0, H - 0.4, 38, 34)
	-- Vault: the hacked door, lasers, carts.
	s:step("keypad", 1.4, 2, 0.5, -51.5, 4, 13.8, C.CHARCOAL, M.Metal, { solid = false })
	s:box("KeypadGlow", 1, 0.7, 0.2, -51.5, 5, 13.5, Color3.fromRGB(90, 220, 130), M.Neon, { solid = false })
	local door = s:box("VaultHatch", 9, 11, 1.4, -58, 0, 15, C.STEEL, M.DiamondPlate, { parent = s.model })
	door:SetAttribute("OpensOn", "hack")
	s:wall("VaultLining", 16, 59, -88, 0, H, 1, C.STEEL, M.DiamondPlate, true)
	s:box("VaultFloor", 58, 0.1, 42, -58, 0.15, 38, C.STEEL, M.Metal)
	local pivot = s:box("LaserPivot", 1, 1, 1, -58, 1.6, 38, C.CHARCOAL, M.Metal, { solid = false, parent = s.model })
	s:post("LaserPost", 0.8, 1.6, -58, 0, 38, C.CHARCOAL, M.Metal)
	for k = 0, 1 do
		local bar = s:box("LaserBar", 30, 0.3, 0.3, -58, 2, 38, Color3.fromRGB(255, 48, 48), M.Neon, { solid = false, parent = s.model })
		bar.CFrame = pivot.CFrame * CFrame.Angles(0, math.rad(90 * k), 0)
		bar:SetAttribute("Offset", 90 * k)
	end
	for k = 0, 7 do
		local side = if k < 4 then -1 else 1
		local x, z = -58 + side * 24, 22 + (k % 4) * 10.5
		s:box("CartFrame", 4.6, 2, 6, x, 0.4, z, C.STEEL, M.Metal)
		s:step("cart", 4, 1.6, 5.4, x, 2.4, z, Color3.fromRGB(104, 148, 104), M.Fabric, { solid = false })
	end
	s:panel(8, 8, -58, H - 0.4, 38, 36)

	-- Gaming floor: slot banks, tables, a bar, chandeliers.
	local tints = { Color3.fromRGB(214, 72, 66), C.TEAL, C.GOLD, Color3.fromRGB(120, 84, 170) }
	for row = 0, 3 do
		local x = (if row < 2 then -78 else 54) + (row % 2) * 24
		for k = 0, 4 do
			for _, face in { -1, 1 } do
				local z = -50 + k * 5
				s:box("Slot", 2.6, 7, 3.4, x + face * 1.4, 0, z, C.CHARCOAL, M.SmoothPlastic)
				s:box("SlotScreen", 0.2, 2.6, 2.8, x + face * 2.75, 3.6, z, tints[(row + k) % 4 + 1], M.Neon, { solid = false })
				s:post("SlotStool", 0.9, 2.2, x + face * 5.4, 0, z, C.WINE, M.Leather)
			end
		end
	end
	for k = 0, 5 do
		local x, z = -34 + (k % 3) * 34, if k < 3 then -34 else -8
		if k == 1 or k == 4 then
			continue -- the central aisle
		end
		s:post("TableLeg", 2, 3, x, 0, z, C.WALNUT, M.Wood)
		s:post("TableRim", 6, 0.5, x, 3, z, C.WALNUT, M.Wood)
		s:post("TableFelt", 5.4, 0.1, x, 3.5, z, Color3.fromRGB(34, 104, 72), M.Fabric, { solid = false })
		for c = 0, 4 do
			local a = c / 5 * math.pi * 2
			s:post("TableStool", 1, 2.2, x + math.cos(a) * 8.4, 0, z + math.sin(a) * 8.4, C.WINE, M.Leather)
			s:post("ChipStack", 0.35, 0.5, x + math.cos(a) * 3.8, 3.6, z + math.sin(a) * 3.8, tints[c % 4 + 1], M.SmoothPlastic, { solid = false })
		end
	end
	s:box("BarCounter", 4, 4, 30, -78, 0, -8, C.WALNUT, M.Wood)
	s:box("BarTop", 5, 0.4, 31, -78, 4, -8, C.CHARCOAL, M.Marble)
	s:box("BarShelf", 2, 14, 30, -87.6, 0, -8, C.WALNUT, M.Wood)
	for k = 0, 20 do
		s:post("Bottle", 0.35, 1.5, -86.2, 5 + (k % 3) * 3, -20 + (k // 3) * 3.6, Color3.fromHSV((k * 0.13) % 1, 0.5, 0.6), M.Glass, { solid = false })
	end
	for _, x in { -44, 0, 44 } do
		s:post("ChandelierRod", 0.2, 6, x, H - 6, -24, C.BRASS, M.Metal, { solid = false })
		s:post("ChandelierRing", 7, 0.6, x, H - 7, -24, C.BRASS, M.Metal, { solid = false })
		local glow = s:post("ChandelierGlow", 6, 0.9, x, H - 8, -24, C.WARM, M.Neon, { solid = false })
		s:light(glow, 60, 0.9)
	end
	for _, x in { -72, -22, 22, 72 } do
		for _, z in { -46, 2 } do
			local low = s:panel(5, 5, x, H - 0.5, z)
			s:light(low, 40, 0.6)
		end
	end
	for x = -72, 72, 24 do
		s:box("Beam", 1.4, 1.6, 74, x, H - 1.6, -22, C.BRASS, M.Metal, { solid = false })
	end

	s:volume(200, 44, 160, 0, -2, -10)
	s:guard(-12, 0.3, -52, 0, Vector3.new(24, 0, 0))
	s:guard(-44, 0.3, 6, 180, Vector3.new(0, 0, 24))
	s:guard(44, 0.3, 6, 180, Vector3.new(0, 0, 30))
	s:guard(48, 0.3, 28, 0, nil)
	s:guard(0, 0.3, 40, 0, Vector3.new(16, 0, 0))
	return place(s)
end

function BuildSites.showroom(): number
	local s = Kit.site("CorsoMarina", CFrame.new(1580, 0.6, -420) * CFrame.Angles(0, math.pi, 0), "Exotic", "CORSO MARINA")
	local H = 22
	s:box("Slab", 230, 1.6, 180, 0, -1.6, 0, C.CONCRETE, M.Pavement)
	s:box("Drive", 34, 1.6, 280, 0, -1.55, -230, C.ASPHALT, M.Asphalt)
	bays(s, -105, -45, -62)
	bays(s, 45, 105, -62)
	s:box("Terrazzo", 128, 0.15, 78, 0, 0, 0, Color3.fromRGB(214, 212, 206), M.Marble)
	-- Glass front with a shutter bay in the middle; the pane at x = -20 is the smash point.
	for x = -56, 56, 16 do
		if math.abs(x) > 10 and x ~= -24 then
			s:box("FrontGlass", 15.4, 16, 0.6, x, 0.2, -40, C.GLASS, M.Glass, { clear = 0.5 })
		end
		if x ~= -8 then -- the middle one would stand in the shutter bay the stolen car leaves by
			s:box("Mullion", 0.8, 16, 1.2, x + 8, 0, -40, C.CHARCOAL, M.Metal)
		end
	end
	s:step("glass", 15.4, 16, 0.6, -24, 0.2, -40, C.GLASS, M.Glass, { clear = 0.4 })
	local shutter = s:box("Shutter", 15, 16, 0.8, 0, 0, -40, C.STEEL, M.CorrodedMetal, { parent = s.model })
	shutter.Material = M.DiamondPlate
	shutter:SetAttribute("OpensOn", "keys")
	s:box("FrontLintel", 130, H - 16, 2, 0, 16, -40, C.CHARCOAL, M.Metal)
	s:wall("SideWall", -40, 40, -64, 0, H, 1.6, C.WHITE, M.Concrete, true)
	s:wall("SideWall", -40, 40, 64, 0, H, 1.6, C.WHITE, M.Concrete, true)
	s:wall("BackWall", -65, 65, 40, 0, H, 1.6, C.WHITE, M.Concrete, false, { { 48, 6, 9 } })
	s:step("lockpick", 6, 9, 0.8, 48, 0, 40, C.RUST, M.Metal)
	-- A folded roof: three cantilevered planes.
	s:box("Roof", 140, 1.4, 96, 0, H, -4, C.CHARCOAL, M.Metal)
	s:box("RoofPlane", 70, 1, 104, -36, H + 3.4, -8, C.RUST, M.CorrodedMetal, { tilt = CFrame.Angles(0, 0, math.rad(5)) })
	s:box("RoofPlane", 70, 1, 104, 36, H + 3.4, -8, C.RUST, M.CorrodedMetal, { tilt = CFrame.Angles(0, 0, math.rad(-5)) })
	s:neon("RoofEdge", 140, 0.6, 0.6, 0, H + 0.4, -52.4, Color3.fromRGB(255, 120, 60))
	s:sign("CORSO MARINA", 64, 7, 0, H + 8, -46, C.WHITE, C.CHARCOAL)
	-- Turntables and cars. The middle one is the prize.
	local cars = game:GetService("ReplicatedStorage").Assets.Vehicles
	local show = { { "CorsoVento", 0, 2, 0, Color3.fromRGB(232, 92, 32) }, { "CorsoCuneo", -40, 6, 30, Color3.fromRGB(235, 235, 232) }, { "VarroQuaranta", 40, 6, -30, Color3.fromRGB(207, 26, 26) } }
	for i, c in show do
		local x, z = c[2] :: number, c[3] :: number
		s:post("Turntable", 11, 0.4, x, 0, z, C.STEEL, M.Metal)
		s:post("TurntableTop", 10.4, 0.1, x, 0.4, z, C.CHARCOAL, M.SmoothPlastic, { solid = false })
		local car = cars:FindFirstChild(c[1] :: string):Clone()
		car.Name = if i == 1 then "PrizeCar" else "ShowCar"
		car:PivotTo(s.origin * CFrame.new(x, 0.5, z) * CFrame.Angles(0, math.rad(c[4] :: number), 0))
		local base = (car:GetAttribute("Wheelbase") :: number?) or 9.6
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
				d.CanCollide = false
				if d:GetAttribute("Paint") == true then
					d.Color = c[5] :: Color3
				end
			end
		end
		-- Show wheels (real cars get theirs from VehicleFxController).
		local shared = game:GetService("ReplicatedStorage").Shared
		local spec = require(shared.Config.Vehicles)[c[1] :: string]
		for _, fx in { -1, 1 } do
			for _, fz in { -1, 1 } do
				local w = require(shared.Vehicles.Wheels).make(spec)
				w.Name = "ShowWheel"
				w.Anchored = true
				w.CFrame = car:GetPivot() * CFrame.new(fx * (spec.size.X / 2 - spec.wheelInset), spec.wheelRadius, fz * base / 2)
				w.Parent = car
			end
		end
		car.Parent = if i == 1 then s.model else s.decor
		local p = s:panel(12, 6, x, H - 0.4, z, 40)
		p.Name = "Softbox"
	end
	s:step("car", 7, 4, 15, 0, 0.6, 2, C.WHITE, nil, { solid = false, clear = 1 })
	-- Sales desk, key cabinet, lounge.
	s:box("SalesDesk", 14, 3.8, 4, -40, 0, 30, C.WALNUT, M.Wood)
	s:box("SalesTop", 15, 0.3, 5, -40, 3.8, 30, C.WHITE, M.Marble)
	s:step("keys", 5, 6, 1.4, -14, 3, 38.4, C.CHARCOAL, M.Metal)
	for k = 0, 2 do
		s:box("TyreRack", 9, 0.4, 3, 20, 2 + k * 4, 37.6, C.STEEL, M.Metal)
		for j = 0, 2 do
			s:post("Tyre", 1.3, 1.1, 17 + j * 3, 2.4 + k * 4, 37.6, Color3.fromRGB(28, 28, 30), M.Rubber, { solid = false })
		end
	end
	for _, x in { -56, -48 } do
		s:box("LoungeChair", 5, 2, 5, x, 0, -20, C.RUST, M.Leather)
		s:box("LoungeBack", 5, 3, 1.2, x, 1.4, -17, C.RUST, M.Leather)
	end
	for _, x in { -96, -70, 70, 96 } do
		s:palm(x, 0, 30, 22)
		s:planter(x, 0, 60, 16, 6)
		s:lamp(x, 0, -36)
	end
	s:volume(150, 34, 110, 0, -2, -6)
	s:guard(26, 0.3, -24, 0, Vector3.new(-56, 0, 0))
	s:guard(48, 0.3, 26, 0, Vector3.new(0, 0, -34))

	-- The delivery step stands at the garage; ExoticService completes it when the car arrives.
	local g = CFrame.new(-1600, 0.6, -960) * CFrame.Angles(0, math.pi, 0)
	local deliver = s:step("deliver", 26, 10, 34, 0, 0, 0, C.WHITE, nil, { solid = false, clear = 1 })
	deliver.CFrame = g * CFrame.new(0, 5, 4)
	deliver.CanQuery = false
	CollectionService:AddTag(deliver, "CarDelivery")
	return place(s)
end

function BuildSites.garage(): number
	local s = Kit.site("NightHeron", CFrame.new(-1600, 0.6, -960) * CFrame.Angles(0, math.pi, 0))
	local H = 20
	s:box("Slab", 150, 1.6, 110, 0, -1.6, 0, C.CONCRETE, M.Concrete)
	s:box("Drive", 26, 1.6, 90, 0, -1.55, -98, C.ASPHALT, M.Asphalt)
	s:wall("BackWall", -40, 40, 30, 0, H, 1.6, Color3.fromRGB(134, 82, 66), M.Brick, false)
	s:wall("SideWall", -24, 30, -40, 0, H, 1.6, Color3.fromRGB(134, 82, 66), M.Brick, true, { { 6, 5, 9 } })
	s:wall("SideWall", -24, 30, 40, 0, H, 1.6, Color3.fromRGB(134, 82, 66), M.Brick, true)
	s:wall("FrontWall", -40, 40, -24, 0, H, 1.6, Color3.fromRGB(134, 82, 66), M.Brick, false, { { 0, 30, 14 } })
	s:box("Roof", 84, 1.2, 58, 0, H, 3, C.STEEL, M.CorrodedMetal)
	for k = -1, 1 do
		s:box("Skylight", 14, 2, 30, k * 24, H + 1.2, 3, C.GLASS, M.Glass, { clear = 0.3 })
	end
	s:box("DropZone", 26, 0.1, 34, 0, 0, 4, Color3.fromRGB(214, 160, 44), M.Concrete, { solid = false })
	s:box("DropZoneInner", 24, 0.12, 32, 0, 0, 4, C.CONCRETE, M.Concrete, { solid = false })
	for _, side in { -1, 1 } do
		s:post("LiftPost", 0.7, 12, side * 15, 0, 14, Color3.fromRGB(196, 60, 48), M.Metal)
		s:box("Workbench", 5, 3.6, 24, side * 35, 0, 8, C.WALNUT, M.WoodPlanks)
		s:box("ToolBoard", 0.4, 6, 22, side * 38.6, 5, 8, C.CHARCOAL, M.Metal, { solid = false })
		for k = 0, 3 do
			s:post("TyreStack", 1.5, 4, side * 30, 0, -14 + k * 3.4, Color3.fromRGB(28, 28, 30), M.Rubber)
		end
		s:panel(3, 16, side * 14, H - 0.4, 4, 34)
	end
	s:sign("NIGHT HERON GARAGE", 46, 4.6, 0, 15, -25.4, Color3.fromRGB(196, 170, 255), C.CHARCOAL)
	s:neon("SignTube", 47, 0.4, 0.4, 0, 14.4, -25.8, Color3.fromRGB(150, 110, 230))
	for k = 0, 5 do
		s:box("Container", 9, 9, 24, -62 + (k % 2) * 0.6, (k // 3) * 9, -28 + (k % 3) * 27, if k % 2 == 0 then C.TEAL else C.RUST, M.CorrodedMetal)
	end
	s:lamp(48, 0, -36)
	s:lamp(-48, 0, -48)
	return place(s)
end

function BuildSites.airfield(): number
	local ORIGIN = CFrame.new(-1580, 0.6, 680)
	local field = Kit.site("PelicanField", ORIGIN)
	local f = field
	-- Runway 17/35 with markings and edge lights.
	f:box("Runway", 84, 1.6, 1100, -150, -1.5, 0, C.ASPHALT, M.Asphalt)
	for z = -500, 500, 40 do
		f:box("CentreLine", 1.6, 0.05, 22, -150, 0.1, z, C.WHITE, M.SmoothPlastic, { solid = false })
		for _, x in { -194, -106 } do
			local l = f:box("EdgeLight", 0.8, 0.8, 0.8, x, 0, z, C.WARM, M.SmoothPlastic, { solid = false })
			l:SetAttribute("DayColor", C.WARM)
			CollectionService:AddTag(l, "NightNeon")
		end
	end
	for _, e in { -1, 1 } do
		for k = -4, 4 do
			if k ~= 0 then
				f:box("Threshold", 4, 0.05, 34, -150 + k * 8.4, 0.1, e * 526, C.WHITE, M.SmoothPlastic, { solid = false })
			end
		end
		f:box("Taxiway", 60, 1.6, 34, -80, -1.52, e * 300, C.ASPHALT, M.Asphalt)
	end
	f:box("Taxiway", 34, 1.6, 760, -58, -1.52, 0, C.ASPHALT, M.Asphalt)
	f:box("TaxiLine", 0.8, 0.05, 740, -58, 0.09, 0, C.GOLD, M.SmoothPlastic, { solid = false })
	f:box("Apron", 260, 1.6, 720, 92, -1.6, 0, C.CONCRETE, M.Concrete)
	-- Access road from Route 9 (world z = 30).
	f:box("AccessRoad", 32, 1.6, 296, 150, -1.55, -505, C.ASPHALT, M.Asphalt)
	for z = -630, -390, 40 do
		f:box("RoadLine", 0.6, 0.05, 18, 150, 0.06, z, C.WHITE, M.SmoothPlastic, { solid = false })
		f:palm(128, -1, z, 22)
	end
	f:sign("PELICAN FIELD", 44, 7, 112, 5, -620, C.WHITE, C.TEAL, 0)
	-- Terminal: long glazed hall under a curved-look roof of three planes, with a tower.
	local T = 250
	f:box("TerminalBase", 70, 4, 190, 170, 0, T, C.CREAM, M.Concrete)
	f:box("TerminalGlass", 66, 18, 186, 170, 4, T, C.TEAL, M.Glass, { clear = 0.15 })
	for z = -90, 90, 15 do
		f:box("TerminalRib", 74, 22, 1.4, 170, 0, T + z, C.WHITE, M.Metal)
	end
	for k = -1, 1 do
		f:box("TerminalRoof", 30, 1.6, 200, 170 + k * 27, 22 + (1 - math.abs(k)) * 3.4, T, C.WHITE, M.Metal, { tilt = CFrame.Angles(0, 0, math.rad(-k * 13)) })
	end
	f:sign("VERANO AIR TERMINAL", 90, 6, 133, 24, T, C.WHITE, C.TEAL, 90)
	f:box("TowerShaft", 16, 86, 16, 180, 0, 110, C.CREAM, M.Concrete)
	f:post("TowerCab", 14, 12, 180, 86, 110, C.TEAL, M.Glass, { clear = 0.2 })
	f:post("TowerSill", 15, 2, 180, 84, 110, C.WHITE, M.Metal)
	f:post("TowerRoof", 16, 2, 180, 98, 110, C.WHITE, M.Metal)
	f:post("TowerMast", 0.5, 22, 180, 100, 110, C.STEEL, M.Metal)
	-- Parked light aircraft.
	for k = 0, 3 do
		local x, z = 60, 150 + k * 62
		local tint = ({ C.RUST, C.TEAL, C.GOLD, Color3.fromRGB(60, 84, 140) })[k + 1]
		f:box("PlaneBody", 26, 4.4, 4.2, x, 2.4, z, C.WHITE, M.SmoothPlastic)
		f:box("PlaneStripe", 26.2, 0.7, 4.3, x, 4, z, tint, M.SmoothPlastic, { solid = false })
		f:box("PlaneCabin", 8, 2.2, 3.8, x - 4, 6, z, C.GLASS, M.Glass, { clear = 0.3 })
		f:box("PlaneWing", 5, 0.5, 38, x - 3, 8, z, C.WHITE, M.SmoothPlastic)
		f:box("PlaneTail", 3.6, 6, 0.5, x + 11.5, 6, z, tint, M.SmoothPlastic)
		f:box("PlaneTailWing", 3, 0.4, 13, x + 11.5, 6, z, C.WHITE, M.SmoothPlastic)
		f:box("PlaneProp", 0.3, 8, 0.7, x - 13.4, 0.8, z, C.CHARCOAL, M.Metal, { solid = false })
		for _, w in { { -7, 0 }, { 2, -3 }, { 2, 3 } } do
			f:post("PlaneGear", 0.4, 2.6, x + w[1], 0, z + w[2], C.CHARCOAL, M.Metal, { solid = false })
		end
	end
	-- Helipad: where the train extraction lands.
	f:post("HelipadBase", 26, 0.3, 20, 0, 330, C.CHARCOAL, M.Asphalt)
	f:post("HelipadRing", 22, 0.32, 20, 0, 330, C.GOLD, M.SmoothPlastic, { solid = false })
	f:post("HelipadDisc", 20.5, 0.34, 20, 0, 330, C.CHARCOAL, M.Asphalt, { solid = false })
	f:box("HelipadH", 2.4, 0.36, 16, 15, 0, 330, C.WHITE, M.SmoothPlastic, { solid = false })
	f:box("HelipadH", 2.4, 0.36, 16, 25, 0, 330, C.WHITE, M.SmoothPlastic, { solid = false })
	f:box("HelipadH", 8, 0.36, 2.4, 20, 0, 330, C.WHITE, M.SmoothPlastic, { solid = false })
	local drop = f:box("ExtractionPad", 4, 0.2, 4, 20, 0.4, 330, C.WHITE, nil, { solid = false, clear = 1 })
	CollectionService:AddTag(drop, "ExtractionPad")
	f:post("WindsockPole", 0.4, 16, -90, 0, -200, C.STEEL, M.Metal)
	f:box("Windsock", 8, 2, 2, -86, 14, -200, Color3.fromRGB(236, 120, 40), M.Fabric, { solid = false })
	place(f)

	-- The secure cargo compound: front (its gate) faces the access road, local -Z = world -Z.
	local s = Kit.site("PelicanCargo", ORIGIN * CFrame.new(100, 0, -190), "Airport", "PELICAN FIELD CARGO")
	local W, D = 116, 150 -- half sizes
	local function mesh(alongZ: boolean, at: number, a: number, b: number, skip: { number }?)
		local gaps = {}
		if skip then
			table.insert(gaps, { skip[1], skip[2], 10 })
		end
		s:wall("FenceMesh", a, b, at, 0, 10, 0.3, C.STEEL, M.DiamondPlate, alongZ, gaps, 0.55)
		for p = a, b, 14 do
			if alongZ then
				s:post("FencePost", 0.35, 11.5, at, 0, p, C.STEEL, M.Metal)
			else
				s:post("FencePost", 0.35, 11.5, p, 0, at, C.STEEL, M.Metal)
			end
		end
	end
	mesh(false, -D, -W, W, { 50, 28 })
	mesh(false, D, -W, W)
	mesh(true, -W, -D, D, { 60, 10 })
	mesh(true, W, -D, D)
	s:step("fence", 0.4, 10, 10, -W, 0, 60, C.STEEL, M.DiamondPlate, { clear = 0.4 })
	s:step("barrier", 28, 1, 1, 50, 3.4, -D, Color3.fromRGB(214, 60, 48), M.Metal)
	s:box("Guardhouse", 10, 10, 10, 74, 0, -D + 8, C.CREAM, M.Concrete)
	s:box("GuardhouseGlass", 10.2, 4, 10.2, 74, 4, -D + 8, C.GLASS, M.Glass, { solid = false, clear = 0.2 })
	s:box("GuardhouseRoof", 13, 0.8, 13, 74, 10, -D + 8, C.CHARCOAL, M.Metal)
	-- Hangar at the back, open to the front, with the office on its right.
	local HZ, HH = 92, 42
	s:wall("HangarSide", 40, 146, -78, 0, HH, 2, C.STEEL, M.CorrodedMetal, true)
	s:wall("HangarSide", 40, 146, 78, 0, HH, 2, C.STEEL, M.CorrodedMetal, true)
	s:wall("HangarBack", -78, 78, 146, 0, HH, 2, C.STEEL, M.CorrodedMetal, false)
	s:box("HangarLintel", 158, 8, 2, 0, HH - 8, 40, C.TEAL, M.Metal)
	for k = -1, 1, 2 do
		s:box("HangarRoof", 82, 1.6, 112, k * 39.6, HH + 3.4, HZ + 1, C.STEEL, M.CorrodedMetal, { tilt = CFrame.Angles(0, 0, math.rad(-k * 6)) })
		s:box("HangarDoor", 26, HH - 8, 1.4, k * 64, 0, 38.6, C.TEAL, M.Metal)
	end
	for z = 48, 140, 18 do
		s:box("Truss", 154, 1.6, 1.4, 0, HH - 3, z, C.CHARCOAL, M.Metal, { solid = false })
	end
	s:box("HangarFloor", 154, 0.12, 106, 0, 0, HZ + 1, Color3.fromRGB(136, 140, 142), M.Concrete)
	s:sign("PELICAN CARGO", 60, 6, 0, HH - 7, 38.4, C.WHITE)
	for _, x in { -40, 0, 40 } do
		s:panel(6, 30, x, HH - 4, HZ, 56)
	end
	s:wall("OfficeWall", 104, 145, 48, 0, 13, 1, C.CREAM, M.Plaster, true, { { 112, 6, 9 } })
	s:wall("OfficeWall", 48, 77, 104, 0, 13, 1, C.CREAM, M.Plaster, false)
	s:box("OfficeRoof", 30, 0.8, 42, 62.5, 13, 125, C.CREAM, M.Plaster)
	s:box("OfficeDesk", 5, 3.4, 14, 68, 0, 126, C.WALNUT, M.Wood)
	s:step("manifest", 0.6, 2.8, 4.4, 68, 3.4, 126, Color3.fromRGB(96, 170, 190), M.Neon, { solid = false })
	s:panel(4, 12, 62, 12.6, 124, 24)
	for k = 0, 8 do
		local size = 6 + (k % 3)
		s:box("FreightBox", size, size, size, -66 + (k % 3) * 9, 0, 118 + (k // 3) * 9.5, if k % 2 == 0 then C.WALNUT else Color3.fromRGB(150, 122, 84), M.WoodPlanks, { yaw = (k * 13) % 20 - 10 })
	end
	-- The cargo plane: nose to -Z, hollow hold, ramp down at the tail (towards the hangar).
	local PX = -24
	local BODY = Color3.fromRGB(226, 228, 228)
	s:box("HoldFloor", 17, 1, 92, PX, 6, -46, C.STEEL, M.DiamondPlate)
	s:box("HoldKeel", 14, 2.6, 88, PX, 3.6, -46, C.TEAL, M.Metal)
	for _, side in { -1, 1 } do
		s:box("HoldWall", 1, 12, 92, PX + side * 9, 6.6, -46, BODY, M.Metal)
		s:box("HoldShoulder", 1, 7, 92, PX + side * 6.6, 17, -46, BODY, M.Metal, { tilt = CFrame.Angles(0, 0, math.rad(side * 48)) })
		s:box("Cheatline", 0.2, 1.4, 92, PX + side * 9.6, 12, -46, C.TEAL, M.SmoothPlastic, { solid = false })
		s:box("Wing", 78, 1.8, 17, PX + side * 46, 21.6, -48, BODY, M.Metal, { tilt = CFrame.Angles(0, math.rad(-side * 9), 0) })
		for e = 1, 2 do
			local ex = PX + side * (18 + e * 17)
			s:box("Engine", 5.4, 5.4, 15, ex, 16.4, -56 + e * 3, C.TEAL, M.Metal)
			s:box("Propeller", 17, 1.1, 0.4, ex, 18.6, -64.2 + e * 3, C.CHARCOAL, M.Metal, { solid = false, tilt = CFrame.Angles(0, 0, e * 0.7) })
			s:box("Propeller", 1.1, 17, 0.4, ex, 10.7, -64.2 + e * 3, C.CHARCOAL, M.Metal, { solid = false, tilt = CFrame.Angles(0, 0, e * 0.7) })
		end
		s:box("TailWing", 26, 1.2, 9, PX + side * 14, 40, 2, BODY, M.Metal)
		s:box("GearPod", 4.6, 5, 22, PX + side * 11, 2, -42, C.TEAL, M.Metal)
		for k = 0, 2 do
			local wheel = s:box("GearWheel", 2, 4.4, 4.4, PX + side * 11, 0, -50 + k * 7, Color3.fromRGB(28, 28, 30), M.Rubber)
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	s:box("HoldRoof", 10, 1, 92, PX, 21.6, -46, BODY, M.Metal)
	s:box("Bulkhead", 17, 14, 1, PX, 7, -91, BODY, M.Metal)
	s:box("NoseUpper", 15, 9, 13, PX, 11, -98, BODY, M.Metal)
	s:box("NoseLower", 13, 6, 18, PX, 5, -100, C.TEAL, M.Metal)
	s:box("NoseTip", 9, 6, 8, PX, 6.4, -111, BODY, M.Metal)
	s:box("CockpitGlass", 13.4, 3.4, 6, PX, 15.4, -103, Color3.fromRGB(36, 46, 56), M.Glass, { clear = 0.15 })
	s:box("NoseGear", 2.4, 5, 2.4, PX, 0, -98, C.CHARCOAL, M.Metal)
	s:box("TailBoom", 11, 5, 26, PX, 20, 10, BODY, M.Metal, { tilt = CFrame.Angles(math.rad(-10), 0, 0) })
	s:box("TailFin", 1.6, 24, 14, PX, 22, 8, C.TEAL, M.Metal)
	s:box("Ramp", 16, 0.8, 21, PX, 2.9, 9.4, C.STEEL, M.DiamondPlate, { tilt = CFrame.Angles(math.rad(19.5), 0, 0) })
	for z = -84, -8, 19 do
		s:box("HoldRib", 16.8, 0.5, 0.8, PX, 20.4, z, C.CHARCOAL, M.Metal, { solid = false })
		s:panel(1.4, 5, PX, 20, z + 9, if z % 2 == 0 then 24 else nil)
	end
	for k = 0, 5 do
		local x, z = PX + (if k % 2 == 0 then -4.6 else 4.6), -80 + (k // 2) * 22
		s:box("Pallet", 6, 0.6, 7, x, 7, z, C.WALNUT, M.WoodPlanks)
		s:step("crate", 5, 3, 6, x, 7.6, z, C.GOLD, M.Foil)
	end
	for _, p in { { 20, -110 }, { 88, -40 }, { -90, -110 } } do
		s:box("TugBody", 7, 3.6, 12, p[1], 1, p[2], C.GOLD, M.Metal)
		s:box("TugCab", 6, 3.4, 5, p[1], 4.6, p[2] + 2, C.CHARCOAL, M.Metal)
		for k = 1, 2 do
			s:box("BaggageCart", 6, 3.6, 9, p[1], 0.8, p[2] + 2 + k * 13, C.STEEL, M.Metal)
		end
	end
	for _, p in { { -100, -134 }, { 100, -100 }, { -100, 20 }, { 100, 30 } } do
		s:lamp(p[1], 0, p[2])
	end
	s:volume(W * 2 + 24, 70, D * 2 + 24, 0, -2, 0)
	s:guard(40, 0.3, -130, 0, Vector3.new(-50, 0, 0))
	s:guard(-60, 0.3, 20, 90, Vector3.new(0, 0, -70))
	s:guard(PX, 0.3, 28, 180, Vector3.new(30, 0, 0))
	s:guard(40, 0.3, 80, 0, Vector3.new(-60, 0, 0))
	s:guard(60, 0.3, 116, 90, nil)
	return place(s) + f.count
end

return BuildSites
