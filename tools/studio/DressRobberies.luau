--!strict
-- Studio tool: facade, interior and security for the two robbery shells GenerateGraybox made (bank, jewelers).
-- The shells, doors, carts and cases are left alone; this adds decor in Map.HeistSites and GuardPosts in the robbery
-- models. Local space: the shell's own, street front at -Z, y = 0 on its floor. Re-running replaces its own output.

local Workspace = game:GetService("Workspace")
local Kit = require(script.Parent.HeistKit) :: any
local C = Kit.C
local M = Enum.Material

local DressRobberies = {}

local STONE = Color3.fromRGB(222, 212, 192)
local MARBLE = Color3.fromRGB(232, 228, 220)
local BLUSH = Color3.fromRGB(214, 176, 168)

local function open(name: string): any
	local map = (Workspace :: any).Map
	local shell = map.Robberies[name]
	local decorName = name .. "Decor"
	local old = map.HeistSites:FindFirstChild(decorName)
	if old then
		old:Destroy()
	end
	for _, d in shell:GetChildren() do
		if d.Name == "GuardPost" then
			d:Destroy()
		end
	end
	-- The shell's walls and floor stand elsewhere in the map, in a model of the same name.
	local floor: any = nil
	for _, d in map:GetDescendants() do
		if d.Name == name and d:FindFirstChild("Floor") then
			floor = d.Floor
			break
		end
	end
	local s = Kit.site(name, floor.CFrame * CFrame.new(0, floor.Size.Y / 2, 0))
	s.model:Destroy()
	s.model = shell -- guards belong to the live robbery
	return s
end

local function close(s: any): number
	s.decor.Parent = (Workspace :: any).Map.HeistSites
	return s.count
end

function DressRobberies.bank(): number
	local s = open("FirstVeranoBank")
	-- Street front: a colonnade under a pediment, tall windows behind it
	s:box("Portico", 116, 0.5, 9, 0, -0.5, -49.5, STONE, M.Limestone)
	s:box("PorticoStep", 118, 0.3, 11, 0, -0.55, -50.5, STONE, M.Limestone)
	for _, x in { -54, -40, -26, -12, 12, 26, 40, 54 } do
		s:post("Column", 1.7, 24, x, 0, -50, STONE, M.Limestone)
		s:box("ColumnBase", 4.4, 1, 4.4, x, 0, -50, STONE, M.Limestone)
		s:box("ColumnCap", 4.4, 1.2, 4.4, x, 23.4, -50, STONE, M.Limestone)
	end
	s:box("Entablature", 118, 4, 9, 0, 24.6, -49.5, STONE, M.Limestone)
	s:box("EntablatureTrim", 120, 0.8, 10, 0, 28.6, -49.5, C.BRASS, M.Metal)
	for _, x in { -47, -33, -19, 19, 33, 47 } do
		s:box("BankWindow", 8, 14, 0.4, x, 4, -45, Color3.fromRGB(58, 78, 96), M.Glass, { solid = false })
		s:box("BankMullion", 0.5, 14, 0.5, x, 4, -45.2, C.BRASS, M.Metal, { solid = false })
		s:box("BankSill", 9.4, 0.7, 1, x, 3.3, -45.2, STONE, M.Limestone, { solid = false })
	end
	for _, side in { -1, 1 } do
		for z = -36, 36, 12 do
			s:box("SidePilaster", 1, 29, 2.4, side * 60.8, 0, z, STONE, M.Limestone)
		end
		s:box("SideCornice", 2, 1.4, 90, side * 61, 28.6, 0, STONE, M.Limestone)
		s:planter(side * 9, 0, -58, 5, 5)
		s:neon("PorticoGlow", 50, 0.4, 0.4, side * 33, 24.2, -54, C.WARM)
	end
	-- Hall
	s:box("HallMarble", 118, 0.08, 46, 0, 0, -20, MARBLE, M.Marble, { solid = false })
	s:box("HallRunner", 10, 0.12, 22, 0, 0, -33, C.WINE, M.Fabric, { solid = false })
	for x = -45, 45, 30 do
		s:panel(12, 5, x, 28.4, -32, 48)
		s:panel(12, 5, x, 28.4, -8, 48)
	end
	for x = -26, 26, 8.6 do
		s:box("TellerGlass", 7.6, 4, 0.2, x, 4.2, -21, C.GLASS, M.Glass, { clear = 0.65 })
		s:box("TellerFin", 0.4, 5, 3, x + 4.2, 4, -20, C.BRASS, M.Metal)
	end
	s:box("TellerFront", 60.4, 3.6, 0.3, 0, 0, -21.8, C.WALNUT, M.Wood)
	for _, x in { -8, 8 } do
		for z = -37, -26, 5.5 do
			s:post("RopePost", 0.25, 3.4, x, 0, z, C.BRASS, M.Metal)
		end
		s:box("Rope", 0.25, 0.3, 11, x, 2.9, -31.5, C.WINE, M.Fabric, { solid = false })
	end
	for _, side in { -1, 1 } do
		for _, z in { -34, -14 } do
			s:box("Desk", 9, 3, 4.4, side * 46, 0, z, C.WALNUT, M.Wood)
			s:box("DeskScreen", 2.8, 2, 0.3, side * 46, 3.2, z, C.CHARCOAL, M.SmoothPlastic)
			s:box("DeskChair", 2.4, 3.6, 2.4, side * 46, 0, z + 4.6, C.CHARCOAL, M.Leather)
			s:planter(side * 56, 0, z + 9, 3, 3)
		end
		s:box("WallPanel", 0.3, 9, 44, side * 59, 0, -20, C.WALNUT, M.Wood, { solid = false })
	end
	-- Vault room: deposit boxes up the walls
	for _, side in { -1, 1 } do
		for row = 0, 3 do
			for k = 0, 5 do
				s:box("DepositBoxes", 0.6, 2.8, 5.4, side * 58.9, 0.6 + row * 3, 11 + k * 5.8, if (row + k) % 5 == 0 then C.BRASS else C.STEEL, M.Metal)
			end
		end
	end
	for k = 0, 15 do
		s:box("DepositWall", 6.4, 12, 0.6, -52.5 + k * 7, 0.6, 43.2, if k % 4 == 1 then C.BRASS else C.STEEL, M.DiamondPlate)
	end
	s:box("VaultFrame", 1.6, 16, 3.2, -7, 0, 5, C.BRASS, M.Metal)
	s:box("VaultFrame", 1.6, 16, 3.2, 7, 0, 5, C.BRASS, M.Metal)
	s:box("VaultFrame", 15.6, 1.6, 3.2, 0, 14.4, 5, C.BRASS, M.Metal)
	for _, x in { -36, 0, 36 } do
		s:panel(14, 2, x, 28.4, 26, 50)
	end
	s:guard(-24, 0, -34, 200, Vector3.new(-18, 0, 0))
	s:guard(24, 0, -34, 160, Vector3.new(18, 0, 0))
	s:guard(38, 0, -6, 90, Vector3.new(0, 0, 13))
	return close(s)
end

function DressRobberies.jeweler(): number
	local s = open("MarisolJewelers")
	s:box("Fascia", 91, 5, 1.6, 0, 10.6, -35.6, C.CHARCOAL, M.Marble)
	s:box("FasciaTrim", 92, 0.5, 2, 0, 15.6, -35.6, C.GOLD, M.Metal)
	s:neon("FasciaGlow", 90, 0.3, 0.3, 0, 10.3, -36.5, C.WARM)
	for _, side in { -1, 1 } do
		for _, x in { 16, 34 } do
			s:box("ShopWindow", 13, 7, 0.4, side * x, 2.4, -35.1, Color3.fromRGB(70, 80, 92), M.Glass, { solid = false })
			s:box("WindowFrame", 13.8, 0.5, 0.7, side * x, 2, -35.2, C.GOLD, M.Metal, { solid = false })
			s:box("WindowFrame", 13.8, 0.5, 0.7, side * x, 9.2, -35.2, C.GOLD, M.Metal, { solid = false })
			s:box("WindowAwning", 14.6, 0.4, 5, side * x, 9.9, -37.6, C.WINE, M.Fabric, { tilt = CFrame.Angles(math.rad(-14), 0, 0), solid = false })
		end
		s:box("DoorPier", 1.6, 10.6, 1.6, side * 8, 0, -35.6, C.GOLD, M.Metal)
		s:planter(side * 11, 0, -39, 3, 3)
		s:box("SidePanel", 0.3, 12, 42, side * 44, 0, -13, BLUSH, M.Fabric, { solid = false })
		for _, z in { -26, -12, 2 } do
			s:box("Mirror", 0.3, 7, 6, side * 43.7, 3, z, C.GLASS, M.Glass, { solid = false })
			s:box("MirrorFrame", 0.2, 7.8, 6.8, side * 43.85, 2.6, z, C.GOLD, M.Metal, { solid = false })
		end
	end
	s:box("ShowFloor", 88, 0.08, 43, 0, 0, -12.5, MARBLE, M.Marble, { solid = false })
	s:box("ShowCarpet", 10, 0.12, 38, 0, 0, -13, C.WINE, M.Fabric, { solid = false })
	for _, x in { -26, 0, 26 } do
		local ring = s:post("Chandelier", 3.4, 0.5, x, 15.2, -14, C.GOLD, M.Metal, { solid = false })
		s:light(ring, 42, 0.8)
		s:post("ChandelierGlass", 2.8, 1.4, x, 13.9, -14, C.WARM, M.Neon, { solid = false })
		s:post("ChandelierRod", 0.15, 4, x, 15.6, -14, C.GOLD, M.Metal, { solid = false })
	end
	s:sign("MARISOL", 22, 3.4, -9, 11, 8.6, C.GOLD)
	s:panel(8, 3, -10, 18.4, 22, 40)
	s:box("WorkBench", 16, 3, 4, -12, 0, 31, C.WALNUT, M.Wood)
	s:box("BenchLamp", 1.6, 1.8, 1.6, -8, 3, 31, C.GOLD, M.Metal, { solid = false })
	s:guard(12, 0, -8, 180, Vector3.new(24, 0, 0)) -- the aisle between the two rows of cases
	s:guard(-27, 0, 16, 90, Vector3.new(0, 0, 10)) -- clear of the laser grid
	return close(s)
end

return DressRobberies
