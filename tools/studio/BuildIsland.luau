--!strict
-- Studio tool (docs/plans/island-natural.md): writes the island as terrain from tools/studio/IslandPlan. Run from
-- the Edit command bar after GenerateGraybox, then save the place:
--   require(game.ServerStorage.Tools.BuildIsland).build()
-- or in steps (each one yields often and can be repeated):
--   local t = require(game.ServerStorage.Tools.BuildIsland)
--   t.prepare()            -- clears the terrain, lays the ocean
--   t.rows(1, t.rowCount())  -- writes the land, one row of 256-stud chunks at a time
-- What it writes:
--   * ocean: Water down to the sea floor over the whole plan box, on sand
--   * the island: an irregular coast with bays, headlands and islets; beaches and cliffs; rolling ground, hills
--     and mountains; flat ground under every district, the test track and the old town (the plan's pads), with a
--     sheer quay where a pad meets the sea; a level bed under the coast roads
--   * materials: Sand on the shore and the sea floor, LeafyGrass on and near the pads (Grass grows blades that
--     stand up through road parts), Grass on open ground, Rock on steep slopes and peaks, Ground beside roads

local Workspace = game:GetService("Workspace")

local IslandPlan = require(script.Parent.IslandPlan)

local BuildIsland = {}

local CHUNK = 256 -- studs; 64 voxels
local CELLS = CHUNK / 4
local BOTTOM = -48
local TILE = 2048
-- Smooth terrain draws its surface half a voxel above the fill level written here, so columns are filled to 2 studs
-- under the planned height. SKIN is how deep the surface material goes: rock any closer shows through as grey.
local LIFT = 2
local SKIN = 24
local AIR = Enum.Material.Air
local WATER = Enum.Material.Water

local function fill(terrain: Terrain, y0: number, y1: number, material: Enum.Material)
	local box = IslandPlan.BOX
	local x = box.x0
	while x < box.x1 do
		local xe = math.min(x + TILE, box.x1)
		local z = box.z0
		while z < box.z1 do
			local ze = math.min(z + TILE, box.z1)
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

function BuildIsland.prepare(): string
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
	fill(terrain, BOTTOM, IslandPlan.SEA_FLOOR, Enum.Material.Sand)
	fill(terrain, IslandPlan.SEA_FLOOR, IslandPlan.WATER_TOP, WATER)
	terrain.WaterColor = Color3.fromRGB(28, 120, 150)
	terrain.WaterTransparency = 0.35
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.12
	terrain.WaterWaveSpeed = 8
	return "ocean laid"
end

function BuildIsland.rowCount(): number
	return (IslandPlan.BOX.z1 - IslandPlan.BOX.z0) / CHUNK
end

-- Open sea with nothing to write: every probe is far out and far from a pad.
local function openSea(x0: number, z0: number): boolean
	for i = 0, 2 do
		for j = 0, 2 do
			local x, z = x0 + i * CHUNK / 2, z0 + j * CHUNK / 2
			if IslandPlan.shore(x, z) > -330 or IslandPlan.padDistance(x, z) < 400 then
				return false
			end
		end
	end
	return true
end

local function surface(kind: string, h: number, slope: number, x: number, z: number): Enum.Material
	if kind == "pad" then
		return Enum.Material.LeafyGrass
	elseif kind == "road" then
		return Enum.Material.Ground
	elseif kind == "sea" then
		return Enum.Material.Sand
	end
	local pad = IslandPlan.padDistance(x, z)
	if pad < 170 then
		return Enum.Material.LeafyGrass
	end
	local rocky = 255 + 40 * math.noise(x / 300, 3.3, z / 300)
	if slope > 1.05 or h > rocky then
		return Enum.Material.Rock
	end
	if h < 3.2 and pad > 330 then
		return Enum.Material.Sand
	end
	return Enum.Material.Grass
end

-- One 256-stud chunk. Returns true when it wrote something.
local function chunk(terrain: Terrain, x0: number, z0: number): boolean
	if openSea(x0, z0) then
		return false
	end
	local heights = table.create(CELLS * CELLS, 0)
	local kinds = table.create(CELLS * CELLS, "sea")
	local top = -math.huge
	for i = 1, CELLS do
		local x = x0 + i * 4 - 2
		for j = 1, CELLS do
			local h, kind = IslandPlan.height(x, z0 + j * 4 - 2)
			local at = (i - 1) * CELLS + j
			heights[at] = h
			kinds[at] = kind
			top = math.max(top, h)
		end
	end
	if top <= IslandPlan.SEA_FLOOR then
		return false
	end
	local yTop = math.max(0, math.ceil((top + 4) / 4) * 4)
	local layers = (yTop - BOTTOM) / 4
	local materials = table.create(CELLS)
	local occupancy = table.create(CELLS)
	for i = 1, CELLS do
		local matY = table.create(layers)
		local occY = table.create(layers)
		for k = 1, layers do
			matY[k] = table.create(CELLS, AIR)
			occY[k] = table.create(CELLS, 0)
		end
		local x = x0 + i * 4 - 2
		for j = 1, CELLS do
			local at = (i - 1) * CELLS + j
			local h = heights[at]
			local east = heights[(math.min(i + 1, CELLS) - 1) * CELLS + j]
			local west = heights[(math.max(i - 1, 1) - 1) * CELLS + j]
			local north = heights[(i - 1) * CELLS + math.min(j + 1, CELLS)]
			local south = heights[(i - 1) * CELLS + math.max(j - 1, 1)]
			local slope = math.max(math.abs(east - west), math.abs(north - south)) / 8
			local skin = surface(kinds[at], h, slope, x, z0 + j * 4 - 2)
			for k = 1, layers do
				local bottom = BOTTOM + (k - 1) * 4
				local solid = math.clamp((h - LIFT - bottom) / 4, 0, 1)
				if solid > 0 then
					matY[k][j] = if bottom > h - SKIN then skin else Enum.Material.Rock
					occY[k][j] = solid
				elseif bottom < IslandPlan.WATER_TOP then
					matY[k][j] = WATER
					occY[k][j] = math.clamp((IslandPlan.WATER_TOP - bottom) / 4, 0, 1)
				end
			end
		end
		materials[i] = matY
		occupancy[i] = occY
	end
	local region = Region3.new(Vector3.new(x0, BOTTOM, z0), Vector3.new(x0 + CHUNK, yTop, z0 + CHUNK))
	terrain:WriteVoxels(region, 4, materials, occupancy)
	return true
end

-- Rows are counted from the south edge of the plan box, 1 to rowCount().
function BuildIsland.rows(first: number, last: number): string
	local terrain = Workspace.Terrain
	local box = IslandPlan.BOX
	local written, skipped = 0, 0
	for row = first, math.min(last, BuildIsland.rowCount()) do
		local z0 = box.z0 + (row - 1) * CHUNK
		local x0 = box.x0
		while x0 < box.x1 do
			if chunk(terrain, x0, z0) then
				written += 1
				task.wait()
			else
				skipped += 1
			end
			x0 += CHUNK
		end
		task.wait()
	end
	return `rows {first} to {last}: {written} chunks written, {skipped} open sea`
end

function BuildIsland.build(): string
	BuildIsland.prepare()
	return BuildIsland.rows(1, BuildIsland.rowCount())
end

return BuildIsland
