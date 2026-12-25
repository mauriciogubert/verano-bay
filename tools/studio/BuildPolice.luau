-- Studio tool: district police stations, the pads and exits the police use, and the army base.
--   require(game.ServerStorage.Tools.BuildPolice:Clone()).build()        run after BuildDistricts and BuildTraffic; safe to run again
-- Tags it leaves for the game: PoliceStation (door, attributes Label, Station), PoliceExit (a CFrame on the street where
-- cars roll out), PoliceHelipad (with a parked helicopter beside it), ArmyExit, ArmyPost, ArmyVehicle, RestrictedZone
-- (attributes Crime, Label).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V = Vector3.new
local Kit = ServerStorage.Kit
local M = {}

-- name, x, z, yaw, lot w, d, what stood there before
M.STATIONS = {
	{ "Uptown", 654, 1794, 0, 110, 80, "NB_Library" },
	{ "Eastside", 2021.6, -452.2, 16, 130, 90, "NB_Grocer" },
	{ "Harborside", -2474, -865, 180, 120, 70, "HB_FishMarket" },
	{ "Southport", -1481.8, -1759.6, 24, 110, 80, "NB_Library" },
	{ "Palmera", 5246, -2198.8, -5, 123, 90, "LS_Pool" },
	{ "Sunfield", 4502.6, 1978, -94, 130, 90, "NB_Grocer" },
	{ "Baywood", 1603, -1881.5, -81, 130, 90, "NB_Grocer" },
	{ "Works", -2576, -3078.8, 168, 140, 120, "IN_Scrap" },
	{ "Valley", -1949, 2397, 0, 140, 120, "FM_Greenhouses" },
}
M.BASE = { x = -3901, z = 1880, half = 288 }

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch = true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function marker(parent, tag, cf, attrs, size)
	local p = part(parent, tag, size or V(4, 1, 4), cf, Color3.new(1, 1, 1))
	p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 1, false, false, false
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	CollectionService:AddTag(p, tag)
	return p
end
local function kit(parent, name, cf)
	local m = Kit[name]:Clone()
	local tints = {}
	for hex in string.gmatch(m:GetAttribute("Tints") or "", "#%x+") do
		table.insert(tints, Color3.fromHex(hex))
	end
	local paint = m:FindFirstChild("paint")
	if paint and #tints > 0 then
		-- the same place always gets the same colour
		paint.Color = tints[1 + math.floor(math.abs(cf.X * 7 + cf.Z * 13)) % #tints]
	end
	for _, d in m:GetDescendants() do
		if d:IsA("SurfaceGui") then
			local b = d.Parent
			d.MaxDistance = math.clamp(math.max(b.Size.X, b.Size.Y, b.Size.Z) * 22, 180, 900)
		end
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

local function parkedHeli(parent, cf)
	local m = Instance.new("Model")
	m.Name = "ParkedHeli"
	local body = kit(m, "PD_Heli", cf)
	body.Name = "Body"
	kit(m, "PD_Rotor", cf * CFrame.new(0, 10.5, -0.4) * CFrame.Angles(0, 0.4, 0))
	kit(m, "PD_TailRotor", cf * CFrame.new(0.6, 8.6, 18.6))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "paint" then
			p.CanCollide, p.CanQuery = false, false
		end
	end
	m.Parent = parent
	return m
end

local function folder()
	local old = Workspace.Map:FindFirstChild("Police")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Police"
	f.Parent = Workspace.Map
	return f
end

-- Whatever stands inside the oriented box goes: models by their pivot, single parts by their middle.
local function clear(cf, w, d, keep)
	local n = 0
	for _, area in Workspace.Map:GetChildren() do
		if keep[area.Name] then
			continue
		end
		for _, group in area:GetChildren() do
			for _, m in if group:IsA("Folder") then group:GetChildren() else {} do
				local at = if m:IsA("Model") then m:GetPivot().Position elseif m:IsA("BasePart") then m.Position else nil
				if at then
					local r = cf:PointToObjectSpace(at)
					if math.abs(r.X) < w / 2 and math.abs(r.Z) < d / 2 then
						m:Destroy()
						n += 1
					end
				end
			end
		end
	end
	return n
end

local KEEP = { Streets = true, Intersections = true, RoadGraph = true, WalkGraph = true, StopSigns = true, Garages = true, Police = true, Landmarks = true, HeistSites = true, Sites = true, Robberies = true }

local function exitNear(g, RoadGraph, pos)
	local edge, along = RoadGraph.nearestEdge(g, pos, function(e)
		local a, b = g.nodes[e.from], g.nodes[e.to]
		return a.kind == "lane" and b.kind == "lane" and a.intersection == "" and e.length > 12
	end)
	if edge == nil then
		return nil
	end
	local p = RoadGraph.pointOnEdge(edge, math.clamp(along or edge.length / 2, 4, edge.length - 4))
	local dir = V(edge.dir.X, 0, edge.dir.Z).Unit
	return CFrame.lookAt(p, p + dir), (p - pos).Magnitude
end

function M.stations(root, report)
	local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)
	local g = RoadGraph.fromTag("RoadNode")
	for _, s in M.STATIONS do
		local name, x, z, yaw, w, d, was = table.unpack(s)
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = root
		-- Ground level comes from what stood there, or the marker an earlier run left.
		local y
		for _, area in Workspace.Map:GetChildren() do
			local blocks = area:FindFirstChild("Blocks")
			for _, b in if blocks then blocks:GetChildren() else {} do
				if b.Name == was and (b:GetPivot().Position * V(1, 0, 1) - V(x, 0, z)).Magnitude < 12 then
					y = b:GetPivot().Position.Y
					b:Destroy()
				end
			end
		end
		y = y or M.LEVELS[name]
		M.LEVELS[name] = y
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(yaw), 0)
		clear(cf, w - 6, d - 6, KEEP)
		part(f, "Lot", V(w, 0.4, d), cf * CFrame.new(0, -0.15, 0), Color3.fromRGB(86, 90, 100), Enum.Material.Asphalt)
		kit(f, "PD_Station", cf * CFrame.new(0, 0, (d - 66) / 2 - 1))
		local at = cf * CFrame.new(0, 0, (d - 66) / 2 - 1)
		-- cruisers in the yard
		for i = 0, 1 do
			kit(f, "PC_HaldenSentinel", at * CFrame.new(22.8 + i * 9.2 * 2, 0.35, -21) * CFrame.Angles(0, if i == 0 then math.pi else 0, 0))
		end
		for _, side in { -1, 1 } do
			for k = -1, 1 do
				if w > 104 then
					kit(f, if k == 0 then "TR_Bush_A" else "TR_Birch", cf * CFrame.new(side * (w / 2 - 5), 0, k * d / 3))
				end
			end
		end
		-- a drive out to the road where the lot stands back from it
		local out = exitNear(g, RoadGraph, (at * CFrame.new(32, 0, -40)).Position)
		if out then
			local far = -cf:PointToObjectSpace(out.Position).Z - d / 2
			if far > 60 then
				local mid = cf * CFrame.new(26, 0, -d / 2 - far / 2 + 6)
				clear(mid, 34, far + 10, KEEP)
				part(f, "Drive", V(26, 0.3, far + 6), mid * CFrame.new(0, 0.02, 0), Color3.fromRGB(86, 90, 100), Enum.Material.Asphalt)
			end
		end
		marker(f, "PoliceStation", at * CFrame.new(-12.5, 3, -26), { Label = `{name} Police`, Station = name })
		local pad = marker(f, "PoliceHelipad", at * CFrame.new(-20, 28.8, 8), { Station = name })
		local heli = parkedHeli(f, pad.CFrame * CFrame.new(0, 0, -3))
		heli:SetAttribute("Station", name)
		local exit, far = exitNear(g, RoadGraph, (at * CFrame.new(32, 0, -40)).Position)
		if exit then
			marker(f, "PoliceExit", exit, { Station = name })
		end
		table.insert(report, `{name} y{math.round(y * 10) / 10} exit {if exit then math.round(far) else "none"}`)
	end
	-- Headquarters downtown.
	local hq = Workspace.Map.Landmarks.Blocks.VeranoPD
	local pivot = hq:GetPivot()
	local f = Instance.new("Folder")
	f.Name = "Downtown"
	f.Parent = root
	local exit, far = exitNear(g, RoadGraph, V(-594, 1, 540))
	if exit then
		marker(f, "PoliceExit", exit, { Station = "Downtown" })
	end
	local hit = Workspace:Raycast(V(-594, 400, 615), V(0, -400, 0))
	if hit then
		local pad = part(f, "Pad", V(1, 30, 30), CFrame.new(hit.Position + V(0, 0.5, 0)) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(89, 96, 108))
		pad.Shape = Enum.PartType.Cylinder
		local mark = marker(f, "PoliceHelipad", CFrame.new(hit.Position + V(0, 1, 0)), { Station = "Downtown" })
		local heli = parkedHeli(f, mark.CFrame)
		heli:SetAttribute("Station", "Downtown")
	end
	table.insert(report, `HQ exit {far} roof {hit and hit.Position.Y} pivot {pivot.Position}`)
end
M.LEVELS = { Uptown = 0.61, Eastside = 0.61, Harborside = 0.61, Southport = 0.05, Palmera = 3.05, Sunfield = 10.55, Baywood = -0.45, Works = 6.55, Valley = 8.4 }

function M.base(root, report)
	local B = M.BASE
	local f = Instance.new("Folder")
	f.Name = "Fort Gannet"
	f.Parent = root
	local y = 9
	local C = CFrame.new(B.x, y, B.z)
	local h = B.half
	table.insert(report, `base cleared {clear(C, h * 2 + 20, h * 2 + 20, KEEP)}`)
	local ground = part(f, "Yard", V(h * 2, 2, h * 2), C * CFrame.new(0, -1, 0), Color3.fromRGB(171, 164, 142), Enum.Material.Concrete)
	ground.CanCollide = true
	local tar = Color3.fromRGB(84, 87, 92)
	part(f, "Street", V(h * 2 - 40, 0.12, 40), C * CFrame.new(20, 0.02, 0), tar, Enum.Material.Asphalt)
	part(f, "Street", V(40, 0.12, h * 2 - 80), C * CFrame.new(-60, 0.04, 0), tar, Enum.Material.Asphalt)
	part(f, "Street", V(60, 0.3, 34), C * CFrame.new(h + 14, -0.12, 0), tar, Enum.Material.Asphalt)
	for i = -6, 6 do
		part(f, "Dash", V(14, 0.05, 0.8), C * CFrame.new(i * 36 + 20, 0.1, 0), Color3.fromRGB(232, 210, 90))
	end
	-- walls: 24 studs each; the gate is in the middle of the town side (+X)
	local n = math.floor(h * 2 / 24)
	for i = 0, n - 1 do
		local t = -h + (i + 0.5) * (h * 2 / n)
		kit(f, "ML_Wall", C * CFrame.new(t, 0, -h))
		kit(f, "ML_Wall", C * CFrame.new(t, 0, h) * CFrame.Angles(0, math.pi, 0))
		kit(f, "ML_Wall", C * CFrame.new(-h, 0, t) * CFrame.Angles(0, math.pi / 2, 0))
		if math.abs(t) > 32 then
			kit(f, "ML_Wall", C * CFrame.new(h, 0, t) * CFrame.Angles(0, -math.pi / 2, 0))
		end
	end
	kit(f, "ML_Gate", C * CFrame.new(h, 0, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		kit(f, "ML_Tower", C * CFrame.new(c[1] * (h - 14), 0, c[2] * (h - 14)) * CFrame.Angles(0, math.atan2(c[1], c[2]), 0))
	end
	-- hangars on the west side, open to the middle
	for i = -1, 1 do
		kit(f, "ML_Hangar", C * CFrame.new(-h + 60, 0, i * 150) * CFrame.Angles(0, -math.pi / 2, 0))
	end
	for i = 0, 2 do
		kit(f, "ML_Barracks", C * CFrame.new(60 + i * 78, 0, h - 60) * CFrame.Angles(0, math.pi / 2, 0))
	end
	kit(f, "ML_Barracks", C * CFrame.new(210, 0, 90))
	-- helipads with their helicopters
	for i = 0, 1 do
		local at = C * CFrame.new(60 + i * 90, 0.5, -h + 80)
		local pad = part(f, "Pad", V(1, 52, 52), at * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(100, 104, 98))
		pad.Shape = Enum.PartType.Cylinder
		for _, b in { { -5, 2.4, 18 }, { 5, 2.4, 18 } } do
			part(f, "Mark", V(b[2], 0.1, b[3]), at * CFrame.new(b[1], 0.5, 0), Color3.fromRGB(240, 240, 232))
		end
		part(f, "Mark", V(8, 0.1, 2.4), at * CFrame.new(0, 0.5, 0), Color3.fromRGB(240, 240, 232))
	end
	-- a line of parked trucks
	for i = 0, 5 do
		kit(f, "PC_HaldenBulwark", C * CFrame.new(20 + i * 16, 0, -60) * CFrame.Angles(0, 0, 0))
	end
	-- the ones that drive: two tanks and three trucks
	for i, v in { { "Juggernaut", -120, -150 }, { "Juggernaut", -120, 0 }, { "HaldenBulwark", -120, 138 }, { "HaldenBulwark", -120, 160 }, { "HaldenBulwark", 150, -60 } } do
		marker(f, "ArmyVehicle", C * CFrame.new(v[2], 0.2, v[3]) * CFrame.Angles(0, -math.pi / 2, 0), { Vehicle = v[1] })
	end
	for i, p in { { h - 16, -20 }, { h - 16, 20 }, { 120, 26 }, { 60, -40 }, { -60, 60 }, { -60, -90 }, { -150, 80 }, { 140, 120 }, { 40, -170 }, { -150, -75 } } do
		marker(f, "ArmyPost", C * CFrame.new(p[1], 0.5, p[2]) * CFrame.Angles(0, -math.pi / 2, 0), { Patrol = V(if i > 2 then 26 else 0, 0, if i > 2 then 18 else 6) })
	end
	marker(f, "RestrictedZone", C * CFrame.new(0, 20, 0), { Crime = "TrespassMilitary", Label = "Fort Gannet" }, V(h * 2 - 6, 90, h * 2 - 6))
	local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)
	local g = RoadGraph.fromTag("RoadNode")
	local exit, far = exitNear(g, RoadGraph, (C * CFrame.new(h + 28, 0, 0)).Position)
	if exit then
		marker(f, "ArmyExit", exit, {})
	end
	table.insert(report, `army exit {far}`)
	-- what fills the yard: containers, crates, floodlights
	local BOXC = { Color3.fromRGB(95, 107, 67), Color3.fromRGB(185, 168, 130), Color3.fromRGB(77, 87, 54) }
	for i = 0, 17 do
		local row, col = math.floor(i / 6), i % 6
		local at = C * CFrame.new(-190 + col * 12, 4.5, 205 + row * 24)
		if (i * 7) % 5 ~= 0 then
			local b = part(f, "Container", V(9, 9, 21), at, BOXC[1 + i % 3])
			for k = -3, 3 do
				part(f, "Rib", V(9.3, 8.4, 0.5), at * CFrame.new(0, 0, k * 3), BOXC[1 + i % 3]:Lerp(Color3.new(), 0.14)).CanCollide = false
			end
			if i % 4 == 0 then
				part(f, "Container", V(9, 9, 21), at * CFrame.new(0, 9, 0), BOXC[1 + (i + 1) % 3])
			end
			b.CanCollide = true
		end
	end
	for i, p in { { 0, 40 }, { 160, 40 }, { -100, -200 }, { 100, -120 }, { 200, 200 }, { -40, 180 }, { 230, -220 }, { -200, -230 } } do
		local pole = part(f, "Flood", V(1, 34, 1), C * CFrame.new(p[1], 17, p[2]), Color3.fromRGB(120, 124, 118))
		pole.CanCollide = true
		local lamp = part(f, "FloodLamp", V(7, 2.4, 1.2), C * CFrame.new(p[1], 34, p[2]) * CFrame.Angles(0, i, 0), Color3.fromRGB(255, 244, 214), Enum.Material.Neon)
		lamp.CanCollide = false
	end
	for i = 0, 9 do
		part(f, "Barrier", V(8, 3, 2), C * CFrame.new(h - 40 - math.floor(i / 2) * 20, 1.5, if i % 2 == 0 then -26 else 26), Color3.fromRGB(196, 190, 174))
	end
	-- fuel, crates, sandbags at the gate
	for i = 0, 3 do
		local c = Kit:FindFirstChild("SX_Crates")
		if c then
			kit(f, "SX_Crates", C * CFrame.new(-20 + i * 8, 0, 60) * CFrame.Angles(0, i, 0))
		end
	end
end

-- Other places nobody may be: the airfields and the power plants.
function M.zones(root, report)
	local f = Instance.new("Folder")
	f.Name = "Restricted"
	f.Parent = root
	local runway = Workspace.Map.HeistSites.PelicanFieldDecor:FindFirstChild("Runway")
	if runway then
		marker(f, "RestrictedZone", CFrame.new(runway.Position + V(0, 18, 0)), { Crime = "TrespassAirfield", Label = "Pelican Field runway" }, V(runway.Size.X, 40, runway.Size.Z))
	end
	local n = 0
	for _, area in Workspace.Map:GetChildren() do
		local blocks = area:FindFirstChild("Blocks")
		for _, b in if blocks then blocks:GetChildren() else {} do
			if b.Name == "IN_Power" or b.Name == "IN_Substation" then
				local cf, size = b:GetBoundingBox()
				marker(f, "RestrictedZone", cf, { Crime = "Trespass", Label = if b.Name == "IN_Power" then "the power plant" else "the substation" }, V(size.X - 8, size.Y, size.Z - 8))
				n += 1
			end
		end
	end
	table.insert(report, `runway {runway and runway.Size} power {n}`)
end

function M.build()
	local report = {}
	local root = folder()
	M.stations(root, report)
	M.base(root, report)
	M.zones(root, report)
	return table.concat(report, "\n")
end
return M
