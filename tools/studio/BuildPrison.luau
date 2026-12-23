--!strict
-- Studio tool: builds the Lockup up into a working prison around the cells, duct, laundry and walls that
-- GenerateGraybox made (those stay exactly where they are: ArrestService relies on them).
-- Local space: the Yard's own, front gate at -Z, cells against the +Z wall. Re-running replaces only its own output.
-- Tags read by PrisonService: JailDoorBar, JailJob, JailStash, JailFence, JailFenceOut, JailPatrol, JailAlarm.

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local Kit = require(script.Parent.HeistKit) :: any
local C = Kit.C
local M = Enum.Material

local BuildPrison = {}

local WALL = Color3.fromRGB(184, 178, 164)
local BLOCK = Color3.fromRGB(196, 188, 170)
local PAINT = Color3.fromRGB(92, 120, 118)
local ORANGE = Color3.fromRGB(222, 112, 40)
local DIRT = Color3.fromRGB(176, 158, 128)

local function tag(p: Instance, name: string, attrs: { [string]: any }?): any
	CollectionService:AddTag(p, name)
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	return p
end

function BuildPrison.build(): number
	local lockup = (Workspace :: any).Map.Lockup
	local old = lockup:FindFirstChild("PrisonDecor")
	if old then
		old:Destroy()
	end
	local yard = lockup.Yard :: BasePart
	local s = Kit.site("Prison", yard.CFrame * CFrame.new(0, yard.Size.Y / 2, 0))

	local function spot(name: string, tagName: string, x: number, y: number, z: number, attrs: { [string]: any }?, yaw: number?)
		local p = s:box(name, 3, 0.2, 3, x, y, z, C.WHITE, nil, { solid = false, clear = 1, yaw = yaw })
		p.CanQuery = false
		return tag(p, tagName, attrs)
	end

	-- Walls: panels, coping, wire -------------------------------------------------------------------
	for k = -10, 10 do
		local at = k * 12.5
		for _, side in { -1, 1 } do
			s:box("WallRib", 1, 24, 1.6, side * 128.4, 0, at, WALL, M.Concrete)
			s:box("WallRib", 1, 24, 1.6, side * 131.6, -1, at, WALL, M.Concrete)
			s:box("WirePost", 0.3, 4, 0.3, side * 130, 23.8, at, C.STEEL, M.Metal, { tilt = CFrame.Angles(0, 0, math.rad(side * 24)) })
			if not (side == -1 and math.abs(at) < 16) then
				s:box("WallRib", 1.6, 24, 1, at, 0, side * 128.4, WALL, M.Concrete)
				s:box("WirePost", 0.3, 4, 0.3, at, 23.8, side * 130, C.STEEL, M.Metal, { tilt = CFrame.Angles(math.rad(-side * 24), 0, 0) })
			end
		end
	end
	for _, side in { -1, 1 } do
		s:box("Coping", 3.4, 0.8, 263, side * 130, 23.6, 0, WALL, M.Concrete)
		s:box("Coping", 263, 0.8, 3.4, 0, 23.6, side * 130, WALL, M.Concrete)
		for k = 0, 3 do
			local out, up = side * (130 - side * 0 + 0), 24.8 + k * 0.9
			local lean = k * 0.42
			s:box("RazorWire", 0.18, 0.18, 262, out - side * lean, up, 0, C.STEEL, M.Metal, { solid = false })
			s:box("RazorWire", 262, 0.18, 0.18, 0, up, side * (130 - lean), C.STEEL, M.Metal, { solid = false })
		end
		-- Painted keep-back line.
		s:box("KeepBack", 0.8, 0.06, 236, side * 118, 0, 0, C.GOLD, nil, { solid = false })
	end

	-- Watch towers outside three corners; the south-east one gets a cabin on its old shaft -----------
	local function cabin(x: number, y: number, z: number)
		s:box("CabinFloor", 15, 1, 15, x, y, z, C.CHARCOAL, M.Metal)
		s:box("CabinWall", 13, 3.4, 13, x, y + 1, z, PAINT, M.Metal)
		s:box("CabinGlass", 12.4, 4, 12.4, x, y + 4.4, z, C.GLASS, M.Glass, { clear = 0.45, solid = false })
		s:box("CabinRoof", 17, 1, 17, x, y + 8.4, z, C.CHARCOAL, M.Metal)
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				s:box("CabinPost", 0.6, 4, 0.6, x + a * 6.2, y + 4.4, z + b * 6.2, C.CHARCOAL, M.Metal)
			end
			s:box("CabinRail", 15, 0.3, 0.3, x, y + 4, z + a * 7.4, C.STEEL, M.Metal, { solid = false })
			s:box("CabinRail", 0.3, 0.3, 15, x + a * 7.4, y + 4, z, C.STEEL, M.Metal, { solid = false })
		end
		local lamp = s:box("TowerLamp", 2.4, 1.6, 2.4, x, y + 9.4, z, C.WARM, M.SmoothPlastic, { solid = false })
		s:light(lamp, 60, 1.4)
		tag(lamp, "NightLight")
		s:post("Aerial", 0.12, 10, x + 5, y + 9.4, z + 5, C.STEEL, M.Metal, { solid = false })
	end
	for _, t in { { -137, 137 }, { 137, 137 }, { -137, -137 } } do
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				s:box("TowerLeg", 1.4, 33, 1.4, t[1] + a * 4.4, -2, t[2] + b * 4.4, WALL, M.Concrete)
			end
		end
		for k = 0, 2 do
			s:box("TowerBrace", 10, 0.7, 10, t[1], 6 + k * 9, t[2], C.STEEL, M.DiamondPlate)
		end
		cabin(t[1], 31, t[2])
	end
	cabin(120, 40, -120)

	-- Cell block hall in front of the cells; the duct passes through its west wall -------------------
	s:box("HallFloor", 123, 0.12, 57, 0, 0, 100.5, Color3.fromRGB(150, 156, 152), M.Concrete)
	s:wall("HallFront", -62, 62, 72, 0, 26, 1.4, BLOCK, M.Brick, false, { { 0, 12, 11 } })
	s:wall("HallEast", 72, 129, 62, 0, 26, 1.4, BLOCK, M.Brick, true)
	s:wall("HallWest", 72, 116.6, -62, 0, 26, 1.4, BLOCK, M.Brick, true)
	s:box("HallWest", 1.4, 11.6, 12.4, -62, 0, 122.8, BLOCK, M.Brick)
	s:box("HallWest", 1.4, 6.6, 12.4, -62, 19.4, 122.8, BLOCK, M.Brick)
	s:box("HallWest", 1.4, 8, 3.8, -62, 11.5, 127.1, BLOCK, M.Brick)
	s:box("HallRoof", 127, 1.2, 59, 0, 26, 100.5, C.CHARCOAL, M.Metal)
	s:box("HallParapet", 128, 2.4, 1.6, 0, 27, 71.6, BLOCK, M.Brick)
	for x = -48, 48, 16 do
		if x ~= 0 then
			s:box("HallWindow", 8, 6, 0.4, x, 15, 71.2, C.GLASS, M.Glass, { solid = false, clear = 0.3 })
			for k = -1, 1 do
				s:box("HallWindowBar", 0.35, 6, 0.4, x + k * 2.6, 15, 70.9, C.CHARCOAL, M.Metal, { solid = false })
			end
			s:box("HallPier", 2, 26, 1, x + 8, 0, 70.9, WALL, M.Concrete)
		end
	end
	s:box("HallCanopy", 18, 0.8, 8, 0, 11.6, 68, C.CHARCOAL, M.Metal)
	s:sign("CELL BLOCK A", 26, 3, 0, 20.5, 70.8, C.WHITE, PAINT)
	-- The upper tier: a walkway and painted doors on the face of the duct.
	s:box("Catwalk", 122, 0.5, 6, 0, 12.8, 111, C.STEEL, M.DiamondPlate)
	s:box("CatwalkRail", 122, 0.25, 0.25, 0, 16.4, 108.2, C.GOLD, M.Metal, { solid = false })
	s:box("CatwalkRail", 122, 0.25, 0.25, 0, 14.8, 108.2, C.GOLD, M.Metal, { solid = false })
	for x = -60, 60, 10 do
		s:box("RailPost", 0.25, 3.6, 0.25, x, 13.2, 108.2, C.GOLD, M.Metal, { solid = false })
	end
	for k = 0, 7 do
		local x = -49 + k * 14
		s:box("UpperDoor", 6, 5.6, 0.3, x, 13.3, 117.1, PAINT, M.Metal, { solid = false })
		s:box("UpperSlot", 2, 0.6, 0.35, x, 16.8, 116.95, C.CHARCOAL, M.Metal, { solid = false })
		s:box("CellHeader", 14, 1, 0.6, x, 11.4, 113.6, PAINT, M.Metal, { solid = false })
		s:sign(`A{k + 1}`, 3, 1, x, 11.4, 113.1, C.WHITE)
		s:box("Bunk", 3.4, 0.5, 6.4, x - 4.6, 2, 124, PAINT, M.Metal, { solid = false })
		s:box("Mattress", 3.2, 0.5, 6.2, x - 4.6, 2.5, 124, C.CREAM, M.Fabric, { solid = false })
		s:box("Bunk", 3.4, 0.5, 6.4, x - 4.6, 7, 124, PAINT, M.Metal, { solid = false })
		s:box("Sink", 1.8, 1, 1.4, x + 5.4, 2.6, 119, C.STEEL, M.Metal, { solid = false })
		s:post("Toilet", 0.8, 1.6, x + 5.2, 0, 126, C.STEEL, M.Metal, { solid = false })
	end
	for _, x in { -42, -14, 14, 42 } do
		s:box("MessTable", 10, 0.4, 3.4, x, 2.8, 92, C.STEEL, M.Metal)
		s:box("MessLeg", 1, 2.8, 1, x, 0, 92, C.CHARCOAL, M.Metal)
		for _, side in { -1, 1 } do
			s:box("MessBench", 10, 0.4, 1.4, x, 1.6, 92 + side * 3.2, PAINT, M.Metal)
		end
		s:panel(8, 3, x, 25.4, 92, 40)
	end
	s:box("GuardDesk", 12, 3.6, 4, 40, 0, 77, C.WALNUT, M.Wood)
	s:box("GuardGlass", 12, 4, 0.3, 40, 3.6, 79, C.GLASS, M.Glass, { clear = 0.6 })

	-- Laundry: finish the plain box the duct ends in -----------------------------------------------
	s:box("LaundryParapet", 46, 1.6, 50, -106, 13, 104, WALL, M.Concrete)
	s:sign("LAUNDRY", 14, 2, -106, 10.8, 79.2, C.WHITE, PAINT)
	s:panel(8, 3, -106, 12.1, 96, 34)
	for k = 0, 2 do
		s:post("WasherDoor", 1.4, 0.3, -119.8, 1.2, 92 + k * 8, C.GLASS, M.Glass, { solid = false }).CFrame = s.origin * CFrame.new(-119.9, 2.2, 92 + k * 8)
	end
	s:box("FoldTable", 5, 3, 12, -92, 0, 94, C.STEEL, M.Metal)
	for k = 0, 3 do
		s:box("Linen", 3, 0.5 + k * 0.2, 2, -92, 3, 90 + k * 2.8, if k % 2 == 0 then C.WHITE else ORANGE, M.Fabric, { solid = false })
	end

	-- Workshop on the east side --------------------------------------------------------------------
	s:box("ShopFloor", 50, 0.12, 48, 98, 0, 36, Color3.fromRGB(120, 118, 112), M.Concrete)
	s:wall("ShopWall", 12, 60, 73, 0, 14, 1.2, BLOCK, M.Brick, true, { { 36, 12, 10 } })
	s:wall("ShopWall", 12, 60, 123, 0, 14, 1.2, BLOCK, M.Brick, true)
	s:wall("ShopWall", 73, 123, 12, 0, 14, 1.2, BLOCK, M.Brick)
	s:wall("ShopWall", 73, 123, 60, 0, 14, 1.2, BLOCK, M.Brick)
	for k = 0, 3 do
		s:box("SawtoothRoof", 53, 0.8, 14, 98, 15.6, 18 + k * 12, C.CHARCOAL, M.Metal, { tilt = CFrame.Angles(math.rad(16), 0, 0) })
	end
	s:box("ShopCeiling", 51, 0.5, 49, 98, 14, 36, C.CHARCOAL, M.Metal)
	s:sign("PLATE SHOP", 18, 2.4, 72, 11, 36, C.WHITE, PAINT, 90)
	for _, z in { 24, 48 } do
		s:box("PressBase", 7, 3.4, 6, 104, 0, z, PAINT, M.Metal)
		s:box("PressHead", 5, 2.4, 4, 104, 7, z, C.GOLD, M.Metal)
		for _, side in { -1, 1 } do
			s:box("PressPost", 0.8, 6.4, 0.8, 104 + side * 2.6, 3.2, z, C.STEEL, M.Metal)
		end
		s:box("PlateBlank", 3, 0.15, 1.6, 104, 3.45, z, C.WHITE, M.Metal, { solid = false })
		s:panel(8, 3, 98, 13.6, z, 34)
	end
	for k = 0, 5 do
		s:box("Locker", 3, 8, 2.4, 82 + k * 3.2, 0, 58, if k % 2 == 0 then PAINT else C.TEAL, M.Metal)
	end

	-- Administration by the gate --------------------------------------------------------------------
	s:box("Admin", 56, 24, 34, 74, 0, -106, BLOCK, M.Brick)
	s:box("AdminRoof", 58, 1.4, 36, 74, 24, -106, C.CHARCOAL, M.Metal)
	s:box("AdminBand", 57, 1.2, 35, 74, 11.6, -106, WALL, M.Concrete)
	for k = 0, 4 do
		for _, y in { 4, 15.5 } do
			local w = s:box("AdminWindow", 6, 5, 0.4, 52 + k * 11, y, -88.9, Color3.fromRGB(30, 40, 64), M.Glass, { solid = false })
			if not (y == 4 and k == 2) then
				tag(w, "NightWindow", { NightColor = C.WARM, NightOn = k % 2 == 0 })
			end
		end
	end
	s:sign("ADMINISTRATION", 26, 2.4, 74, 21.2, -88.6, C.WHITE, PAINT, 180)
	s:box("AdminUnit", 9, 4, 6, 86, 25.4, -108, C.STEEL, M.Metal)
	s:post("FlagPole", 0.25, 34, 36, 0, -92, C.STEEL, M.Metal)
	s:box("Flag", 9, 5, 0.2, 40.6, 28, -92, C.TEAL, M.Fabric, { solid = false })

	-- The yard: court, weights, seating. Low solid pieces double as cover from the searchlight --------
	s:box("DirtTrack", 150, 0.05, 124, -8, 0, 0, DIRT, M.Ground, { solid = false })
	s:box("Court", 70, 0.1, 42, 18, 0, -46, Color3.fromRGB(74, 104, 112), M.Concrete, { solid = false })
	for _, l in { { 70, 0.5, 0, -66.5 }, { 70, 0.5, 0, -25.5 }, { 0.5, 42, -34.5, -46 }, { 0.5, 42, 34.5, -46 }, { 0.5, 42, 0, -46 } } do
		s:box("CourtLine", l[1], 0.14, l[2], 18 + l[3], 0, l[4], C.WHITE, nil, { solid = false })
	end
	for _, side in { -1, 1 } do
		local x = 18 + side * 36
		s:post("HoopPole", 0.4, 11, x, 0, -46, C.CHARCOAL, M.Metal)
		s:box("Backboard", 0.4, 4, 6, x - side * 1.6, 9.4, -46, C.WHITE, M.SmoothPlastic)
		s:post("Rim", 0.9, 0.2, x - side * 2.8, 10, -46, ORANGE, M.Metal, { solid = false, clear = 0.35 })
	end
	for _, b in { { -72, -58, 20 }, { -92, -16, -8 }, { -96, -88, 0 }, { -84, 40, 12 }, { -36, 34, 90 }, { 30, 14, 0 } } do
		local keep = s.origin
		s.origin = keep * CFrame.new(b[1], 0, b[2]) * CFrame.Angles(0, math.rad(b[3]), 0)
		for k = 0, 3 do
			s:box("Bleacher", 20, 1.7 * (k + 1), 2.4, 0, 0, -3.6 + k * 2.4, C.STEEL, M.Metal)
			s:box("BleacherSeat", 20, 0.3, 1.6, 0, 1.7 * (k + 1), -3.8 + k * 2.4, C.WALNUT, M.WoodPlanks)
		end
		s.origin = keep
	end
	for k = 0, 3 do
		local x, z = -78 + k * 9, 8 + (k % 2) * 7
		s:box("WeightBench", 2, 1.8, 6, x, 0, z, C.CHARCOAL, M.Leather)
		s:box("RackPost", 0.4, 5, 0.4, x - 2, 0, z + 2.4, C.STEEL, M.Metal)
		s:box("RackPost", 0.4, 5, 0.4, x + 2, 0, z + 2.4, C.STEEL, M.Metal)
		s:box("Barbell", 9, 0.25, 0.25, x, 4.6, z + 2.1, C.STEEL, M.Metal, { solid = false })
		for _, side in { -1, 1 } do
			local plate = s:post("WeightPlate", 1.5, 0.6, x, 0, z, C.CHARCOAL, M.Metal, { solid = false })
			plate.CFrame = s.origin * CFrame.new(x + side * 3.8, 4.7, z + 2.1)
		end
	end
	for _, t in { { 0, 22 }, { 14, 34 }, { -14, 46 }, { 44, 50 } } do
		s:box("PicnicTop", 7, 0.4, 3, t[1], 2.8, t[2], C.WALNUT, M.WoodPlanks, { yaw = t[1] * 2 })
		s:box("PicnicBase", 5, 2.8, 1, t[1], 0, t[2], C.CONCRETE, M.Concrete, { yaw = t[1] * 2 })
	end
	for _, l in { { -60, 66 }, { 56, 4 }, { -60, -110 }, { 40, -78 }, { -112, -50 } } do
		s:lamp(l[1], 0, l[2])
	end

	-- The front: gate piers, booth, approach ------------------------------------------------------------
	for _, side in { -1, 1 } do
		s:box("GatePier", 5, 31, 6, side * 15, -1, -131, WALL, M.Concrete)
		s:box("GateLamp", 1.6, 2.4, 0.6, side * 15, 14, -134.3, C.WARM, M.Neon, { solid = false })
	end
	s:box("GateBeam", 35, 3, 6, 0, 24, -131, WALL, M.Concrete)
	for k = -2, 2 do
		s:box("GateRib", 0.8, 24, 0.5, k * 4.6, 0, -130.8, C.CHARCOAL, M.Metal, { solid = false })
	end
	s:box("Booth", 9, 4, 9, 27, -1.4, -141, PAINT, M.Metal)
	s:box("BoothGlass", 8.6, 4.4, 8.6, 27, 2.6, -141, C.GLASS, M.Glass, { clear = 0.4 })
	s:box("BoothRoof", 11, 0.8, 11, 27, 7, -141, C.CHARCOAL, M.Metal)
	s:box("Approach", 40, 1.4, 20, 0, -1.7, -141.4, C.ASPHALT, M.Asphalt)

	-- What PrisonService reads -------------------------------------------------------------------------
	for k = 1, 8 do
		local cell = lockup:FindFirstChild(`Cell{k}`)
		if cell == nil then
			continue
		end
		local middle = -49 + (k - 1) * 14
		for _, bar in cell:GetChildren() do
			if bar.Name == "Bar" and math.abs(s.origin:PointToObjectSpace(bar.Position).X - middle) < 3.6 then
				tag(bar, "JailDoorBar")
			end
		end
	end
	local function station(name: string, action: string, w: number, h: number, d: number, x: number, y: number, z: number, color: Color3, material: Enum.Material)
		tag(s:box(name, w, h, d, x, y, z, color, material, { solid = false }), "JailJob", { Action = action, Label = name })
	end
	station("Laundry cart", "Fold laundry", 3, 3, 4, -98, 0, 88, ORANGE, M.Fabric)
	station("Plate press", "Press plates", 3.4, 1, 2.2, 100.4, 3, 24, C.GOLD, M.Metal)
	station("Plate press", "Press plates", 3.4, 1, 2.2, 100.4, 3, 48, C.GOLD, M.Metal)
	station("Mop bucket", "Mop the floor", 2, 2.4, 2, -30, 0, 82, C.GOLD, M.Plastic)
	station("Trash can", "Collect trash", 2.4, 3.6, 2.4, -20, 0, 26, C.CHARCOAL, M.Metal)
	for _, p in { { -119, 88 }, { 98, 56.4 }, { -51, 17 }, { -14, 42.8 }, { 42, 94.6 } } do
		tag(s:box("Stash", 1.6, 1.2, 1.2, p[1], 0, p[2], C.CONCRETE, M.Fabric, { solid = false }), "JailStash")
	end
	tag(s:box("ServiceGrille", 0.6, 9, 9, 128.2, 0, -62, C.STEEL, M.DiamondPlate), "JailFence")
	for k = -2, 2 do
		s:box("GrilleBar", 0.5, 9, 0.4, 127.8, 0, -62 + k * 2, C.CHARCOAL, M.Metal, { solid = false })
	end
	spot("JailFenceOut", "JailFenceOut", 142, 1.4, -62)
	for route, points in {
		{ { -110, 60 }, { -110, -100 }, { -47, -100 }, { -47, 60 } },
		{ { 62, 64 }, { 62, -78 }, { 110, -78 }, { 62, -78 } },
		{ { -52, 84 }, { 52, 84 }, { 52, 103 }, { -52, 103 } },
	} do
		for n, p in points do
			spot("Patrol", "JailPatrol", p[1], 0, p[2], { Route = route, Order = n })
		end
	end
	for _, p in { { -61, 20, 90, 0 }, { 61, 20, 90, 0 }, { 0, 23, 70.6, 0 }, { 74, 23, -88.2, 0 }, { -84.8, 11, 79, 0 } } do
		tag(s:box("AlarmLamp", 1.4, 1.4, 1.4, p[1], p[2], p[3], Color3.fromRGB(110, 20, 20), M.SmoothPlastic, { solid = false, shape = Enum.PartType.Ball }), "JailAlarm")
	end

	s.decor.Name = "PrisonDecor"
	s.decor.Parent = lockup
	return s.count
end

return BuildPrison
