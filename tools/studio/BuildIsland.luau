--!strict
-- Studio tool (docs/plans/island-city-art.md): puts Verano Bay on an island. Run from the Edit command bar after
-- GenerateGraybox, then save the place:
--   require(game.ServerStorage.Tools.BuildIsland).build()
-- It removes Map.Ground (the grass tiles) and writes terrain:
--   * ocean: Water from y = -3 down to -26 over x +-6000, z +-5000, on a sand floor
--   * land: LeafyGrass with its surface at about y = -1 under every district, plus a margin (terrain smoothing
--     lifts a surface at 0 through the 0.05-high road parts, so it sits a little lower). It is LeafyGrass, not
--     Grass, because Grass grows decoration blades that stand up through the roads and pavements. Only the
--     headlands outside the districts (BLOBS) are Grass.
--   * beaches: sand terraces stepping down from the grass to below the water line
-- Harborside's west and south edges have no beach: the water comes right up to the quays and docks (where the
-- graybox had its flat Water parts, which this removes).
-- Running it again clears the terrain first, so it is safe to re-run.

local Workspace = game:GetService("Workspace")

local BuildIsland = {}

local WATER_TOP = -3
local WATER_BOTTOM = -26
local FLOOR_BOTTOM = -30
local OCEAN_X = 6000
local OCEAN_Z = 5000
local TILE = 2000
local LAND_TOP = -3 -- the smoothed surface ends up about 2 studs higher, at -1

-- Land rectangles. quayWest / quaySouth keep a sheer edge (no beach) on that side.
type Rect = { x0: number, x1: number, z0: number, z1: number, quayWest: boolean, quaySouth: boolean }

local LAND: { Rect } = {
	{ x0 = -2350, x1 = 3950, z0 = -1550, z1 = 1550, quayWest = false, quaySouth = false }, -- Downtown, connectors, Eastside, Lockup
	{ x0 = -3216, x1 = -1900, z0 = -1236, z1 = 50, quayWest = true, quaySouth = true }, -- Harborside: quays at the dock pavement
}

-- Coves and points that break up the straight coastline: { x, z, radius, land }.
local BLOBS = {
	{ 1200, 1650, 260, true },
	{ -600, 1620, 200, true },
	{ 3100, 1640, 220, true },
	{ 4050, 300, 260, true },
	{ 2400, -1650, 240, true },
	{ -200, -1640, 220, true },
	{ -1500, 1600, 150, false },
	{ 3950, -1300, 220, false },
	{ -1700, -1700, 200, true },
}

local function fill(terrain: Terrain, x0: number, x1: number, z0: number, z1: number, y0: number, y1: number, material: Enum.Material)
	-- In tiles: one huge FillBlock is slow and can fail.
	local x = x0
	while x < x1 do
		local xe = math.min(x + TILE, x1)
		local z = z0
		while z < z1 do
			local ze = math.min(z + TILE, z1)
			terrain:FillBlock(
				CFrame.new((x + xe) / 2, (y0 + y1) / 2, (z + ze) / 2),
				Vector3.new(xe - x, y1 - y0, ze - z),
				material
			)
			z = ze
		end
		x = xe
		task.wait()
	end
end

function BuildIsland.build(): string
	local terrain = Workspace.Terrain
	local map = Workspace:FindFirstChild("Map")
	local ground = if map ~= nil then map:FindFirstChild("Ground") else nil
	if ground ~= nil then
		ground:Destroy()
	end
	local harbor = if map ~= nil then map:FindFirstChild("Harborside") else nil
	if harbor ~= nil then
		for _, child in harbor:GetChildren() do
			if child:IsA("BasePart") and child.Name == "Water" then
				child:Destroy()
			end
		end
	end
	terrain:Clear()

	-- Ocean and its floor.
	fill(terrain, -OCEAN_X, OCEAN_X, -OCEAN_Z, OCEAN_Z, FLOOR_BOTTOM, WATER_BOTTOM, Enum.Material.Sand)
	fill(terrain, -OCEAN_X, OCEAN_X, -OCEAN_Z, OCEAN_Z, WATER_BOTTOM, WATER_TOP, Enum.Material.Water)

	-- Beaches: terraces from wide and deep to narrow and high, so each step sits on the last.
	for k = 5, 1, -1 do
		local out = 28 * k
		local top = -3 * k
		for _, r in LAND do
			local west = if r.quayWest then 0 else out
			local south = if r.quaySouth then 0 else out
			fill(terrain, r.x0 - west, r.x1 + out, r.z0 - south, r.z1 + out, WATER_BOTTOM, top, Enum.Material.Sand)
		end
		for _, b in BLOBS do
			if b[4] then
				terrain:FillCylinder(CFrame.new(b[1], (WATER_BOTTOM + top) / 2, b[2]), top - WATER_BOTTOM, b[3] + out, Enum.Material.Sand)
			end
		end
	end

	-- Headlands first (Grass, with blades), then the land over them: leafy grass on top of rock.
	for _, b in BLOBS do
		if b[4] then
			terrain:FillCylinder(CFrame.new(b[1], (LAND_TOP - 8) / 2, b[2]), LAND_TOP + 8, b[3], Enum.Material.Grass)
		end
	end
	for _, r in LAND do
		fill(terrain, r.x0, r.x1, r.z0, r.z1, WATER_BOTTOM, -8, Enum.Material.Rock)
		fill(terrain, r.x0, r.x1, r.z0, r.z1, -8, LAND_TOP, Enum.Material.LeafyGrass)
	end
	for _, b in BLOBS do
		if not b[4] then
			-- A cove: water cut back into the land, with a sand rim.
			terrain:FillCylinder(CFrame.new(b[1], (WATER_BOTTOM + LAND_TOP) / 2, b[2]), LAND_TOP - WATER_BOTTOM, b[3] + 40, Enum.Material.Sand)
			terrain:FillCylinder(CFrame.new(b[1], (WATER_BOTTOM + WATER_TOP) / 2, b[2]), WATER_TOP - WATER_BOTTOM, b[3], Enum.Material.Water)
			terrain:FillCylinder(CFrame.new(b[1], (WATER_TOP + 4) / 2, b[2]), 4 - WATER_TOP, b[3], Enum.Material.Air)
		end
	end

	terrain.WaterColor = Color3.fromRGB(28, 120, 150)
	terrain.WaterTransparency = 0.35
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
	return "island built"
end

return BuildIsland
