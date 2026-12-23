--!strict
-- Studio tool: Halcyon Tower, the watch collection heist. Run any time (it replaces the earlier copy), then save:
--   require(game.ServerStorage.Tools.BuildHalcyon).build()
-- A 359-stud tower in the middle of downtown block 3_3 (BuildDistricts keeps that square free): a solid lower shaft,
-- one hollow penthouse floor with glass walls, and a solid cap that carries the roof. The outside look is the kit
-- model HR_Halcyon. All positions are in the tower's own space (Y from its centre).

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local BuildHalcyon = {}

local FLOOR, CEILING = 118, 142 -- the hollow level
local HALF = 75

local WALNUT = Color3.fromRGB(86, 58, 40)
local BRASS = Color3.fromRGB(190, 152, 84)
local CREAM = Color3.fromRGB(226, 218, 202)
local CHARCOAL = Color3.fromRGB(44, 46, 52)
local GREEN = Color3.fromRGB(48, 74, 62)
local TINT = Color3.fromRGB(150, 178, 190)

function BuildHalcyon.build(): { [string]: any }
	local map = Workspace:FindFirstChild("Map") :: any
	local old = map.Robberies:FindFirstChild("HalcyonTower")
	if old then
		old:Destroy()
	end
	old = map.HeistSites:FindFirstChild("HalcyonDecor")
	if old then
		old:Destroy()
	end
	local top = 179.5
	local origin = CFrame.new(198, 0.61 + top, 198)

	local site = Instance.new("Model")
	site.Name = "HalcyonTower"
	site:SetAttribute("RobberyId", "HalcyonTower")
	site:SetAttribute("Kind", "Watches")
	site:SetAttribute("Label", "HALCYON TOWER")
	local decor = Instance.new("Model")
	decor.Name = "HalcyonDecor"
	decor.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

	local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, collide: boolean?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = size
		p.CFrame = origin * cf
		p.Color = color
		p.Material = if material == Enum.Material.Glass or material == Enum.Material.Neon then material else Enum.Material.SmoothPlastic
		p.CanCollide = collide ~= false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end
	local function box(name: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material, collide: boolean?): Part
		return part(decor, name, Vector3.new(w, h, d), CFrame.new(x, FLOOR + y + h / 2, z), color, material, collide)
	end

	part(decor, "Shaft", Vector3.new(HALF * 2, FLOOR + top, HALF * 2), CFrame.new(0, (FLOOR - top) / 2, 0), Color3.fromRGB(38, 52, 84), Enum.Material.SmoothPlastic)
	part(decor, "Cap", Vector3.new(HALF * 2, top - CEILING, HALF * 2), CFrame.new(0, (top + CEILING) / 2, 0), Color3.fromRGB(38, 52, 84), Enum.Material.SmoothPlastic)

	local rise = CEILING - FLOOR
	-- Glass walls. The front (-Z) keeps a 16-stud bay in the middle for the two entry windows.
	local function glass(w: number, d: number, x: number, z: number)
		box("Glass", w, rise, d, x, 0, z, TINT, Enum.Material.Glass).Transparency = 0.45
	end
	glass(HALF - 8, 0.6, -(HALF + 8) / 2, -HALF + 0.5)
	glass(HALF - 8, 0.6, (HALF + 8) / 2, -HALF + 0.5)
	glass(HALF * 2, 0.6, 0, HALF - 0.5)
	glass(0.6, HALF * 2, -HALF + 0.5, 0)
	glass(0.6, HALF * 2, HALF - 0.5, 0)
	for k = -4, 4 do
		if k ~= 0 then
			for _, z in { -HALF + 1, HALF - 1 } do
				box("Mullion", 0.8, rise, 1.4, k * 16, 0, z, CHARCOAL, Enum.Material.Metal)
			end
		end
		for _, x in { -HALF + 1, HALF - 1 } do
			box("Mullion", 1.4, rise, 0.8, x, 0, k * 16, CHARCOAL, Enum.Material.Metal)
		end
	end
	-- The entry bay: a frame, a lintel, and two panes that are robbery steps.
	for _, x in { -8, 0, 8 } do
		box("BayFrame", 0.8, 14, 1.4, x, 0, -HALF + 0.5, BRASS, Enum.Material.Metal)
	end
	box("BayLintel", 16, rise - 14, 0.8, 0, 14, -HALF + 0.5, TINT, Enum.Material.Glass).Transparency = 0.45
	local function stepPart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, step: string, index: number): Part
		local p = part(site, name, size, cf, color, material)
		p:SetAttribute("Step", step)
		p:SetAttribute("Index", index)
		CollectionService:AddTag(p, "RobberyStep")
		return p
	end
	local index = 0
	for _, pane in { { "cut", -4 }, { "kick", 4 } } do
		index += 1
		local p = stepPart("EntryWindow", Vector3.new(7.2, 14, 0.5), CFrame.new(pane[2] :: number, FLOOR + 7, -HALF + 0.5), Color3.fromRGB(170, 200, 214), Enum.Material.Glass, pane[1] :: string, index)
		p.Transparency = 0.35
		p:SetAttribute("EntryWindow", true)
	end

	-- Shell of the level: floor finish, ceiling, and the wall between the office (front) and the lift lobby (back).
	box("FloorOffice", HALF * 2 - 2, 0.2, 90, 0, 0, -29, WALNUT, Enum.Material.WoodPlanks)
	box("FloorLobby", HALF * 2 - 2, 0.2, 57, 0, 0, 45, CREAM, Enum.Material.Marble)
	box("Ceiling", HALF * 2 - 2, 0.4, HALF * 2 - 2, 0, rise - 0.4, 0, CREAM, Enum.Material.SmoothPlastic)
	box("Partition", 65, rise, 1.6, -41.5, 0, 16, GREEN, Enum.Material.Fabric)
	box("Partition", 65, rise, 1.6, 41.5, 0, 16, GREEN, Enum.Material.Fabric)
	box("PartitionLintel", 18, rise - 13, 1.6, 0, 13, 16, WALNUT, Enum.Material.Wood)
	for _, x in { -48, 48 } do
		box("Column", 5, rise, 5, x, 0, -30, CREAM, Enum.Material.Marble)
		box("ColumnFoot", 6, 1, 6, x, 0, -30, BRASS, Enum.Material.Metal)
	end
	for x = -56, 56, 28 do
		for _, z in { -56, -26, 4, 42 } do
			local lamp = box("Downlight", 4, 0.3, 4, x, rise - 0.7, z, Color3.fromRGB(255, 232, 196), Enum.Material.Neon, false)
			if (x + 56) % 56 == 0 then
				local l = Instance.new("PointLight")
				l.Range, l.Brightness, l.Color, l.Shadows = 34, 0.9, Color3.fromRGB(255, 224, 184), false
				l.Parent = lamp
			end
		end
	end

	-- The collector's desk, seating, shelves and art.
	box("Rug", 44, 0.1, 30, 0, 0.2, -20, Color3.fromRGB(112, 44, 40), Enum.Material.Fabric, false)
	box("DeskTop", 18, 0.6, 7, 0, 3.4, -8, WALNUT, Enum.Material.Wood)
	box("DeskSide", 1, 3.4, 6.4, -8, 0, -8, WALNUT, Enum.Material.Wood)
	box("DeskSide", 1, 3.4, 6.4, 8, 0, -8, WALNUT, Enum.Material.Wood)
	box("DeskFront", 15, 2.6, 0.5, 0, 0.8, -10.8, WALNUT, Enum.Material.Wood)
	box("Screen", 5, 3, 0.3, 3, 4.4, -7, CHARCOAL, Enum.Material.SmoothPlastic)
	box("ChairSeat", 3.4, 0.8, 3.4, 0, 1.8, -2, CHARCOAL, Enum.Material.Leather)
	box("ChairBack", 3.4, 4.4, 0.8, 0, 2.6, -0.4, CHARCOAL, Enum.Material.Leather)
	box("ChairPost", 0.6, 1.8, 0.6, 0, 0, -2, BRASS, Enum.Material.Metal)
	for _, side in { -1, 1 } do
		box("SofaSeat", 5, 2, 16, side * 30, 0.4, -20, GREEN, Enum.Material.Fabric)
		box("SofaBack", 1.4, 3, 16, side * 33, 1.6, -20, GREEN, Enum.Material.Fabric)
		box("SideTable", 3, 2, 3, side * 30, 0, -32, BRASS, Enum.Material.Metal)
		box("Shelf", 30, 14, 2.4, side * 50, 0, 13.8, WALNUT, Enum.Material.Wood)
		for row = 0, 3 do
			for k = 0, 5 do
				local hue = ((row * 6 + k) * 37 % 100) / 100
				box("Books", 3.6, 2, 0.8, side * 50 - 11.5 + k * 4.6, 1 + row * 3.2, 12.3, Color3.fromHSV(0.02 + hue * 0.12, 0.45, 0.35 + hue * 0.3), Enum.Material.Fabric, false)
			end
		end
		-- Abstract panels in the lobby.
		box("ArtFrame", 16, 10, 0.5, side * 40, 6, 17.4, BRASS, Enum.Material.Metal, false)
		box("ArtField", 15, 9, 0.3, side * 40, 6.5, 17.8, Color3.fromRGB(228, 214, 186), Enum.Material.SmoothPlastic, false)
		box("ArtShape", 6, 7, 0.2, side * 40 - 2, 7.5, 18, if side < 0 then Color3.fromRGB(196, 96, 62) else Color3.fromRGB(52, 96, 116), Enum.Material.SmoothPlastic, false)
		box("ArtShape", 5, 3, 0.2, side * 40 + 4, 8, 18, CHARCOAL, Enum.Material.SmoothPlastic, false)
		box("PlantPot", 4, 3, 4, side * 66, 0, -66, CHARCOAL, Enum.Material.Slate)
		for k = 0, 4 do
			local a = k / 5 * math.pi * 2
			part(decor, "Leaf", Vector3.new(1.4, 8, 0.3), CFrame.new(side * 66 + math.cos(a) * 1.6, FLOOR + 6.5, -66 + math.sin(a) * 1.6) * CFrame.Angles(math.sin(a) * 0.4, a, -math.cos(a) * 0.4), Color3.fromRGB(62, 108, 66), Enum.Material.Grass, false)
		end
	end

	-- Watch cabinets: two rows of six lit plinths, one watch each.
	for _, side in { -1, 1 } do
		for k = 0, 5 do
			index += 1
			local x, z = side * 58, -62 + k * 12
			box("Plinth", 4, 3.4, 4, x, 0, z, CHARCOAL, Enum.Material.Marble)
			box("PlinthTrim", 4.2, 0.2, 4.2, x, 3.4, z, BRASS, Enum.Material.Metal)
			box("Cushion", 1.8, 0.6, 1.8, x, 3.6, z, CREAM, Enum.Material.Fabric, false)
			box("Case", 3.6, 2.6, 3.6, x, 3.6, z, TINT, Enum.Material.Glass, false).Transparency = 0.75
			local metal = if k % 3 == 0 then BRASS elseif k % 3 == 1 then Color3.fromRGB(196, 200, 206) else Color3.fromRGB(176, 118, 92)
			local dial = stepPart("Watch", Vector3.new(0.3, 1.1, 1.1), CFrame.new(x, FLOOR + 4.4, z) * CFrame.Angles(0, 0, math.rad(90)), metal, Enum.Material.Metal, "watch", index)
			dial.Shape = Enum.PartType.Cylinder
			dial.CanCollide = false
			if k % 2 == 0 then
				local l = Instance.new("PointLight")
				l.Range, l.Brightness, l.Color, l.Shadows = 9, 1.4, Color3.fromRGB(255, 238, 210), false
				l.Parent = dial
			end
		end
	end
	index += 1
	stepPart("Safe", Vector3.new(6, 7, 4), CFrame.new(20, FLOOR + 3.7, 13), Color3.fromRGB(70, 74, 80), Enum.Material.DiamondPlate, "safe", index)
	part(decor, "SafeDial", Vector3.new(0.4, 1.6, 1.6), CFrame.new(20, FLOOR + 4.4, 10.8) * CFrame.Angles(0, math.rad(90), 0), BRASS, Enum.Material.Metal, false).Shape = Enum.PartType.Cylinder

	-- Volume: the whole level plus the strip outside the windows where a climber hangs.
	local volume = part(site, "Volume", Vector3.new(HALF * 2, rise + 4, HALF * 2 + 12), CFrame.new(0, FLOOR + rise / 2, -6), CREAM, Enum.Material.SmoothPlastic, false)
	volume.Transparency = 1
	volume.CanQuery = false
	volume.CanTouch = false
	CollectionService:AddTag(volume, "RobberyVolume")

	local function guardPost(x: number, z: number, yaw: number, patrol: Vector3)
		local p = part(site, "GuardPost", Vector3.new(2, 0.2, 2), CFrame.new(x, FLOOR + 0.4, z) * CFrame.Angles(0, math.rad(yaw), 0), CREAM, Enum.Material.SmoothPlastic, false)
		p.Transparency = 1
		p.CanQuery = false
		p:SetAttribute("Patrol", patrol)
		CollectionService:AddTag(p, "GuardPost")
	end
	guardPost(-30, 40, 0, Vector3.new(60, 0, 0))
	guardPost(0, 30, 0, Vector3.new(0, 0, -20))
	guardPost(42, -50, 90, Vector3.new(0, 0, 40))

	-- Lifts: street -> roof, and penthouse lobby -> street. A lift door's front is where riders step out.
	local function lift(name: string, id: string, to: string?, label: string, cf: CFrame)
		local door = part(site, name, Vector3.new(8, 10, 1), cf, Color3.fromRGB(150, 154, 160), Enum.Material.Metal)
		door:SetAttribute("LiftId", id)
		door:SetAttribute("To", to)
		door:SetAttribute("Label", label)
		CollectionService:AddTag(door, "Lift")
		part(decor, "LiftSeam", Vector3.new(0.15, 10, 1.1), cf, CHARCOAL, Enum.Material.Metal, false)
		part(decor, "LiftFrame", Vector3.new(10, 1, 1.6), cf * CFrame.new(0, 5.5, 0), BRASS, Enum.Material.Metal, false)
	end
	local ground = -top
	lift("ServiceLift", "halcyon_street", "halcyon_roof", "Service lift to the roof", CFrame.new(0, ground + 5, HALF + 5) * CFrame.Angles(0, math.pi, 0))
	part(decor, "RoofHut", Vector3.new(14, 12, 10), CFrame.new(52, top + 6, 50), CREAM, Enum.Material.Concrete)
	lift("RoofLift", "halcyon_roof", "halcyon_street", "Ride down to the street", CFrame.new(52, top + 5, 44.4))
	lift("LobbyLift", "halcyon_lobby", "halcyon_street", "Escape to the street", CFrame.new(0, FLOOR + 5.2, HALF - 3))

	-- The roof edge: a davit arm over each entry window, and the rope anchor between them.
	local crownTop = top + 3
	local anchor = part(site, "RappelAnchor", Vector3.new(3, 3, 3), CFrame.new(0, crownTop + 1.5, -HALF + 1), Color3.fromRGB(214, 150, 40), Enum.Material.Metal)
	anchor:SetAttribute("Drop", crownTop + 1.5 - (FLOOR + 4))
	anchor:SetAttribute("Out", 4)
	anchor:SetAttribute("SwingIn", 11)
	CollectionService:AddTag(anchor, "RappelAnchor")
	for _, x in { -3, 3 } do
		part(decor, "DavitPost", Vector3.new(0.8, 7, 0.8), CFrame.new(x, crownTop + 3.5, -HALF + 2), CHARCOAL, Enum.Material.Metal)
		part(decor, "DavitArm", Vector3.new(0.8, 0.8, 9), CFrame.new(x, crownTop + 7, -HALF - 1), CHARCOAL, Enum.Material.Metal, false)
	end
	part(decor, "RoofStep", Vector3.new(12, 1.6, 6), CFrame.new(0, top + 0.8, -HALF + 6), CHARCOAL, Enum.Material.DiamondPlate)

	decor.Parent = map.HeistSites
	site.PrimaryPart = volume
	CollectionService:AddTag(site, "Robbery")
	site.Parent = map.Robberies
	return { steps = index, street = tostring((origin * CFrame.new(0, ground, HALF + 14)).Position) }
end

return BuildHalcyon
