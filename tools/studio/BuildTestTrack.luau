--!strict
-- Studio tool (GAME_PROMPT 6.2 tools/): builds Workspace.TestTrack for Phase 1 on the
-- Baseplate (top at y = 0). Run from the Edit command bar, then save the place:
--   require(game.ServerStorage.Tools.BuildTestTrack).build()
-- Rebuilding replaces the old TestTrack. Cars drive toward -Z from the lot.
--
-- Layout (studs):
--   Lot      pads at x = -100/-80/-60, z = 20 (VehicleService spawns the 3 cars here)
--   Oval     straights z = -400 and -700, x -300..300; turn radius 150; road 40 wide
--   Slalom   x = -380, z 80..-280, a cone every 40 studs
--   Jump     x = 150: 12 deg ramp up to 8 studs, 40-stud gap, landing ramp
--   Hill     x = 300: 14 deg climb to 29 studs, 60-stud top, descent
--   Block    center (620, -150): 320 x 320 block, 14-stud sidewalks behind 0.5-stud curbs,
--            48-stud streets around it (Downtown dimensions, 7.2)

local BuildTestTrack = {}

-- Phase 2: Downtown sits at the origin, so the whole track is built as laid out below
-- and then moved by this offset (south of Downtown). Coordinates in this file are
-- before the offset.
BuildTestTrack.OFFSET = require(game:GetService("ReplicatedStorage").Shared.Config.City).TEST_TRACK_OFFSET

BuildTestTrack.OVAL = {
	centerZ = -550,
	halfStraight = 300, -- straights run x = -300..300
	radius = 150,
	roadWidth = 40,
}

local ASPHALT = Color3.fromRGB(45, 45, 50)
local CONCRETE = Color3.fromRGB(170, 170, 165)

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Flat road slab whose top sits at y = 0.05.
local function road(parent: Instance, name: string, sizeX: number, sizeZ: number, cf: CFrame)
	return part(parent, name, Vector3.new(sizeX, 0.1, sizeZ), cf, ASPHALT, Enum.Material.Asphalt)
end

-- A slab pitched so a car driving toward -Z climbs (angle > 0) or descends (angle < 0).
-- startZ is where it meets the ground (climb) or where it starts at height (descend).
local function ramp(parent: Instance, name: string, x: number, startZ: number, startY: number, length: number, angleDeg: number, width: number)
	local a = math.rad(angleDeg)
	local thickness = 2
	local dz = -length / 2 * math.cos(a)
	local dy = length / 2 * math.sin(a)
	-- Center sits so the top surface passes through (startZ, startY).
	local center = Vector3.new(x, startY + dy - thickness / 2 * math.cos(a), startZ + dz - thickness / 2 * math.sin(a))
	return part(parent, name, Vector3.new(width, thickness, length), CFrame.new(center) * CFrame.Angles(a, 0, 0), CONCRETE, Enum.Material.Concrete)
end

local function buildLot(track: Folder)
	local lot = Instance.new("Folder")
	lot.Name = "Lot"
	lot.Parent = track
	for i, id in { "KaitoMino", "HaldenBrawler", "HaldenSentinel" } do
		local pad = part(lot, "Pad_" .. id, Vector3.new(12, 0.1, 22), CFrame.new(-120 + i * 20, 0, 20), Color3.fromRGB(60, 90, 140))
		pad.Transparency = 0.3
	end
	road(lot, "LotApron", 80, 60, CFrame.new(-80, -0.01, 15))
end

local function buildOval(track: Folder)
	local o = BuildTestTrack.OVAL
	local oval = Instance.new("Folder")
	oval.Name = "Oval"
	oval.Parent = track
	local length = o.halfStraight * 2
	road(oval, "StraightNear", length, o.roadWidth, CFrame.new(0, 0, o.centerZ + o.radius))
	road(oval, "StraightFar", length, o.roadWidth, CFrame.new(0, 0, o.centerZ - o.radius))
	local segments = 28
	for _, side in { -1, 1 } do
		local cx = side * o.halfStraight
		for i = 0, segments - 1 do
			local a = (i + 0.5) / segments * math.pi -- 0..pi around the turn
			local x = cx + side * math.sin(a) * o.radius
			local z = o.centerZ + math.cos(a) * o.radius
			local segLength = math.pi * (o.radius + o.roadWidth / 2) / segments + 1
			-- Turn the slab's long (Z) axis along the curve's tangent.
			local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, side * (a + math.pi / 2), 0)
			road(oval, `Turn{side > 0 and "E" or "W"}{i}`, o.roadWidth, segLength, cf)
		end
	end
	-- Center line marks on the straights.
	for _, z in { o.centerZ + o.radius, o.centerZ - o.radius } do
		for x = -o.halfStraight + 10, o.halfStraight - 10, 30 do
			part(oval, "Mark", Vector3.new(12, 0.12, 0.6), CFrame.new(x, 0, z), Color3.fromRGB(230, 230, 230), Enum.Material.SmoothPlastic).CanCollide = false
		end
	end
end

local function buildSlalom(track: Folder)
	local slalom = Instance.new("Folder")
	slalom.Name = "Slalom"
	slalom.Parent = track
	road(slalom, "Pad", 40, 380, CFrame.new(-380, 0, -100))
	local i = 0
	for z = 60, -260, -40 do
		i += 1
		-- Cones are markers only (no collision), so they never need resetting.
		local cone = part(slalom, "Cone" .. i, Vector3.new(1.4, 2.4, 1.4), CFrame.new(-380, 1.25, z), Color3.fromRGB(255, 120, 20), Enum.Material.SmoothPlastic)
		cone.Shape = Enum.PartType.Cylinder
		cone.Size = Vector3.new(2.4, 1.4, 1.4)
		cone.CFrame = CFrame.new(-380, 1.25, z) * CFrame.Angles(0, 0, math.rad(90))
		cone.CanCollide = false
		cone.CanQuery = false
	end
end

local function buildJump(track: Folder)
	local jump = Instance.new("Folder")
	jump.Name = "Jump"
	jump.Parent = track
	local x, width = 150, 26
	road(jump, "RunUp", width, 200, CFrame.new(x, 0, 100))
	local angle = 12
	local length = 8 / math.sin(math.rad(angle)) -- climbs 8 studs
	ramp(jump, "RampUp", x, 0, 0, length, angle, width)
	local topZ = -length * math.cos(math.rad(angle))
	local landStart = topZ - 40
	ramp(jump, "Landing", x, landStart, 6, 6 / math.sin(math.rad(8)), -8, width)
	local landEnd = landStart - 6 / math.tan(math.rad(8))
	road(jump, "RunOut", width, 200, CFrame.new(x, 0, landEnd - 100))
end

local function buildHill(track: Folder)
	local hill = Instance.new("Folder")
	hill.Name = "Hill"
	hill.Parent = track
	local x, width, angle, rise = 300, 30, 14, 29
	local length = rise / math.sin(math.rad(angle))
	local run = rise / math.tan(math.rad(angle))
	road(hill, "RunUp", width, 120, CFrame.new(x, 0, 60))
	ramp(hill, "Climb", x, 0, 0, length, angle, width)
	part(hill, "Top", Vector3.new(width, rise, 60), CFrame.new(x, rise / 2, -run - 30), CONCRETE, Enum.Material.Concrete)
	ramp(hill, "Descent", x, -run - 60, rise, length, -angle, width)
	road(hill, "RunOut", width, 120, CFrame.new(x, 0, -2 * run - 60 - 60))
end

local function buildBlock(track: Folder)
	local block = Instance.new("Folder")
	block.Name = "CityBlock"
	block.Parent = track
	local cx, cz = 620, -150
	local inner, sidewalk, street = 320, 14, 48
	local outer = inner + 2 * sidewalk + 2 * street
	road(block, "Streets", outer, outer, CFrame.new(cx, 0, cz))
	local curbH = 0.5
	local walkOuter = inner + 2 * sidewalk
	local y = curbH / 2
	part(block, "SidewalkN", Vector3.new(walkOuter, curbH, sidewalk), CFrame.new(cx, y, cz - inner / 2 - sidewalk / 2), CONCRETE, Enum.Material.Concrete)
	part(block, "SidewalkS", Vector3.new(walkOuter, curbH, sidewalk), CFrame.new(cx, y, cz + inner / 2 + sidewalk / 2), CONCRETE, Enum.Material.Concrete)
	part(block, "SidewalkW", Vector3.new(sidewalk, curbH, inner), CFrame.new(cx - inner / 2 - sidewalk / 2, y, cz), CONCRETE, Enum.Material.Concrete)
	part(block, "SidewalkE", Vector3.new(sidewalk, curbH, inner), CFrame.new(cx + inner / 2 + sidewalk / 2, y, cz), CONCRETE, Enum.Material.Concrete)
	part(block, "Lawn", Vector3.new(inner, curbH, inner), CFrame.new(cx, y, cz), Color3.fromRGB(80, 130, 70), Enum.Material.Grass)
	part(block, "Building", Vector3.new(220, 60, 220), CFrame.new(cx, curbH + 30, cz), Color3.fromRGB(150, 145, 140), Enum.Material.Concrete)
	-- Lane marks down the middle of each street.
	local mid = inner / 2 + sidewalk + street / 2
	for _, sign in { -1, 1 } do
		for t = -outer / 2 + 20, outer / 2 - 20, 30 do
			part(block, "Mark", Vector3.new(12, 0.12, 0.6), CFrame.new(cx + t, 0, cz + sign * mid), Color3.fromRGB(230, 200, 60)).CanCollide = false
			part(block, "Mark", Vector3.new(0.6, 0.12, 12), CFrame.new(cx + sign * mid, 0, cz + t), Color3.fromRGB(230, 200, 60)).CanCollide = false
		end
	end
end

function BuildTestTrack.build(): Folder
	local old = workspace:FindFirstChild("TestTrack")
	if old then
		old:Destroy()
	end
	local track = Instance.new("Folder")
	track.Name = "TestTrack"
	buildLot(track)
	buildOval(track)
	buildSlalom(track)
	buildJump(track)
	buildHill(track)
	buildBlock(track)
	local shift = CFrame.new(BuildTestTrack.OFFSET)
	for _, inst in track:GetDescendants() do
		if inst:IsA("BasePart") then
			inst.CFrame = shift * inst.CFrame
		end
	end
	track.Parent = workspace
	return track
end

return BuildTestTrack
