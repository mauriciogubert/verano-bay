--!strict
-- Studio tool: Halcyon Tower, the watch collection heist. Run any time (it replaces the earlier copy), then save:
--   require(game.ServerStorage.Tools.BuildHalcyon).build()
-- A 359-stud tower in the middle of downtown block 3_3 (BuildDistricts keeps that square free): a solid lower shaft,
-- one hollow penthouse floor with glass walls, and a solid cap that carries the roof. The outside look is the kit
-- model HR_Halcyon (Kit_Heroes.install puts it back after this ran); the lobby and the penthouse are Kit_Halcyon's. All positions are in the tower's own space (Y from its centre).

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local SiteKit = require(script.Parent.SiteKit)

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

	-- The shaft, hollow at the bottom of its front for the lobby (heights from the ground up).
	local function shaft(x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, color: Color3?)
		part(decor, "Shaft", Vector3.new(x1 - x0, y1 - y0, z1 - z0), CFrame.new((x0 + x1) / 2, (y0 + y1) / 2 - top, (z0 + z1) / 2), color or Color3.fromRGB(38, 52, 84), Enum.Material.SmoothPlastic)
	end
	local tall = FLOOR + top
	shaft(-HALF, HALF, 0, tall, -13.9, HALF)
	shaft(-HALF, -40.1, 0, tall, -HALF, -13.9)
	shaft(40.1, HALF, 0, tall, -HALF, -13.9)
	shaft(-40.1, 40.1, 25.8, tall, -74.1, -13.9)
	shaft(-40.1, 40.1, 24.3, tall, -HALF, -74.1)
	shaft(-40.1, -24.9, 0, 24.3, -HALF, -74.1)
	shaft(24.9, 40.1, 0, 24.3, -HALF, -74.1)
	shaft(-24.9, 24.9, 20.4, 24.3, -HALF, -74.1)
	shaft(-40.1, 40.1, 0, 0.14, -HALF, -13.9, CREAM)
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

	-- The rooms.
	local rooms = Instance.new("Model")
	rooms.Name = "HalcyonRooms"
	local suite = SiteKit.new(rooms, origin * CFrame.new(0, FLOOR, 0))
	suite:part("Floor", Vector3.new(HALF * 2 - 2, 0.2, HALF * 2 - 2), CFrame.new(0, 0.1, 0), WALNUT)
	suite:kit("HL_Suite")
	for _, x in { -41.4, 41.4 } do
		suite:block(Vector3.new(64.8, rise, 1.6), CFrame.new(x, rise / 2, 16))
	end
	suite:block(Vector3.new(18, rise - 13, 1.6), CFrame.new(0, (rise + 13) / 2, 16))
	for _, x in { -44, 44 } do -- the columns of the galleries
		for _, z in { -60, -38, -16, 6 } do
			suite:block(Vector3.new(2.7, rise, 2.7), CFrame.new(x, rise / 2, z))
		end
	end
	for x = -60, 60, 30 do
		for _, z in { -58, -34, -8, 34, 60 } do
			suite:light(x, rise - 7, z, 40, 0.4, SiteKit.WARM)
		end
	end
	suite:light(0, 14, -36, 36, 0.35)
	suite:light(-27.2, 4, 9, 20, 0.9, Color3.fromRGB(255, 150, 70))
	suite:light(34.6, 9, 9, 18, 0.5)

	-- The collection: two rows of six cabinets, a watch in each.
	for _, side in { -1, 1 } do
		for k = 0, 5 do
			index += 1
			local at = CFrame.new(side * 58, 0.2, -62 + k * 12) * CFrame.Angles(0, math.rad(90 * side), 0)
			suite:kit("HL_Cabinet", at)
			local watch = suite:kit("HL_Watch" .. (index % 6 + 1), CFrame.new())
			watch:ScaleTo(1.4)
			watch:PivotTo(suite.origin * at * CFrame.new(0, 4.75, -0.9) * CFrame.Angles(math.rad(-14), 0, 0))
			local handle = stepPart("Watch", Vector3.new(2.4, 2.6, 2.4), CFrame.new(0, FLOOR, 0) * at * CFrame.new(0, 4.7, 0), CREAM, Enum.Material.SmoothPlastic, "watch", index)
			handle.Transparency, handle.CanCollide, handle.CanQuery, handle.CastShadow = 1, false, false, false
			SiteKit.tie(handle, watch)
			if k % 2 == 0 then
				suite:light(side * 58, 6.4, -56 + k * 12, 16, 0.55, SiteKit.SOFT)
			end
		end
	end
	index += 1
	local niche = CFrame.new(20, 0.2, 14.2)
	local safe = stepPart("Safe", Vector3.new(7, 8, 4), CFrame.new(0, FLOOR, 0) * niche * CFrame.new(0, 4.1, -2.2), CREAM, Enum.Material.SmoothPlastic, "safe", index)
	safe.Transparency, safe.CanCollide, safe.CanQuery, safe.CastShadow = 1, false, false, false
	SiteKit.tie(safe, suite:kit("HL_Safe", niche), suite:kit("HL_SafeOpen", niche))

	local lobby = SiteKit.new(rooms, origin * CFrame.new(0, 0.14 - top, 0))
	lobby:kit("HL_Lobby")
	for _, x in { -19, 19 } do
		for _, z in { -66, -47, -28 } do
			lobby:block(Vector3.new(3, 24, 3), CFrame.new(x, 12, z))
		end
	end
	for _, x in { -30, 0, 30 } do
		for _, z in { -64, -44, -24 } do
			lobby:light(x, 17, z, 40, 0.34, SiteKit.WARM)
		end
	end
	lobby:light(0, 9, -80, 24, 0.55)
	for i, z in { -60, -53, -46 } do -- watches to look at, not to take
		local w = lobby:kit("HL_Watch" .. i * 2)
		w:ScaleTo(1.3)
		w:PivotTo(lobby.origin * CFrame.new(33.5, 4.3, z) * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 0, -0.9))
	end
	lobby:marker("ClerkSpot", CFrame.new(-4, 0, -26.6), { Shop = "Halcyon Tower" })
	lobby:marker("ClerkSpot", CFrame.new(4, 0, -26.6), { Shop = "Halcyon Tower" })
	lobby:people("guard", CFrame.new(), "stand -9.5 -77.5 0 0;stand 9.5 -77.5 0 0")
	lobby:people("street", CFrame.new(-36, 0, -46), "sitTalk 0 -1.3 -90 2.2;sit 0 4 -90 2.2")
	lobby:people("street", CFrame.new(30, 0, -53), "browse 0 -0.5 -90 0;talk -2.6 5.5 -60 0;listen -4.6 7.4 120 0")
	lobby:people("street", CFrame.new(31, 0, -30.4), "sitText 2.6 0 0 2.2")
	lobby:people("street", CFrame.new(-14, 0, -58), "talk 0 0 90 0;drink -3.6 0 -90 0")
	-- The roof. The terrace's lift is the RoofLift further down.
	local roof = SiteKit.new(rooms, origin * CFrame.new(0, top, 0))
	for _, p in roof:kit("HL_Terrace"):GetDescendants() do
		if p:IsA("BasePart") and string.match(p.Name, "^water") then
			p.Material, p.Transparency, p.CanCollide, p.CastShadow = Enum.Material.Glass, 0.35, false, false
		end
	end
	for _, q in { { 0, 71.6, 128, 0 }, { -71.6, 0, 128, 90 }, { 71.6, 0, 128, 90 }, { -37, -71.6, 54, 0 }, { 37, -71.6, 54, 0 } } do
		roof:block(Vector3.new(q[3], 4, 0.8), CFrame.new(q[1], 2, q[2]) * CFrame.Angles(0, math.rad(q[4]), 0))
	end
	for _, q in { { -34, 9, -42, 30 }, { 40, 5, 6, 30 }, { 40, 9, -36, 34 }, { -34, 5, 12, 34 }, { 52, 8, 40, 20 }, { -24, 8, 58, 30 }, { 8, 8, 28, 26 } } do
		roof:light(q[1], q[2], q[3], q[4], 0.7, SiteKit.WARM)
	end
	roof:people("club", CFrame.new(40, 0.6, -36), "dance -6 -5 20 0;danceB 0 -7 200 0;dance 7 -3 100 0;danceB -8 5 -60 0;dance 1 3 0 0;danceB 8 7 150 0;cheer -1 10 0 0")
	roof:people("club", CFrame.new(40, 1, -53), "work 0 -4 180 0")
	roof:people("vendor", CFrame.new(-34, 0.2, -43.6), "serve -4 0 180 0;work 6 -1 180 0")
	roof:people("club", CFrame.new(-34, 0.2, -34), "drink -7 1 0 0;talk 3 1.4 20 0;listen 5.6 1.4 -40 0;drink 24 7 0 0;talk 26 11 90 0")
	roof:people("street", CFrame.new(40, 0.1, 6) * CFrame.Angles(0, math.rad(45), 0), "sitTalk 0 9.6 0 1.7;sit 3 9.6 0 1.7")
	roof:people("club", CFrame.new(40, 0.1, 6) * CFrame.Angles(0, math.rad(-45), 0), "sitText -2 9.6 0 1.7;sitTalk 1.4 9.6 0 1.7")
	roof:people("beach", CFrame.new(-34, 0.2, 12), "talk -12 2 60 0;listen -8.6 4 -120 0;cheer 10 -4 0 0")
	roof:people("street", CFrame.new(10, 0.1, -64), "browse 2 0.6 0 0;text -28 6 20 0")
	rooms.Parent = decor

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
	guardPost(-24, 36, 0, Vector3.new(48, 0, 0))
	guardPost(0, 24, 0, Vector3.new(0, 0, -14))
	guardPost(40, -54, 90, Vector3.new(0, 0, 44))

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
	-- In the lobby and in the penthouse the doors are drawn by the kits; these are the invisible handles before them.
	local function handle(name: string, id: string, to: string, label: string, cf: CFrame, kit: string, layer: string)
		local door = part(site, name, Vector3.new(8, 10, 1), cf, CREAM, Enum.Material.SmoothPlastic, false)
		door.Transparency, door.CanQuery, door.CastShadow = 1, false, false
		door:SetAttribute("LiftId", id)
		door:SetAttribute("To", to)
		door:SetAttribute("Label", label)
		CollectionService:AddTag(door, "Lift")
		SiteKit.tie(door, (rooms:FindFirstChild(kit) :: any):FindFirstChild(layer))
	end
	handle("HallLift", "halcyon_hall", "halcyon_roof", "Lift to the sky terrace", CFrame.new(20, 5.2 - top, -14.6), "HL_Lobby", "liftroof")
	handle("LobbyLift", "halcyon_lobby", "halcyon_hall", "Ride down to the lobby", CFrame.new(0, FLOOR + 5.2, 71.8), "HL_Suite", "liftdown")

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
