-- Studio tool: everything computer traffic needs beyond the four-lane streets. Run after BuildStreets and the buildings:
--   require(game.ServerStorage.Tools.BuildTraffic:Clone()).build()
-- It finds places for parking garages, lets BuildLocalRoads plan the lanes, writes Shared.Traffic.LocalRoads (read by the
-- server and every client through RoadGraph.fromTag) and puts up Map.Garages, Map.StopSigns and the signals of new arms.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local V = Vector3.new
local M = {}

M.GARAGES = 60
M.GARAGE_SPACING = 190

-- Models ----------------------------------------------------------------------------------------------------------------

local kit = {}
local function bx(K, c, x, y, z, w, h, d)
	K:color(c)
	K:box(x, y, z, w, h, d, { bottom = true })
end
-- Block letters on a sign, seen from -Z. rows: strings of '#', top first.
local function letters(K, text, cx, cy, z, px, c)
	local font = {
		S = { "###", "#..", "###", "..#", "###" }, T = { "###", ".#.", ".#.", ".#.", ".#." }, O = { "###", "#.#", "#.#", "#.#", "###" },
		P = { "###", "#.#", "###", "#..", "#.." },
	}
	local u = cx + (#text * 4 - 1) / 2 * px
	for i = 1, #text do
		for r, row in font[text:sub(i, i)] do
			local a = 1
			while a <= 3 do
				if row:sub(a, a) == "#" then
					local b = a
					while row:sub(b + 1, b + 1) == "#" do
						b += 1
					end
					local x0, x1 = u - (a - 1) * px, u - b * px
					bx(K, c, (x0 + x1) / 2, cy + (2.5 - r) * px, z, x0 - x1, px, 0.06)
					a = b
				end
				a += 1
			end
		end
		u -= 4 * px
	end
end

function kit.RD_StopSign(K)
	K:size(3, 1, 10)
	K:layer("trim")
	bx(K, "#8d949c", 0, 0, 0, 0.3, 9.6, 0.3)
	local function disc(r, z, c)
		local pts = {}
		for i = 0, 7 do
			local a = math.rad(22.5 + i * 45)
			pts[i + 1] = V(-math.cos(a) * r, 8.2 + math.sin(a) * r, z)
		end
		K:poly(pts, c)
	end
	disc(1.6, -0.2, "#f4f4f2")
	disc(1.45, -0.23, "#c8201f")
	local back = {}
	for i = 7, 0, -1 do
		local a = math.rad(22.5 + i * 45)
		table.insert(back, V(-math.cos(a) * 1.6, 8.2 + math.sin(a) * 1.6, -0.18))
	end
	K:poly(back, "#9aa1a8")
	letters(K, "STOP", 0, 8.2, -0.27, 0.16, "#ffffff")
end

function kit.RD_YieldSign(K)
	K:size(3, 1, 10)
	K:layer("trim")
	bx(K, "#8d949c", 0, 0, 0, 0.3, 9.2, 0.3)
	local function tri(r, z, c)
		K:poly({ V(-r * 0.87, 8 + r * 0.5, z), V(r * 0.87, 8 + r * 0.5, z), V(0, 8 - r, z) }, c)
	end
	tri(1.8, -0.2, "#c8201f")
	tri(1.15, -0.24, "#f6f6f4")
	K:poly({ V(1.56, 8.9, -0.18), V(-1.56, 8.9, -0.18), V(0, 6.2, -0.18) }, "#9aa1a8")
end

-- The way into an underground garage: a portal in front of a building. The street is on the -Z side; cars go in at -X.
function kit.RD_Garage(K)
	K:size(28, 8, 16)
	K:layer("trim")
	for _, x in { -13.4, 13.4 } do
		bx(K, "#3a3e47", x, 0, -2.6, 1.4, 10.6, 7.2)
		for i = 0, 3 do
			bx(K, if i % 2 == 0 then "#f2c21c" else "#17181b", x, i * 0.9, -6.3, 1.5, 0.9, 0.3)
		end
	end
	bx(K, "#2b2e36", 0, 10.2, -2.6, 28.2, 1.7, 7.4)
	bx(K, "#474c57", 0, 11.9, -2.6, 28.8, 0.4, 8)
	bx(K, "#050507", 0, 0, 0.6, 26, 10.4, 0.5) -- darkness
	bx(K, "#101217", 0, 9.9, -2.6, 25.6, 0.3, 6.6)
	-- island with a ticket machine
	bx(K, "#8f949b", 0, 0, -3, 1, 0.6, 6)
	bx(K, "#f2c21c", 0, 0.6, -5, 0.8, 3.2, 1)
	bx(K, "#17181b", 0, 2.4, -5.55, 0.5, 0.9, 0.12)
	-- height bars
	for _, x in { -6.6, 6.6 } do
		for i = 0, 5 do
			bx(K, if i % 2 == 0 then "#f2c21c" else "#17181b", x - 4.6 + i * 1.84, 9.0, -6.3, 1.84, 0.5, 0.3)
		end
	end
	K:layer("neon")
	bx(K, "#35d6ff", 0, 11.6, -6.45, 27.6, 0.25, 0.2)
	for _, x in { -9.5, -3.6, 3.6, 9.5 } do
		bx(K, "#fff1c9", x, 9.7, -2.4, 0.35, 0.18, 5)
	end
	-- green arrow over the way in, red bar over the way out
	K:color("#3dff8a")
	K:poly({ V(-5.6, 11.35, -6.42), V(-7.6, 11.35, -6.42), V(-6.6, 10.4, -6.42) }, "#3dff8a")
	bx(K, "#ff4138", 6.6, 10.75, -6.42, 2.2, 0.35, 0.1)
	-- the P
	K:layer("neon")
	bx(K, "#1f6bff", 0, 12.3, -5.2, 4.2, 4.2, 0.5)
	letters(K, "P", 0, 14.4, -5.5, 0.62, "#ffffff")
end

local function models()
	local store = ServerStorage:FindFirstChild("Kit") or Instance.new("Folder")
	store.Name, store.Parent = "Kit", ServerStorage
	local MK
	for name, make in kit do
		if not store:FindFirstChild(name) or M.remake then
			local old = store:FindFirstChild(name)
			if old then
				old:Destroy()
			end
			MK = MK or require(script.Parent and script.Parent:FindFirstChild("MeshKit") or ServerStorage.Tools.MeshKit:Clone())
			local K = MK.new(name)
			K.collide = { trim = if name == "RD_Garage" then "precise" else "none", neon = "none" }
			make(K)
			local m = K:finish()
			if m.Parent ~= store then
				m.Parent = store
			end
		end
	end
	return store
end

-- Garages ---------------------------------------------------------------------------------------------------------------

local function furnitureOf(part)
	local root = Workspace.Map:FindFirstChild("Street furniture")
	if not root or not part:IsDescendantOf(root) then
		return nil
	end
	local top = part
	while top.Parent ~= root do
		top = top.Parent
	end
	return top
end
local KEEP = { ST_BusStop = true, NeonArch = true }

function M.findGarages()
	local _, segs = City.network()
	local ov = OverlapParams.new()
	ov.MaxParts = 80
	local found = {}
	for n, s in segs do
		if #s.pts >= 2 then
			local T = City.length(s.pts)
			local a, b = s.pts[1], s.pts[2]
			local along = (b - a).Unit
			for side = -1, 1, 2 do
				local d = along * side
				local out = V(-d.Z, 0, d.X)
				local best
				for m = 88, T - 88, 9 do
					local c = a + along * m
					local rp = RaycastParams.new()
					rp.FilterDescendantsInstances = { Workspace.Map["Street furniture"] }
					local lo, hi, ok = 1e9, 0, true
					for _, u in { -13, -6, 0, 6, 13 } do
						for _, y in { 3, 9 } do
							local r = Workspace:Raycast(c + d * u + out * 26 + V(0, y, 0), out * 40, rp)
							if not r then
								ok = false
								break
							end
							lo, hi = math.min(lo, r.Distance + 26), math.max(hi, r.Distance + 26)
						end
					end
					if not ok or hi - lo > 4.5 or lo < 38 or lo > 62 then
						continue
					end
					local clear, bad = {}, false
					local p0, p1 = c + out * 25 + V(0, 5, 0), c + out * (lo - 0.8) + V(0, 5, 0)
					for _, h in Workspace:GetPartBoundsInBox(CFrame.lookAt((p0 + p1) / 2, p1), V(28, 8, (p1 - p0).Magnitude), ov) do
						if h.Transparency >= 1 then
							continue
						end
						local f = furnitureOf(h)
						if f and not KEEP[f.Name] and not KEEP[h.Parent.Name] then
							clear[f] = true
						else
							bad = true
							break
						end
					end
					if not bad then
						local count = 0
						for _ in clear do
							count += 1
						end
						if not best or count < best.count then
							best = { at = c, dir = d, out = out, depth = lo, clear = clear, count = count, order = (n * 0.6180339 + side * 0.21) % 1 }
						end
					end
				end
				if best then
					table.insert(found, best)
				end
			end
		end
		if n % 12 == 0 then
			task.wait()
		end
	end
	table.sort(found, function(x, y)
		return x.order < y.order
	end)
	local chosen = {}
	for _, g in found do
		local ok = #chosen < M.GARAGES
		for _, o in chosen do
			if (o.at - g.at).Magnitude < M.GARAGE_SPACING then
				ok = false
			end
		end
		if ok then
			table.insert(chosen, g)
		end
	end
	return chosen, #found
end

-- The shelters on the big streets: where on the centre line, and which way the buses come.
function M.busStops()
	local _, segs = City.network()
	local list = {}
	for _, m in Workspace.Map["Street furniture"]:GetChildren() do
		if m.Name == "ST_BusStop" then
			local p = m:GetPivot().Position
			local best, spot = 40, nil
			for _, s in segs do
				if #s.pts == 2 then
					local a, b = s.pts[1], s.pts[2]
					local d = (b - a).Unit
					local t = (V(p.X, 0, p.Z) - a):Dot(d)
					local at = a + d * t
					local off = (V(p.X, 0, p.Z) - at).Magnitude
					if t > 60 and t < (b - a).Magnitude - 60 and off < best then
						local right = V(-d.Z, 0, d.X)
						best, spot = off, { at = at, dir = if right:Dot(p - at) > 0 then d else -d, shelter = p, seg = s }
					end
				end
			end
			if spot then
				table.insert(list, spot)
			end
		end
	end
	return list
end

-- Building it all --------------------------------------------------------------------------------------------------------

local function folder(name)
	local old = Workspace.Map:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = name
	return f
end

function M.write(old, plan, B)
	B.records(old, plan)
	local function num(x)
		return (string.format("%.2f", x):gsub("%.?0+$", ""))
	end
	local chunks, cur, size = {}, {}, 0
	for _, r in plan.nodes do
		if r.dead then
			continue
		end
		local line = table.concat({
			r.id, num(r.pos.X), num(r.pos.Y), num(r.pos.Z), math.round(r.speed), r.kind, r.approach or "-",
			if r.intersection ~= "" then (r.intersection:gsub("%s", "")) else "-", table.concat(r.links, ","),
		}, " ")
		if size + #line > 170000 then
			table.insert(chunks, table.concat(cur, "\n"))
			cur, size = {}, 0
		end
		table.insert(cur, line)
		size += #line + 1
	end
	table.insert(chunks, table.concat(cur, "\n"))
	local relink = {}
	for _, r in old do
		if plan.swap[r.id] or plan.extra[r.id] then
			local links = {}
			for _, id in r.links do
				table.insert(links, (plan.swap[r.id] and plan.swap[r.id][id]) or id)
			end
			for _, id in plan.extra[r.id] or {} do
				table.insert(links, id)
			end
			table.insert(relink, r.id .. " " .. table.concat(links, ","))
		end
	end
	local garages, bays = {}, {}
	for _, g in plan.garages do
		table.insert(garages, table.concat({ g.inId, g.outId, num(g.at.X), num(g.at.Z), string.format("%.4f", g.out.X), string.format("%.4f", g.out.Z), num(g.depth) }, " "))
	end
	for _, b in plan.bays do
		table.insert(bays, table.concat({ b.id, num(b.door.X), num(b.door.Y), num(b.door.Z), if b.house then 1 else 0 }, " "))
	end
	local stops = {}
	for _, s in plan.stops do
		local p = s.spot.shelter
		table.insert(stops, table.concat({ s.id, num(p.X), num(p.Y), num(p.Z) }, " "))
	end
	local parent = ReplicatedStorage.Shared.Traffic
	local was = parent:FindFirstChild("LocalRoads")
	if was then
		was:Destroy()
	end
	local module = Instance.new("ModuleScript")
	module.Name = "LocalRoads"
	local names = {}
	for i, text in chunks do
		local part = Instance.new("ModuleScript")
		part.Name = `Nodes{i}`
		part.Source = "return [[\n" .. text .. "]]"
		part.Parent = module
		table.insert(names, `require(script.Nodes{i})`)
	end
	module.Source = "-- Written by ServerStorage.Tools.BuildTraffic: lanes of the small streets and highways, garages and kerb bays. Do not edit.\n"
		.. "-- nodes, relink: see RoadGraph.merge. garages: in-node out-node x z outX outZ depth. bays: node doorX doorY doorZ house(1/0). stops: node shelterX Y Z.\nreturn {\n\tnodes = { "
		.. table.concat(names, ", ") .. " },\n\trelink = [[\n" .. table.concat(relink, "\n") .. "]],\n\tgarages = [[\n" .. table.concat(garages, "\n")
		.. "]],\n\tbays = [[\n" .. table.concat(bays, "\n") .. "]],\n\tstops = [[\n" .. table.concat(stops, "\n") .. "]],\n}\n"
	module.Parent = parent
	return #chunks
end

local function flatPart(name, size, cf, color, material, parent)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, cf, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function M.props(plan, B)
	local store = models()
	local ground = RaycastParams.new()
	-- Garages
	local f = folder("Garages")
	for _, g in plan.garages do
		local m = store.RD_Garage:Clone()
		m.Name = g.id
		for thing in g.spot.clear do
			thing:Destroy()
		end
		local at = g.at + g.out * (g.depth - 0.6) + V(0, City.SIDEWALK_TOP, 0)
		m:PivotTo(CFrame.fromMatrix(at, g.dir, V(0, 1, 0), g.out))
		m.Parent = f
		local long = g.depth - 24
		local cf = CFrame.fromMatrix(g.at + g.out * (24 + long / 2) + V(0, City.SIDEWALK_TOP + 0.02, 0), g.dir, V(0, 1, 0), g.out)
		flatPart("Apron", V(25.4, 0.1, long), cf, Color3.fromRGB(58, 60, 66), Enum.Material.Asphalt, f)
		for _, x in { -12.4, 0, 12.4 } do
			flatPart("Line", V(0.4, 0.1, long - 0.6), cf * CFrame.new(x, 0.03, 0), Color3.fromRGB(242, 194, 28), Enum.Material.SmoothPlastic, f)
		end
		for i = -5, 5 do -- a zebra on the pavement: people have right of way
			flatPart("Line", V(1.1, 0.1, 5), cf * CFrame.new(i * 2.25, 0.04, -long / 2 + 7), Color3.fromRGB(225, 225, 220), Enum.Material.SmoothPlastic, f)
		end
	end
	f.Parent = Workspace.Map
	-- Stop signs and lines
	f = folder("StopSigns")
	local function sign(name, s)
		local h = s.heading
		local right = V(-h.Z, 0, h.X)
		local half = s.L.w / 2
		local kerb = s.pos + right * (half - s.L.o + 1.6)
		local hit = Workspace:Raycast(kerb + V(0, 6, 0), V(0, -14, 0), ground)
		local y = if hit and math.abs(hit.Position.Y - s.pos.Y) < 3 then hit.Position.Y else s.pos.Y
		local m = store[name]:Clone()
		m:PivotTo(CFrame.lookAt(V(kerb.X, y, kerb.Z), V(kerb.X, y, kerb.Z) - h))
		m.Parent = f
		if not s.L.dirt then
			local road = Workspace:Raycast(s.pos + h * 1.6 + V(0, 5, 0), V(0, -10, 0), ground)
			if road then
				local up = road.Normal
				local look = (h - up * h:Dot(up)).Unit
				local centre = road.Position - right * (s.L.o - half / 2)
				flatPart("StopLine", V(half - 1.6, 0.06, 1.3), CFrame.fromMatrix(centre + up * 0.05, look:Cross(up), up, -look), Color3.fromRGB(235, 235, 230), Enum.Material.SmoothPlastic, f)
			end
		end
	end
	local n = 0
	for _, s in plan.stopSigns do
		sign("RD_StopSign", s)
		n += 1
		if n % 100 == 0 then
			task.wait()
		end
	end
	for _, leg in plan.legs do
		for _, e in { { leg.a, leg.amine }, { leg.b, leg.bmine } } do
			if e[1].kind == "seg" then
				sign("RD_YieldSign", { L = leg.L, pos = e[2].stop.pos, heading = e[2].stopHeading })
			end
		end
	end
	f.Parent = Workspace.Map
	-- Lights for the new arms: the signal of another arm, turned to face them.
	local lights = 0
	for _, s in plan.signals do
		local model = Workspace.Map.Intersections:FindFirstChild(s.int.id)
		if not model then
			continue
		end
		local axis = City.axisOf(s.dir)
		local centre = V(s.int.x, 0, s.int.z)
		for _, c in model:GetChildren() do
			if c:GetAttribute("NewArm") == s.dir then
				c:Destroy()
			end
		end
		local has = model:FindFirstChild(`Signal_{axis}_{(s.dir + 2) % 4}`) or model:FindFirstChild(`Signal_{axis}_{s.dir}`)
		local from
		for _, c in model:GetChildren() do
			if c.Name:sub(1, 7) == "Signal_" and not c:GetAttribute("NewArm") then
				from = from or c
			end
		end
		if from then
			local red = from.Red.Position
			local d0 = tonumber(from.Name:sub(-1))
			local copy = from:Clone()
			local turn = CFrame.new(centre) * CFrame.Angles(0, -math.rad(90 * (s.dir - d0)), 0) * CFrame.new(-centre)
			for _, p in copy:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame = turn * p.CFrame
				end
			end
			copy.Name = `Signal_{axis}_{s.dir}`
			if not model:FindFirstChild(copy.Name) then
				copy:SetAttribute("NewArm", s.dir)
				copy.Parent = model
				lights += 1
			end
		end
	end
	return { garages = #plan.garages, signs = n, lights = lights }
end

function M.near(pts, p)
	local best, bs = 1e9, p
	for i = 2, #pts do
		local a, b = V(pts[i - 1].X, 0, pts[i - 1].Z), V(pts[i].X, 0, pts[i].Z)
		local len = (b - a).Magnitude
		if len > 0 then
			local d = (b - a) / len
			local t = math.clamp((p - a):Dot(d), 0, len)
			local q = (a + d * t - p).Magnitude
			if q < best then
				best, bs = q, a + d * t
			end
		end
	end
	return best, bs
end

local function doors(plan)
	local rp = RaycastParams.new()
	rp.FilterDescendantsInstances = { Workspace.Map["Street furniture"] }
	local houses = 0
	for _, b in plan.bays do
		local out = V(-b.heading.Z, 0, b.heading.X)
		local kerb = b.pos + out * (b.w / 2 - M.BAY[b.w] + 1.5)
		for _, u in { 0, 8, -8, 16, -16, 24, -24 } do
			local o = kerb + b.heading * u + V(0, 5, 0)
			local r = Workspace:Raycast(o, out * 48, rp)
			if r and r.Distance > 4 and math.abs(r.Normal.Y) < 0.3 and (not b.house or r.Distance < b.far - 6) then
				b.door, b.house, b.far = r.Position - out * 1.2, true, r.Distance
			end
		end
		if not b.house then
			b.door = kerb + out * (b.s / 2) + b.heading * 14
		else
			houses += 1
		end
		b.door = V(b.door.X, b.pos.Y, b.door.Z)
	end
	return houses
end

function M.build(dry)
	local B = require(ServerStorage.Tools.BuildLocalRoads:Clone())
	local S = require(ServerStorage.Tools.BuildStreets)
	local RoadGraph = require(ReplicatedStorage.Shared.Traffic.RoadGraph:Clone())
	M.BAY = B.BAY
	local old = S.roadNodes()
	local had = Workspace.Map:FindFirstChild("Garages")
	if had then
		had:Destroy()
	end
	-- Parked cars come last, round everything else.
	local Parking = require((script.Parent and script.Parent:FindFirstChild("BuildParking") or ServerStorage.Tools.BuildParking):Clone())
	if not dry then
		Parking.clear()
	end
	local spots, found = M.findGarages()
	local plan = B.plan(old, spots, nil, M.busStops())
	local houses = doors(plan)
	local errors = RoadGraph.validate(RoadGraph.fromRecords(B.records(old, plan)))
	local report = { spots = #spots, found = found, garages = #plan.garages, bays = #plan.bays, houses = houses, busStops = #plan.stops, errors = errors, notes = plan.notes }
	if #errors > 0 or dry then
		return report, plan
	end
	report.chunks = M.write(old, plan, B)
	report.props = M.props(plan, B)
	report.parked = Parking.build(plan)
	return report, plan
end

return M
