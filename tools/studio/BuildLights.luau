-- Studio tool, run after BuildStreets and BuildTraffic: require(game.ServerStorage.Tools.BuildLights:Clone()).build()
--   1. Lamps you can read from a car: every signal gets a yellow-edged plate and bigger lamps.
--   2. Lights instead of stop signs where two paved streets of the outer districts cross: Shared.Traffic.LocalRoads gets
--      the axes, Map.Intersections a junction model that both sides find by its name.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local V = Vector3.new
local M = {}

local OFF = Color3.fromRGB(40, 40, 40)

local function flat(v)
	return V(v.X, 0, v.Z)
end

local function part(parent, name, size, cf, color)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- `head`: the middle of the lamps, looking at the driver.
local function lamps(signal, head)
	for _, name in { "Plate", "Edge", "Red", "Yellow", "Green", "Hood" } do
		for _, old in signal:GetChildren() do
			if old.Name == name then
				old:Destroy()
			end
		end
	end
	part(signal, "Edge", V(3.9, 8.3, 0.12), head * CFrame.new(0, 0, -0.76), Color3.fromRGB(246, 198, 32))
	part(signal, "Plate", V(3.4, 7.8, 0.14), head * CFrame.new(0, 0, -0.84), Color3.fromRGB(14, 15, 18))
	for k, name in { "Red", "Yellow", "Green" } do
		local at = head * CFrame.new(0, 2.4 * (2 - k), 0)
		local lamp = part(signal, name, V(0.34, 2.05, 2.05), at * CFrame.new(0, 0, -1) * CFrame.Angles(0, math.pi / 2, 0), OFF)
		lamp.Shape = Enum.PartType.Cylinder
		part(signal, "Hood", V(2.3, 0.18, 1), at * CFrame.new(0, 1.12, -1.35), Color3.fromRGB(14, 15, 18))
	end
	signal:SetAttribute("Lamps", 2)
end

function M.bigger()
	local n = 0
	for _, signal in CollectionService:GetTagged("TrafficSignal") do
		local yellow = signal:FindFirstChild("Yellow")
		if yellow and signal:IsDescendantOf(Workspace) and signal:GetAttribute("Lamps") ~= 2 then
			-- The lamp is a cylinder lying along the head's -Z.
			local head = yellow.CFrame * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.new(0, 0, 0.85)
			lamps(signal, head)
			n += 1
		end
	end
	return n
end

local function paved(name)
	return not string.find(name, "Farm") and not string.find(name, "Section")
end

function M.districts()
	local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph)
	local g = RoadGraph.fromTag("RoadNode")
	local junctions = {}
	for _, id in g.ids do
		local n = g.nodes[id]
		if n.approach == "STOP" then
			junctions[n.intersection] = junctions[n.intersection] or {}
			table.insert(junctions[n.intersection], id)
		end
	end
	local streets = City.locals()
	local function streetAt(p)
		local best, found = 1e9, nil
		for _, st in streets do
			for i = 2, #st.pts do
				local a, b = flat(st.pts[i - 1]), flat(st.pts[i])
				local d = b - a
				local t = math.clamp((flat(p) - a):Dot(d) / math.max(d:Dot(d), 1e-6), 0, 1)
				local q = (a + d * t - flat(p)).Magnitude
				if q < best then
					best, found = q, st
				end
			end
		end
		return found
	end
	local mast = ServerStorage.Kit.RD_Signal:FindFirstChildWhichIsA("BasePart")
	local folder = Workspace.Map.Intersections
	local signs = Workspace.Map:FindFirstChild("StopSigns")
	local axisOf, built = {}, 0
	for name, stops in junctions do
		if #stops ~= 4 then
			continue
		end
		local arms, ok, sum = {}, true, Vector3.zero
		for _, id in stops do
			local node = g.nodes[id]
			local h = flat(g.into[id][1].dir).Unit
			local st = streetAt(node.pos)
			if st == nil or st.dirt or not paved(st.name) then
				ok = false
			end
			table.insert(arms, { id = id, pos = node.pos, h = h, st = st })
			sum += node.pos
		end
		if not ok then
			continue
		end
		local centre = sum / 4
		-- Two pairs: whoever faces the first arm goes with it.
		local facing, best = nil, 2
		for i = 2, 4 do
			local d = arms[i].h:Dot(arms[1].h)
			if d < best then
				facing, best = i, d
			end
		end
		if best > -0.75 then
			continue
		end
		local model = Instance.new("Model")
		model.Name = name
		model:SetAttribute("Id", name)
		model:SetAttribute("Offset", (math.round(centre.X / 280) * 7 + math.round(centre.Z / 280) * 11) % 50)
		model:SetAttribute("Phase", "AR")
		model:SetAttribute("Local", true)
		CollectionService:AddTag(model, "Intersection")
		for i, arm in arms do
			local axis = if i == 1 or i == facing then "EW" else "NS"
			axisOf[arm.id] = axis
			-- Over the lane this arm drives on along, on the far side: where that way leaves the junction.
			local exit, dot = nil, -2
			for _, e in g.out[arm.id] do
				local node = e.to
				local steps = 0
				while g.nodes[node].kind == "turn" and steps < 10 do
					node = g.out[node][1].to
					steps += 1
				end
				local d = flat(g.nodes[node].pos - arm.pos).Unit:Dot(arm.h)
				if d > dot then
					exit, dot = g.nodes[node], d
				end
			end
			local h = flat(exit.pos - arm.pos).Unit
			local right = V(-h.Z, 0, h.X)
			local st = streetAt(exit.pos)
			local lane = ({ [28] = 4.2, [32] = 4.6, [36] = 6, [40] = 8 })[st.w] or st.w / 4
			local out = flat((g.out[exit.id][1] or { dir = h }).dir).Unit
			local side = V(-out.Z, 0, out.X)
			local base = exit.pos + side * (st.w / 2 - lane + 2.2) + out * 1
			local rp = RaycastParams.new()
			rp.FilterDescendantsInstances = { Workspace.Map:FindFirstChild("Street furniture"), signs }
			local hit = Workspace:Raycast(base + V(0, 8, 0), V(0, -16, 0), rp)
			if hit and math.abs(hit.Position.Y - exit.pos.Y) < 3 then
				base = hit.Position
			end
			local signal = Instance.new("Model")
			signal.Name = `Signal_{axis}_{i}`
			signal:SetAttribute("Axis", axis)
			CollectionService:AddTag(signal, "TrafficSignal")
			local face = CFrame.lookAt(base, base - h)
			local pole = mast:Clone()
			pole.Name = "Pole"
			pole.CFrame = face * mast.CFrame
			pole.Parent = signal
			lamps(signal, face * CFrame.new(12, 19, 0))
			signal.Parent = model
			-- The stop sign of this arm goes.
			for _, sign in if signs then signs:GetChildren() else {} do
				if sign.Name ~= "StopLine" and flat(sign:GetPivot().Position - arm.pos).Magnitude < 17 then
					sign:Destroy()
				end
			end
		end
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		model.Parent = folder
		built += 1
	end
	-- The axes, in the packed lanes.
	local changed = 0
	for _, module in ReplicatedStorage.Shared.Traffic.LocalRoads:GetChildren() do
		local source = module.Source
		local lines = string.split(source, "\n")
		for i, line in lines do
			local id = tonumber(string.match(line, "^(%d+) "))
			local axis = id and axisOf[id]
			if axis then
				lines[i] = (string.gsub(line, " STOP ", ` {axis} `, 1))
				changed += 1
			end
		end
		module.Source = table.concat(lines, "\n")
	end
	return built, changed
end

function M.build()
	local built, changed = M.districts()
	return { lamps = M.bigger(), junctions = built, stops = changed }
end

return M
