--!strict
-- Studio tool (docs/plans/island-natural.md): plants the island outside the districts. Run from the Edit command
-- bar after BuildIsland, then save the place:
--   require(game.ServerStorage.Tools.BuildNature).build()
-- Trees stand in groves (a noise field decides where), never on a district pad, a coast road or a beach:
-- palms near the shore, broadleaf trees on the low ground, pines on the hills, boulders on the heights.
-- Everything is built-in parts in Workspace.Map.Nature, one model per 512-stud cell, same result every run.

local Workspace = game:GetService("Workspace")

local IslandPlan = require(script.Parent.IslandPlan)

local BuildNature = {}

local SPACING = 84 -- studs between candidate spots
local CELL = 512
local TRUNK = Color3.fromRGB(104, 78, 56)
local PALM_TRUNK = Color3.fromRGB(150, 122, 88)
local LEAVES = {
	Color3.fromRGB(64, 122, 62),
	Color3.fromRGB(78, 138, 66),
	Color3.fromRGB(54, 106, 58),
	Color3.fromRGB(92, 146, 70),
}
local PINE = { Color3.fromRGB(38, 84, 58), Color3.fromRGB(46, 96, 64) }
local STONE = { Color3.fromRGB(128, 128, 124), Color3.fromRGB(108, 110, 112), Color3.fromRGB(146, 142, 134) }

local made = 0

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Parent = parent
	made += 1
	return p
end

-- An upright cylinder: diameter d, height h, its centre at pos.
local function column(parent: Instance, d: number, h: number, pos: Vector3, color: Color3, wood: boolean): Part
	local material = if wood then Enum.Material.Wood else Enum.Material.Grass
	local upright = CFrame.new(pos) * CFrame.Angles(0, 0, math.pi / 2)
	local p = part(parent, Vector3.new(h, d, d), upright, color, material)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function solid(p: Part)
	p.CanCollide = true
	p.CanQuery = true
end

local function broadleaf(parent: Instance, base: Vector3, rng: Random)
	local tall = rng:NextNumber(13, 20)
	solid(column(parent, 2.4, tall + 2, base + Vector3.new(0, tall / 2 - 1, 0), TRUNK, true))
	local leaf = LEAVES[rng:NextInteger(1, #LEAVES)]
	local wide = rng:NextNumber(15, 22)
	local crown = part(
		parent,
		Vector3.new(wide, wide * 0.8, wide),
		CFrame.new(base + Vector3.new(0, tall + wide * 0.22, 0)),
		leaf,
		Enum.Material.Grass
	)
	crown.Shape = Enum.PartType.Ball
	local side = wide * 0.62
	local off = Vector3.new(rng:NextNumber(-5, 5), -wide * 0.18, rng:NextNumber(-5, 5))
	local second = part(
		parent,
		Vector3.new(side, side, side),
		CFrame.new(crown.Position + off),
		LEAVES[rng:NextInteger(1, #LEAVES)],
		Enum.Material.Grass
	)
	second.Shape = Enum.PartType.Ball
end

local function pine(parent: Instance, base: Vector3, rng: Random)
	local tall = rng:NextNumber(26, 40)
	solid(column(parent, 2, tall * 0.45, base + Vector3.new(0, tall * 0.2, 0), TRUNK, true))
	local leaf = PINE[rng:NextInteger(1, #PINE)]
	local widths = { 15, 11, 6.5 }
	for tier = 1, 3 do
		local y = tall * (0.26 + 0.25 * (tier - 1))
		column(parent, widths[tier], tall * 0.27, base + Vector3.new(0, y, 0), leaf, false)
	end
end

local function palm(parent: Instance, base: Vector3, rng: Random)
	local lean = CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(rng:NextNumber(0.04, 0.16), 0, 0)
	local at = CFrame.new(base - Vector3.new(0, 2, 0)) * lean
	local top = at
	for seg = 1, 3 do
		local piece = column(parent, 2 - seg * 0.25, 9, at.Position, PALM_TRUNK, true)
		piece.CFrame = at * CFrame.new(0, 4.5, 0) * CFrame.Angles(0, 0, math.pi / 2)
		if seg == 1 then
			solid(piece)
		end
		at = at * CFrame.new(0, 9, 0) * CFrame.Angles(0.06, 0, 0)
		top = at
	end
	for frond = 1, 6 do
		local turn = CFrame.Angles(0, frond * math.pi / 3 + rng:NextNumber(-0.2, 0.2), 0)
		local cf = CFrame.new(top.Position) * turn * CFrame.Angles(-0.42, 0, 0) * CFrame.new(0, 0, -6.5)
		part(parent, Vector3.new(3, 0.4, 13), cf, LEAVES[1 + frond % 2], Enum.Material.Grass)
	end
end

local function boulder(parent: Instance, base: Vector3, rng: Random)
	local s = rng:NextNumber(5, 15)
	local cf = CFrame.new(base + Vector3.new(0, s * 0.2, 0))
		* CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), rng:NextNumber(0, 3))
	local rock = part(
		parent,
		Vector3.new(s, s * rng:NextNumber(0.55, 0.9), s * rng:NextNumber(0.7, 1.2)),
		cf,
		STONE[rng:NextInteger(1, #STONE)],
		Enum.Material.Slate
	)
	solid(rock)
end

function BuildNature.build(): string
	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		error("Workspace.Map is missing")
	end
	local old = map:FindFirstChild("Nature")
	if old ~= nil then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Nature"
	folder.Parent = map
	made = 0
	local rng = Random.new(20261220)
	local box = IslandPlan.BOX
	local trees, rocks = 0, 0
	local cx = box.x0
	while cx < box.x1 do
		local cz = box.z0
		while cz < box.z1 do
			local grove = Instance.new("Model")
			grove.Name = "Grove"
			local x = cx + SPACING / 2
			while x < cx + CELL do
				local z = cz + SPACING / 2
				while z < cz + CELL do
					local px = x + rng:NextNumber(-34, 34)
					local pz = z + rng:NextNumber(-34, 34)
					local roll = rng:NextNumber()
					local shore = IslandPlan.shore(px, pz)
					if shore > 40 and IslandPlan.padDistance(px, pz) > 70 then
						local road = IslandPlan.nearestRoad(px, pz)
						local h, kind = IslandPlan.height(px, pz)
						local east = IslandPlan.height(px + 6, pz)
						local north = IslandPlan.height(px, pz + 6)
						local slope = math.abs(east - h) + math.abs(north - h)
						if kind == "land" and road > 46 and slope < 7 then
							local wood = math.noise(px / 520, 31.7, pz / 520)
								+ 0.5 * math.noise(px / 170, 7.9, pz / 170)
							local base = Vector3.new(px, h - 1.2, pz)
							if h > 150 and roll < 0.1 then
								boulder(grove, base, rng)
								rocks += 1
							elseif shore < 210 and h < 16 then
								if roll < 0.2 then
									palm(grove, base, rng)
									trees += 1
								end
							elseif wood > 0.08 or roll < 0.05 then
								if h > 70 then
									pine(grove, base, rng)
								else
									broadleaf(grove, base, rng)
								end
								trees += 1
							end
						end
					end
					z += SPACING
				end
				x += SPACING
			end
			if #grove:GetChildren() > 0 then
				grove.Parent = folder
				task.wait()
			else
				grove:Destroy()
			end
			cz += CELL
		end
		cx += CELL
	end
	return `nature: {trees} trees, {rocks} boulders, {made} parts`
end

return BuildNature
