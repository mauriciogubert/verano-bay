--!strict
-- Studio tool: lays the winding coast roads of IslandPlan.ROADS as drivable asphalt. Run from the Edit command bar
-- after BuildIsland (the terrain tool), then save the place:
--   require(game.ServerStorage.Tools.BuildCoastRoads).build()
-- Re-running is safe: Workspace.Map.CoastRoads is destroyed and rebuilt from scratch.
--   * One asphalt slab per pair of road samples, its top face on the sample height plus ROAD_LIFT.
--   * A yellow centre dash on every second segment.
--   * Guard rails (and posts) on the side of a segment where the ground drops away more than 7 studs.

local Workspace = game:GetService("Workspace")

local IslandPlan = require(script.Parent.IslandPlan)

local BuildCoastRoads = {}

local ASPHALT = Color3.fromRGB(58, 60, 64)
local LINE = Color3.fromRGB(214, 178, 44)
local RAIL = Color3.fromRGB(196, 200, 204)

local SEGMENTS_PER_STRETCH = 40
local RAIL_OFFSET = 21.5
local DROP_PROBE = 36
local DROP_LIMIT = 7
local GUARD_RADIUS = 150

local partCount = 0

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.CanCollide = collide
	if not collide then
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	partCount += 1
	return p
end

-- The pad (City or Harborside) that holds this point, or nil.
local function guardedPad(x: number, z: number): string?
	for _, pad in IslandPlan.PADS do
		if pad.name == "City" or pad.name == "Harborside" then
			if x >= pad.x0 and x <= pad.x1 and z >= pad.z0 and z <= pad.z1 then
				return pad.name
			end
		end
	end
	return nil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Builds one segment (sample i to i + 1) into `parent`; returns true when anything was made.
local function buildSegment(parent: Instance, samples: { IslandPlan.Sample }, i: number): boolean
	local a, b = samples[i], samples[i + 1]
	local lift = Vector3.new(0, IslandPlan.ROAD_LIFT, 0)
	local aTop, bTop = a.pos + lift, b.pos + lift
	local length = (bTop - aTop).Magnitude
	if length < 0.01 then
		return false
	end
	local midTop = (aTop + bTop) / 2

	-- Skip guard: inside the City / Harborside pads, away from the road's own ends.
	if IslandPlan.padDistance(midTop.X, midTop.Z) <= 0 and guardedPad(midTop.X, midTop.Z) ~= nil then
		local first, last = flat(samples[1].pos), flat(samples[#samples].pos)
		local here = flat(midTop)
		if (here - first).Magnitude > GUARD_RADIUS and (here - last).Magnitude > GUARD_RADIUS then
			return false
		end
	end

	-- `base` sits on the asphalt's top face, looking along the road; local +X is the right-hand side.
	local base = CFrame.lookAt(midTop, midTop + (bTop - aTop).Unit)

	-- Four studs deep, so no daylight shows under the edges where the ground falls away.
	local roadSize = Vector3.new(IslandPlan.ROAD_WIDTH, 4, length + 1.5)
	makePart(parent, "Road", roadSize, base * CFrame.new(0, -2, 0), ASPHALT, Enum.Material.Asphalt, true)

	if i % 2 == 0 then
		local lineSize = Vector3.new(0.8, 0.1, length * 0.9)
		makePart(parent, "Line", lineSize, base * CFrame.new(0, 0.08, 0), LINE, Enum.Material.SmoothPlastic, false)
	end

	local dir = a.dir
	local right = Vector3.new(-dir.Z, 0, dir.X)
	for _, side in { -1, 1 } do
		local probe = midTop + right * (side * DROP_PROBE)
		local g = IslandPlan.ground(probe.X, probe.Z)
		if midTop.Y - IslandPlan.ROAD_LIFT - g > DROP_LIMIT then
			local railSize = Vector3.new(0.6, 1.2, length + 0.5)
			local railCf = base * CFrame.new(side * RAIL_OFFSET, 2.2, 0)
			makePart(parent, "Rail", railSize, railCf, RAIL, Enum.Material.Metal, true)
			if i % 2 == 0 then
				local postCf = base * CFrame.new(side * RAIL_OFFSET, 0.1, 0)
				makePart(parent, "Post", Vector3.new(0.8, 3, 0.8), postCf, RAIL, Enum.Material.Metal, true)
			end
		end
	end
	return true
end

function BuildCoastRoads.build(): string
	local map = Workspace:FindFirstChild("Map")
	if map == nil then
		error("Workspace.Map is missing")
	end
	local old = map:FindFirstChild("CoastRoads")
	if old ~= nil then
		old:Destroy()
	end
	partCount = 0

	local root = Instance.new("Folder")
	root.Name = "CoastRoads"
	root.Parent = map

	local allSamples = IslandPlan.roadSamples()
	local roadCount, segmentCount = 0, 0
	for _, road in IslandPlan.ROADS do
		local samples = allSamples[road.name]
		if samples ~= nil and #samples >= 2 then
			roadCount += 1
			local roadFolder = Instance.new("Folder")
			roadFolder.Name = road.name
			roadFolder.Parent = root
			local stretchIndex = 0
			local i = 1
			while i < #samples do
				stretchIndex += 1
				local stretch = Instance.new("Model")
				stretch.Name = "Stretch" .. stretchIndex
				local last = math.min(i + SEGMENTS_PER_STRETCH - 1, #samples - 1)
				for s = i, last do
					if buildSegment(stretch, samples, s) then
						segmentCount += 1
					end
				end
				stretch.Parent = roadFolder
				task.wait()
				i = last + 1
			end
		end
	end
	return string.format("coast roads: %d roads, %d segments, %d parts", roadCount, segmentCount, partCount)
end

return BuildCoastRoads
