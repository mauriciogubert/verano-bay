--!strict
-- Studio tool: run after BendCity, from the Edit command bar, then save the place:
--   require(game.ServerStorage.Tools.RestyleCity).build()
-- 1. clearLanes: buildings the bend pushed over a traffic lane are pulled towards their block's centre.
-- 2. facades: each Downtown tower gets one of five looks. The fins and bands DressCity made become stone piers and
--    floor slabs in front of dark glass, so a new look costs no extra parts. Only signature towers keep neon edges.
-- 3. shopfronts: street-level glass, signs' fascia and awnings on every tower face.
-- Safe to run again.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)

local RestyleCity = {}

type Style = {
	name: string,
	glass: Color3,
	reflect: number,
	pier: Color3,
	slab: Color3,
	material: Enum.Material,
	pierWidth: number,
	slabHeight: number,
	neon: boolean,
}

local STYLES: { Style } = {
	{ name = "Limestone", glass = Color3.fromRGB(38, 44, 50), reflect = 0.08, pier = Color3.fromRGB(214, 203, 180), slab = Color3.fromRGB(196, 184, 160), material = Enum.Material.Limestone, pierWidth = 4.5, slabHeight = 5, neon = false },
	{ name = "Brick", glass = Color3.fromRGB(44, 46, 48), reflect = 0.05, pier = Color3.fromRGB(142, 82, 62), slab = Color3.fromRGB(186, 170, 148), material = Enum.Material.Brick, pierWidth = 6, slabHeight = 4, neon = false },
	{ name = "Bronze", glass = Color3.fromRGB(74, 56, 40), reflect = 0.2, pier = Color3.fromRGB(92, 70, 48), slab = Color3.fromRGB(64, 50, 38), material = Enum.Material.Metal, pierWidth = 1.2, slabHeight = 2, neon = false },
	{ name = "WhiteConcrete", glass = Color3.fromRGB(52, 74, 84), reflect = 0.14, pier = Color3.fromRGB(226, 226, 220), slab = Color3.fromRGB(236, 236, 230), material = Enum.Material.Concrete, pierWidth = 2, slabHeight = 6, neon = false },
	{ name = "BlueGlass", glass = Color3.fromRGB(46, 72, 98), reflect = 0.24, pier = Color3.fromRGB(150, 160, 168), slab = Color3.fromRGB(124, 134, 144), material = Enum.Material.Metal, pierWidth = 0.8, slabHeight = 1.2, neon = true },
}

-- The parts standing within `margin` of a building's footprint (the building itself included).
local function cluster(block: Instance, b: BasePart, margin: number): { BasePart }
	local list = {}
	local others: { BasePart } = {}
	for _, o in block:GetChildren() do
		if o.Name == "Building" and o ~= b and o:IsA("BasePart") then
			table.insert(others, o)
		end
	end
	local function gap(to: BasePart, p: Vector3): number
		local l = to.CFrame:PointToObjectSpace(p)
		return math.max(math.abs(l.X) - to.Size.X / 2, math.abs(l.Z) - to.Size.Z / 2)
	end
	for _, d in block:GetDescendants() do
		if not d:IsA("BasePart") or (d.Parent :: Instance).Name == "Pavement" or (d.Name == "Building" and d ~= b) then
			continue
		end
		local mine = gap(b, d.Position)
		if mine > margin then
			continue
		end
		local closest = true
		for _, o in others do
			if gap(o, d.Position) < mine then
				closest = false
			end
		end
		if closest then
			table.insert(list, d)
		end
	end
	return list
end

local function blockModels(map: any): { Instance }
	local list = {}
	for _, folder in { map.Downtown.Blocks, map.Eastside.Blocks } do
		for _, b in folder:GetChildren() do
			if b:FindFirstChild("Building") then
				table.insert(list, b)
			end
		end
	end
	return list
end

-- Distance from a building's walls to the nearest lane centre line (negative: the lane is inside).
local function laneGap(b: BasePart, lanes: { Vector3 }): number
	local best = math.huge
	for _, p in lanes do
		local l = b.CFrame:PointToObjectSpace(p)
		best = math.min(best, math.max(math.abs(l.X) - b.Size.X / 2, math.abs(l.Z) - b.Size.Z / 2))
	end
	return best
end

function RestyleCity.clearLanes(map: any): number
	local graph = RoadGraph.fromTag("RoadNode")
	local points: { Vector3 } = {}
	for _, e in graph.edges do
		local n = math.max(1, math.ceil(e.length / 10))
		for k = 0, n do
			table.insert(points, e.a:Lerp(e.b, k / n))
		end
	end
	local moved = 0
	for n, block in blockModels(map) do
		local pave = block:FindFirstChild("Pavement") :: Model
		local c = pave:GetBoundingBox().Position
		local lanes = {}
		for _, p in points do
			if math.abs(p.X - c.X) < 300 and math.abs(p.Z - c.Z) < 300 then
				table.insert(lanes, p)
			end
		end
		for _, b in block:GetChildren() do
			if b.Name ~= "Building" or not b:IsA("BasePart") or laneGap(b, lanes) >= 12 then
				continue
			end
			local parts = cluster(block, b, 9)
			local dir = (c - b.Position) * Vector3.new(1, 0, 1)
			local total = Vector3.zero
			for _ = 1, 12 do
				total += dir.Unit * 3
				for _, p in parts do
					p.CFrame += dir.Unit * 3
				end
				if laneGap(b, lanes) >= 12 then
					break
				end
			end
			moved += 1
		end
		if n % 8 == 0 then
			task.wait()
		end
	end
	return moved
end

local function piece(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Parent = parent
	return p
end

local AWNINGS = { Color3.fromRGB(150, 46, 42), Color3.fromRGB(38, 84, 72), Color3.fromRGB(44, 62, 96), Color3.fromRGB(196, 150, 62), Color3.fromRGB(70, 66, 62) }

local function shopfronts(b: BasePart, style: Style, rng: Random)
	local old = b:FindFirstChild("Shopfronts")
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = "Shopfronts"
	local base = b.CFrame * CFrame.new(0, -b.Size.Y / 2, 0)
	for side = 0, 3 do
		local deep = if side % 2 == 0 then b.Size.Z else b.Size.X
		local wide = if side % 2 == 0 then b.Size.X else b.Size.Z
		local face = base * CFrame.Angles(0, math.rad(90 * side), 0) * CFrame.new(0, 0, -deep / 2)
		piece(model, "Glazing", Vector3.new(wide - 8, 11, 0.4), face * CFrame.new(0, 6.5, -2.6), Color3.fromRGB(255, 222, 170), Enum.Material.Glass).Transparency = 0.15
		piece(model, "Fascia", Vector3.new(wide + 6, 3, 3), face * CFrame.new(0, 14, -2), style.slab, style.material)
		piece(model, "Plinth", Vector3.new(wide + 5, 1.2, 3), face * CFrame.new(0, 0.6, -2), Color3.fromRGB(72, 72, 74), Enum.Material.Granite)
		local shops = 4
		local span = (wide - 8) / shops
		for k = 1, shops do
			local x = -(wide - 8) / 2 + span * (k - 0.5)
			piece(model, "Pier", Vector3.new(2, 12.5, 3), face * CFrame.new(x - span / 2, 6.3, -2), style.pier, style.material)
			if rng:NextNumber() < 0.6 then
				piece(model, "Awning", Vector3.new(span - 5, 0.4, 5), face * CFrame.new(x, 11, -5.4) * CFrame.Angles(math.rad(-20), 0, 0), AWNINGS[rng:NextInteger(1, #AWNINGS)], Enum.Material.Fabric)
			end
		end
	end
	model.Parent = b
end

function RestyleCity.facades(map: any): number
	local count = 0
	for n, block in map.Downtown.Blocks:GetChildren() do
		if block:FindFirstChild("Building") == nil then
			continue
		end
		local rng = Random.new(8100 + n * 37)
		for _, b in block:GetChildren() do
			if b.Name ~= "Building" or not b:IsA("BasePart") then
				continue
			end
			-- Low buildings are masonry; the tall ones are mostly glass.
			local pick = if b.Size.Y < 110 then rng:NextInteger(1, 2) elseif b.Size.Y < 220 then rng:NextInteger(1, 5) else rng:NextInteger(3, 5)
			local style = STYLES[pick]
			local parts = cluster(block, b, 9)
			b.Color = style.glass
			b.Reflectance = style.reflect
			b:SetAttribute("Style", style.name)
			for _, p in parts do
				local s = p.Size
				if p.Name == "Fin" then
					p.Color, p.Material = style.pier, style.material
					p.Size = if s.X < s.Z then Vector3.new(style.pierWidth, s.Y, b.Size.Z + 2.4) else Vector3.new(b.Size.X + 2.4, s.Y, style.pierWidth)
				elseif p.Name == "Band" then
					p.Color, p.Material = style.slab, style.material
					p.Size = Vector3.new(b.Size.X + 1.6, style.slabHeight, b.Size.Z + 1.6)
				elseif p.Name == "Edge" or p.Name == "Crown" then
					if not style.neon then
						CollectionService:RemoveTag(p, "NightNeon")
						p.Color, p.Material = style.pier, style.material
						if p.Name == "Edge" then
							p.Size = Vector3.new(math.max(3, style.pierWidth), s.Y, math.max(3, style.pierWidth))
						end
					end
				end
			end
			shopfronts(b, style, rng)
			count += 1
		end
		task.wait()
	end
	return count
end

function RestyleCity.build(): { [string]: number }
	local map = Workspace:FindFirstChild("Map") :: any
	return { pulledBack = RestyleCity.clearLanes(map), towers = RestyleCity.facades(map) }
end

return RestyleCity
