-- Studio tool: builds every street of Shared.Config.City with its pavements, markings, signals and the two graphs
-- (computer traffic, pedestrians). Run from the Edit command bar, then save the place:
--   require(game.ServerStorage.Tools.BuildStreets).build()
-- Rebuilds only its own output: Map.Streets, Map.Intersections, Map.RoadGraph, Map.WalkGraph.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = script.Parent:FindFirstChild("Config") or ReplicatedStorage.Shared.Config
local City = require(Config.City)
local Island = require(Config.Island)

local BuildStreets = {}

local ASPHALT = Color3.fromRGB(74, 73, 76)
local PAVE = Color3.fromRGB(184, 178, 168)
local LOT = Color3.fromRGB(150, 146, 140)
local DIRT = Color3.fromRGB(150, 116, 82)
local WHITE = Color3.fromRGB(240, 240, 240)
local YELLOW = Color3.fromRGB(246, 196, 62)
local D = City.Downtown
local HALF = D.streetWidth / 2

local function part(parent, name, size, cf, color, solid)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = false
	p.CanTouch = false
	if solid == false then
		p.CanCollide = false
		p.CanQuery = false
	end
	p.Parent = parent
	return p
end

local function rightOf(d)
	return Vector3.new(-d.Z, 0, d.X)
end

local function kitPart(name)
	local kit = ServerStorage:FindFirstChild("Kit")
	local m = kit and kit:FindFirstChild(name)
	return m and m:FindFirstChildWhichIsA("MeshPart")
end

-- One slab per stretch of a polyline, a little longer at bends so the outer edge has no notch.
local function strip(parent, name, pts, width, top, thick, color)
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local d = b - a
		local len = d.Magnitude
		if len < 0.05 then
			continue
		end
		d = d.Unit
		local function grow(other)
			if not other then
				return 0
			end
			local turn = math.acos(math.clamp(d:Dot(other.Unit), -1, 1))
			return math.min(width / 2 * math.tan(turn / 2), 12)
		end
		local back = grow(if i > 2 then pts[i - 1] - pts[i - 2] else nil)
		local front = grow(if i < #pts then pts[i + 1] - pts[i] else nil)
		local pieces = math.ceil((len + back + front) / 2000)
		local each = (len + back + front) / pieces
		for k = 1, pieces do
			local at = a + d * (-back + each * (k - 0.5))
			part(parent, name, Vector3.new(width, thick, each), CFrame.lookAt(at, at + d) + Vector3.new(0, top - thick / 2, 0), color)
		end
	end
end

local function line(parent, a, b, width, top, color, name)
	local mid = (a + b) / 2
	return part(parent, name or "Line", Vector3.new(width, 0.05, (b - a).Magnitude), CFrame.lookAt(mid, b) + Vector3.new(0, top, 0), color, false)
end

-- Dashes along a polyline.
local function dashes(parent, pts, top, long, gap, width, color, from, to)
	local s = from
	while s + long < to do
		local a = City.along(pts, s)
		local b = City.along(pts, s + long)
		line(parent, a, b, width, top, color, "Dash")
		s += long + gap
	end
end

local function reversed(pts)
	local out = {}
	for i = #pts, 1, -1 do
		table.insert(out, pts[i])
	end
	return out
end

-- Graphs as data --------------------------------------------------------------------------------------------------

-- The way out of int in direction dir: points, neighbour id, heading (0-3) on arrival there.
local function leg(int, dir)
	local s = int.seg[dir]
	if s.a == int.id and s.da == dir then
		return s.pts, s.b, s.db, s
	end
	return reversed(s.pts), s.a, (s.da + 2) % 4, s
end

function BuildStreets.roadNodes()
	local ints = City.network()
	local order = {}
	for id in ints do
		table.insert(order, id)
	end
	table.sort(order)
	local nodes, entries = {}, {}
	local function add(pos, intersection, kind, seg)
		local rec = { id = #nodes + 1, pos = pos, links = {}, intersection = intersection, kind = kind, speed = seg.speed, road = seg.road }
		table.insert(nodes, rec)
		return rec
	end
	for _, id in order do
		local int = ints[id]
		for dir = 0, 3 do
			if not int.nb[dir] then
				continue
			end
			local pts, nb, arrive, seg = leg(int, dir)
			local total = City.length(pts)
			local span = total - 2 * D.stopDistance
			local intervals = math.max(3, math.round(span / (if #pts == 2 then 108 else 44)))
			local function at(s, offset)
				local p, d = City.along(pts, s)
				return p + rightOf(d) * offset + Vector3.new(0, City.ROAD_TOP, 0), d
			end
			-- One driving lane; at the lights a pocket for turning right, where that way exists.
			local mids = {}
			for k = 1, intervals - 1 do
				mids[k] = add((at(D.stopDistance + span * k / intervals, D.driveOffset)), "", "lane", seg)
			end
			local function stopAt(lane, offset, both)
				local p3, d3 = at(total - D.stopDistance, offset)
				local stop = add(p3, nb, "stop", seg)
				stop.approach = City.axisOf(arrive)
				stop.meta = { at = nb, dir = arrive, lane = lane, heading = d3, both = both }
				return stop
			end
			local right = ints[nb].nb[(arrive + 1) % 4] ~= nil
			local ahead = ints[nb].nb[arrive] ~= nil or ints[nb].nb[(arrive + 3) % 4] ~= nil
			local stop = stopAt(1, D.driveOffset, not (right and ahead))
			local p0, d0 = at(D.stopDistance, D.driveOffset)
			local entry = add(p0, id, "entry", seg)
			entry.heading = d0
			table.insert(entry.links, mids[1].id)
			entries[`{id}_{dir}_1`] = entry
			for k = 1, #mids - 1 do
				table.insert(mids[k].links, mids[k + 1].id)
			end
			table.insert(mids[#mids].links, stop.id)
			if right and ahead then
				local back = math.min(D.pocketLength, span / intervals / 2)
				local pocket = add((at(total - D.stopDistance - back, D.pocketOffset)), "", "lane", seg)
				table.insert(mids[#mids].links, pocket.id)
				table.insert(pocket.links, stopAt(2, D.pocketOffset).id)
			end
		end
	end
	local stops = {}
	for _, rec in nodes do
		if rec.meta then
			table.insert(stops, rec)
		end
	end
	for _, stop in stops do
		local m = stop.meta
		local function go(dir, lane)
			local e = entries[`{m.at}_{dir}_{lane}`]
			if not e then
				return
			end
			if dir ~= (m.dir + 1) % 4 then
				table.insert(stop.links, e.id)
				return
			end
			-- Right turn: a 16-stud arc around the corner through two extra nodes.
			local f, g = m.heading, e.heading
			local delta = e.pos - stop.pos
			local det = f.X * -g.Z + g.X * f.Z
			if math.abs(det) < 0.2 then
				table.insert(stop.links, e.id)
				return
			end
			local t = (delta.X * -g.Z + g.X * delta.Z) / det
			local corner = stop.pos + f * t
			local R = math.min(16, t - 8)
			local first = add(corner - f * R, m.at, "turn", e)
			local mid = add(corner + (g - f) * R * 0.2929, m.at, "turn", e)
			table.insert(stop.links, first.id)
			table.insert(first.links, mid.id)
			table.insert(mid.links, e.id)
		end
		local before = #stop.links
		if m.lane == 1 then
			go(m.dir, 1)
			go((m.dir + 3) % 4, 1)
		else
			go((m.dir + 1) % 4, 1)
		end
		if #stop.links == before then
			go((m.dir + 1) % 4, 1)
			go((m.dir + 3) % 4, 1)
		end
	end
	return nodes
end

function BuildStreets.walkNodes()
	local nodes = {}
	local corners = {} -- "key sx sz edge" -> node; edge "x" or "z": which kerb it serves
	local cornerList = {}
	local up = Vector3.new(0, City.SIDEWALK_TOP, 0)
	local function add(pos, intersection, kind)
		local rec = { id = #nodes + 1, pos = pos, links = {}, intersection = intersection, kind = kind }
		table.insert(nodes, rec)
		if kind == "corner" then
			table.insert(cornerList, rec)
		end
		return rec
	end
	local function link(a, b)
		if a ~= b and not table.find(a.links, b.id) then
			table.insert(a.links, b.id)
			table.insert(b.links, a.id)
		end
	end
	local function ring(points)
		local made = {}
		for i, p in points do
			local q = points[i % #points + 1]
			local list = { add(p.at, p.int, "corner") }
			local n = math.max(2, math.round((q.at - p.at).Magnitude / 85))
			for k = 1, n - 1 do
				table.insert(list, add(p.at:Lerp(q.at, k / n), "", "walk"))
			end
			made[i] = list
		end
		local firsts = {}
		for i, list in made do
			for k = 1, #list - 1 do
				link(list[k], list[k + 1])
			end
			link(list[#list], made[i % #made + 1][1])
			firsts[i] = list[1]
		end
		return firsts
	end
	local blocks = City.blocks()
	for _, b in blocks do
		local hx, hz = b.w / 2 - 7, b.d / 2 - 7
		local function corner(sx, sz)
			return { at = b.cf * Vector3.new(sx * hx, 0, sz * hz) + up, int = `{b.prefix}{b.i + (sx + 1) / 2}_{b.j + (sz + 1) / 2}` }
		end
		local function set(sx, sz, edge, rec)
			corners[`{b.key} {sx} {sz} {edge}`] = rec
		end
		if b.cut then
			-- Two triangles either side of the avenue: a holds the west and north kerbs, c the south and east ones.
			local pull = HALF * math.sqrt(2) + 26
			local sw, ne = corner(-1, -1), corner(1, 1)
			local a = ring({ corner(-1, 1), { at = sw.at + Vector3.new(0, 0, pull), int = sw.int }, { at = ne.at - Vector3.new(pull, 0, 0), int = ne.int } })
			local c = ring({ corner(1, -1), { at = ne.at - Vector3.new(0, 0, pull), int = ne.int }, { at = sw.at + Vector3.new(pull, 0, 0), int = sw.int } })
			set(-1, 1, "x", a[1])
			set(-1, 1, "z", a[1])
			set(-1, -1, "x", a[2])
			set(1, 1, "z", a[3])
			set(1, -1, "x", c[1])
			set(1, -1, "z", c[1])
			set(1, 1, "x", c[2])
			set(-1, -1, "z", c[3])
			link(a[2], c[3])
			link(a[3], c[2])
		else
			local order = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
			local points = {}
			for k, s in order do
				points[k] = corner(s[1], s[2])
			end
			local r = ring(points)
			for k, s in order do
				set(s[1], s[2], "x", r[k])
				set(s[1], s[2], "z", r[k])
			end
		end
	end
	for _, b in blocks do
		for _, s in { -1, 1 } do
			local east = corners[`{b.prefix}{b.i + 1}_{b.j} -1 {s} x`]
			if east then
				link(corners[`{b.key} 1 {s} x`], east)
			end
			local north = corners[`{b.prefix}{b.i}_{b.j + 1} {s} -1 z`]
			if north then
				link(corners[`{b.key} {s} 1 z`], north)
			end
		end
	end
	-- A walkway along the right-hand side of each link road, joined to the nearest block corner at both ends.
	local blockCorners = table.clone(cornerList)
	local function nearest(rec)
		local best, dist = nil, math.huge
		for _, c in blockCorners do
			local d = (c.pos - rec.pos).Magnitude
			if c.intersection == rec.intersection and d < dist then
				best, dist = c, d
			end
		end
		return best
	end
	local _, segs = City.network()
	for _, l in City.LINKS do
		local seg
		for _, s in segs do
			if s.a == l.a and s.da == l.da then
				seg = s
			end
		end
		local total = City.length(seg.pts)
		local function at(s)
			local p, d = City.along(seg.pts, s)
			return p + rightOf(d) * (HALF + 7) + up
		end
		local a = add(at(HALF + 7), l.a, "corner")
		local z = add(at(total - HALF - 7), l.b, "corner")
		link(nearest(a), a)
		local prev = a
		local n = math.max(2, math.round((total - 62) / 70))
		for k = 1, n - 1 do
			local mid = add(at(HALF + 7 + (total - 62) * k / n), "", "walk")
			link(prev, mid)
			prev = mid
		end
		link(prev, z)
		link(z, nearest(z))
	end
	return nodes
end

-- Building --------------------------------------------------------------------------------------------------------

local function folderIn(parent, name)
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

local function buildGrids(root)
	for _, g in City.GRIDS do
		local folder = Instance.new("Folder")
		folder.Name = g.district
		local cf = City.frame(g)
		local u0, u1, v0, v1 = g.us[1], g.us[#g.us], g.vs[1], g.vs[#g.vs]
		for _, u in g.us do
			strip(folder, "Street", { cf * Vector3.new(u, 0, v0 - HALF), cf * Vector3.new(u, 0, v1 + HALF) }, D.streetWidth, City.ROAD_TOP, 1.4, ASPHALT)
		end
		for _, v in g.vs do
			strip(folder, "Street", { cf * Vector3.new(u0 - HALF, 0, v), cf * Vector3.new(u1 + HALF, 0, v) }, D.streetWidth, City.ROAD_TOP, 1.4, ASPHALT)
		end
		folder.Parent = root
		task.wait()
	end
	local pads = Instance.new("Folder")
	pads.Name = "Blocks"
	local top = City.SIDEWALK_TOP
	for _, b in City.blocks() do
		if b.cut then
			-- Flat right triangles: wedges on their sides, right angle at the block's outer corner.
			local L = b.w - HALF * math.sqrt(2)
			for _, corner in { { -1, 1 }, { 1, -1 } } do
				local sx, sz = corner[1], corner[2]
				for _, layer in { { L, top, 1.6, PAVE, "Pavement", 0 }, { L - 14 * (2 + math.sqrt(2)), top + 0.06, 0.4, LOT, "Lot", 14 } } do
					local size, y, thick, inset = layer[1], layer[2], layer[3], b.w / 2 - layer[6]
					local at = b.cf * Vector3.new(sx * inset, 0, sz * inset)
					local alongX, alongZ = Vector3.new(-sx, 0, 0), Vector3.new(0, 0, -sz)
					local w = Instance.new("WedgePart")
					w.Name = layer[5]
					w.Anchored = true
					w.Material = Enum.Material.SmoothPlastic
					w.Color = layer[4]
					w.CastShadow = false
					w.CanTouch = false
					w.TopSurface = Enum.SurfaceType.Smooth
					w.BottomSurface = Enum.SurfaceType.Smooth
					w.Size = Vector3.new(thick, size, size)
					-- A wedge's right angle is at local (-Y, +Z): local +Y and local -Z run along the two block edges.
					local up, back = alongX, -alongZ
					w.CFrame = CFrame.fromMatrix(at + alongX * size / 2 + alongZ * size / 2 + Vector3.new(0, y - thick / 2, 0), up:Cross(back), up, back)
					w.Parent = pads
				end
			end
		else
			part(pads, "Pavement", Vector3.new(b.w, 1.6, b.d), b.cf + Vector3.new(0, top - 0.8, 0), PAVE)
			part(pads, "Lot", Vector3.new(b.w - 28, 0.4, b.d - 28), b.cf + Vector3.new(0, top - 0.14, 0), LOT)
		end
	end
	pads.Parent = root
	task.wait()
	local _, segs = City.network()
	for _, l in City.LINKS do
		for _, s in segs do
			if s.a == l.a and s.da == l.da then
				strip(root.Downtown, "Pavement", s.pts, D.streetWidth + 28, City.ROAD_TOP - 0.1, 1.4, PAVE)
				strip(root.Downtown, "Street", s.pts, D.streetWidth, City.ROAD_TOP, 1.4, ASPHALT)
			end
		end
	end
end

local function buildLocals(root)
	local folders = {}
	for n, st in City.locals() do
		local folder = folders[st.district]
		if not folder then
			folder = folderIn(root, `{st.district} streets`)
			folders[st.district] = folder
		end
		local m = Instance.new("Model")
		m.Name = st.name
		local color = if st.dirt then DIRT else ASPHALT
		if st.s > 0 then
			strip(m, "Pavement", st.pts, st.w + 2 * st.s, st.y - 0.1, 1.4, PAVE)
		end
		strip(m, "Street", st.pts, st.w, st.y, 1.4, color)
		if st.bulb then
			local at = st.pts[#st.pts]
			for _, c in { { st.bulb + st.s, st.y - 0.1, PAVE }, { st.bulb, st.y, color } } do
				local p = part(m, "Turn", Vector3.new(1.4, c[1] * 2, c[1] * 2), CFrame.new(at.X, c[2] - 0.7, at.Z) * CFrame.Angles(0, 0, math.pi / 2), c[3])
				p.Shape = Enum.PartType.Cylinder
			end
		end
		if not st.dirt and st.w >= 32 then
			dashes(m, st.pts, st.y + 0.03, 10, 14, 0.7, if st.w >= 40 then YELLOW else WHITE, 30, City.length(st.pts) - 26)
		end
		m.Parent = folder
		if n % 6 == 0 then
			task.wait()
		end
	end
end

local function buildCrossings(root)
	local kit = ServerStorage:FindFirstChild("Kit")
	local deck, gate = kit and kit:FindFirstChild("RD_Crossing"), kit and kit:FindFirstChild("RD_Gate")
	if not deck or not gate then
		return
	end
	local folder = folderIn(root, "Crossings")
	for _, c in City.CROSSINGS do
		local at = CFrame.new(c[1], City.ROAD_TOP, c[2])
		local d = deck:Clone()
		d:PivotTo(at)
		d.Parent = folder
		for _, s in { 1, -1 } do
			-- On the right-hand kerb of each approach, facing the driver, arm over the street.
			local g = gate:Clone()
			g:PivotTo(at * CFrame.Angles(0, if s == 1 then 0 else math.pi, 0) * CFrame.new(-25, 0, -24))
			g.Parent = folder
		end
	end
end

-- Roblox draws far-off terrain coarsely and it bulges up through a road on a slope. A trench under the slab, hidden by
-- the shoulders, keeps the road whole from any distance.
local function trench(base, len)
	Workspace.Terrain:FillBlock(base * CFrame.new(0, -3, 0), Vector3.new(Island.ROAD_WIDTH + 2, 6, len + 2), Enum.Material.Air)
end

local function buildHighways(root)
	local folder = folderIn(root, "Highways")
	local lift = Vector3.new(0, Island.ROAD_LIFT, 0)
	for _, road in Island.ROADS do
		local samples = Island.roadSamples()[road.name]
		local m
		for i = 1, #samples - 1 do
			if (i - 1) % 40 == 0 then
				if m then
					m.Parent = folder
					task.wait()
				end
				m = Instance.new("Model")
				m.Name = road.name
			end
			local a, b = samples[i].pos + lift, samples[i + 1].pos + lift
			if (b - a).Magnitude < 0.05 then
				continue
			end
			local mid = (a + b) / 2
			local base = CFrame.lookAt(mid, b)
			local len = (b - a).Magnitude + 1.6
			part(m, "Shoulder", Vector3.new(Island.ROAD_WIDTH + 8, 4, len), base * CFrame.new(0, -2.12, 0), PAVE)
			part(m, "Road", Vector3.new(Island.ROAD_WIDTH, 1, len), base * CFrame.new(0, -0.5, 0), ASPHALT)
			trench(base, len)
			if i % 2 == 0 then
				part(m, "Dash", Vector3.new(0.8, 0.06, 11), base * CFrame.new(0, 0.05, 0), YELLOW, false)
			end
			for _, side in { -1, 1 } do
				local probe = mid + rightOf(samples[i].dir) * side * 40
				if mid.Y - Island.ground(probe.X, probe.Z) > 7 then
					part(m, "Rail", Vector3.new(0.7, 1.3, len), base * CFrame.new(side * 23, 2.2, 0), Color3.fromRGB(232, 234, 238))
					if i % 2 == 0 then
						part(m, "Post", Vector3.new(0.9, 3, 0.9), base * CFrame.new(side * 23, 0.2, 0), Color3.fromRGB(120, 126, 138))
					end
				end
			end
		end
		if m then
			m.Parent = folder
		end
		task.wait()
	end
end

local function meshLine(parent, template, size, cf)
	local p = template:Clone()
	p.Size = size
	p.CFrame = cf
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Name = "Mark"
	p.Parent = parent
	return p
end

local function buildMarkings(root)
	local _, segs = City.network()
	local folder = folderIn(root, "Markings")
	local y = City.ROAD_TOP + 0.05
	local dash = kitPart("RD_Dashes")
	local m
	for n, s in segs do
		if n % 30 == 1 then
			if m then
				m.Parent = folder
				task.wait()
			end
			m = Instance.new("Folder")
			m.Name = "Marks"
		end
		local total = City.length(s.pts)
		local from, to = D.stopDistance, total - D.stopDistance
		-- The turning pockets at both ends (the bays between them are drawn by BuildParking).
		if #s.pts == 2 then
			local d = (s.pts[2] - s.pts[1]).Unit
			local back = math.min(D.pocketLength, (to - from) / math.max(3, math.round((to - from) / 108)) / 2)
			for _, e in { { s.pts[2], d }, { s.pts[1], -d } } do
				local edge = e[1] - e[2] * D.stopDistance + rightOf(e[2]) * (D.parkLine - 1.6)
				line(m, edge, edge - e[2] * back, 0.5, y, WHITE)
				-- an arrow to the right
				local at = e[1] - e[2] * (D.stopDistance + 13) + rightOf(e[2]) * D.pocketOffset
				line(m, at - e[2] * 6, at + e[2] * 1.4, 0.7, y, WHITE, "Arrow")
				line(m, at + e[2] * 1, at + e[2] * 1 + rightOf(e[2]) * 2.6, 0.8, y, WHITE, "Arrow")
				line(m, at + e[2] * 2.6 + rightOf(e[2]) * 1.6, at + e[2] * 0.9 + rightOf(e[2]) * 3.4, 0.7, y + 0.01, WHITE, "Arrow")
				line(m, at - e[2] * 0.6 + rightOf(e[2]) * 1.6, at + e[2] * 1.1 + rightOf(e[2]) * 3.4, 0.7, y + 0.01, WHITE, "Arrow")
			end
		end
		local steps = if #s.pts == 2 then 1 else math.ceil((to - from) / 24)
		for k = 1, steps do
			local a, da = City.along(s.pts, from + (to - from) * (k - 1) / steps)
			local b, db = City.along(s.pts, from + (to - from) * k / steps)
			for _, o in { -0.45, 0.45 } do
				line(m, a + rightOf(da) * o, b + rightOf(db) * o, 0.45, y, YELLOW)
			end
			if #s.pts > 2 then -- no parking on the link roads: the edge line only
				for _, o in { -D.parkLine, D.parkLine } do
					line(m, a + rightOf(da) * o, b + rightOf(db) * o, 0.4, y, WHITE)
				end
			end
		end
	end
	m.Parent = folder
	task.wait()
end

local function buildIntersections(map, walk)
	local ints = City.network()
	local folder = Instance.new("Folder")
	folder.Name = "Intersections"
	local byId, crossings = {}, {}
	for _, rec in walk do
		byId[rec.id] = rec
	end
	for _, rec in walk do
		if rec.kind == "corner" then
			for _, id in rec.links do
				local other = byId[id]
				if other.kind == "corner" and other.intersection == rec.intersection and other.id > rec.id then
					crossings[rec.intersection] = crossings[rec.intersection] or {}
					table.insert(crossings[rec.intersection], { rec.pos, other.pos })
				end
			end
		end
	end
	local zebra, pole, post = kitPart("RD_Zebra"), kitPart("RD_Signal"), kitPart("RD_WalkPost")
	-- Corners where Meridian Avenue runs in: "id sx sz"; the signal there stands further along the kerb.
	local mouths = {}
	for key in City.DIAGONAL.blocks do
		local i, j = string.match(key, "(%d+)_(%d+)")
		mouths[`I{i}_{j} 1 1`] = true
		mouths[`I{i + 1}_{j + 1} -1 -1`] = true
	end
	local order = {}
	for id in ints do
		table.insert(order, id)
	end
	table.sort(order)
	folder.Parent = map
	for n, id in order do
		local int = ints[id]
		local c = Vector3.new(int.x, 0, int.z)
		local model = Instance.new("Model")
		model.Name = id
		model:SetAttribute("Id", id)
		model:SetAttribute("Offset", ((math.round(int.x / 396) + math.round(int.z / 396)) * 4) % 50)
		model:SetAttribute("Phase", "AR")
		model:SetAttribute("District", int.district)
		CollectionService:AddTag(model, "Intersection")
		for dir = 0, 3 do
			local back = (dir + 2) % 4
			if not int.nb[back] then
				continue
			end
			local _, away = City.along((leg(int, back)), 30)
			local h = -away
			local right = rightOf(h)
			local stopAt = c - h * (D.stopDistance - 0.8) + right * D.laneWidth
			line(model, stopAt - right * D.laneWidth, stopAt + right * D.laneWidth, 1.3, City.ROAD_TOP + 0.03, WHITE, "StopLine")
			local cut = mouths[`{id} {math.sign(h.X + right.X)} {math.sign(h.Z + right.Z)}`]
			local base = c + h * 29 + right * (if cut then 80 else 29) + Vector3.new(0, City.SIDEWALK_TOP, 0)
			local signal = Instance.new("Model")
			signal.Name = `Signal_{City.axisOf(dir)}_{dir}`
			signal:SetAttribute("Axis", City.axisOf(dir))
			CollectionService:AddTag(signal, "TrafficSignal")
			local face = CFrame.lookAt(base, base - h) -- looks at the driver
			local head
			if pole then
				-- A mast with an arm over the lanes (its local +X); the lamps hang on its head at (12, 19).
				local mast = pole:Clone()
				mast.Name = "Pole"
				mast.CFrame = face * pole.CFrame
				mast.Parent = signal
				head = face * CFrame.new(12, 19, 0)
			else
				part(signal, "Pole", Vector3.new(0.9, 20, 0.9), face * CFrame.new(0, 10, 0), Color3.fromRGB(52, 56, 66))
				part(signal, "Head", Vector3.new(2, 6, 1.4), face * CFrame.new(0, 17, 0), Color3.fromRGB(30, 32, 38))
				head = face * CFrame.new(0, 17, 0)
			end
			for k, lamp in { "Red", "Yellow", "Green" } do
				local l = part(signal, lamp, Vector3.new(0.4, 1.5, 1.5), head * CFrame.new(0, 1.8 * (2 - k), -0.85) * CFrame.Angles(0, math.pi / 2, 0), Color3.fromRGB(40, 40, 40), false)
				l.Shape = Enum.PartType.Cylinder
			end
			signal.Parent = model
		end
		for _, pair in crossings[id] or {} do
			local a, b = pair[1], pair[2]
			local along = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local mid = Vector3.new((a.X + b.X) / 2, City.ROAD_TOP + 0.03, (a.Z + b.Z) / 2)
			local crosses = if math.abs(along.X) > math.abs(along.Z) then "NS" else "EW"
			local width = math.min(D.streetWidth, along.Magnitude)
			if zebra then
				meshLine(model, zebra, Vector3.new(D.crosswalkWidth, 0.05, width), CFrame.lookAt(mid, mid + along.Unit))
			else
				line(model, mid - along.Unit * width / 2, mid + along.Unit * width / 2, D.crosswalkWidth, 0, WHITE, "Mark").Transparency = 0.25
			end
			for _, p in { a, b } do
				local w = part(model, "WalkSignal", Vector3.new(1.4, 1.8, 0.8), CFrame.new(p + Vector3.new(0, 8, 0)), Color3.fromRGB(230, 120, 30), false)
				w.Material = Enum.Material.Neon
				if post then
					-- The lamp faces across the street, on a post at the kerb.
					local face = CFrame.lookAt(p, p + (if p == a then along else -along))
					local stand = post:Clone()
					stand.CFrame = face * post.CFrame
					stand.Parent = model
					w.Size = Vector3.new(1.4, 1.6, 0.3)
					w.CFrame = face * CFrame.new(0, 8, 0.02)
				end
				w:SetAttribute("Crosses", crosses)
				CollectionService:AddTag(w, "WalkSignal")
			end
		end
		model.Parent = folder
		if n % 8 == 0 then
			task.wait()
		end
	end
end

local function buildGraph(map, name, tag, nodes, persistent)
	local holder = Instance.new(if persistent then "Model" else "Folder")
	if persistent then
		holder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end
	holder.Name = name
	holder.Parent = map
	local chunk
	for i, rec in nodes do
		if (i - 1) % 300 == 0 then
			if chunk then
				chunk.Parent = holder
				task.wait()
			end
			chunk = Instance.new("Folder")
			chunk.Name = `Nodes{(i - 1) // 300 + 1}`
		end
		local p = Instance.new("Part")
		p.Name = tag .. rec.id
		p.Size = Vector3.one
		p.Position = rec.pos
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Transparency = 1
		p.CastShadow = false
		p:SetAttribute("Id", rec.id)
		local links = {}
		for _, id in rec.links do
			table.insert(links, tostring(id))
		end
		p:SetAttribute("Links", table.concat(links, ","))
		p:SetAttribute("Intersection", rec.intersection)
		p:SetAttribute("Kind", rec.kind)
		if tag == "RoadNode" then
			p:SetAttribute("SpeedLimit", rec.speed or D.speedLimit)
			p:SetAttribute("Lanes", D.lanesPerDirection)
			if rec.road and rec.road ~= "" then
				p:SetAttribute("Road", rec.road)
			end
			if rec.approach then
				p:SetAttribute("Approach", rec.approach)
			end
		else
			p:SetAttribute("Crosswalk", rec.kind == "corner")
		end
		CollectionService:AddTag(p, tag)
		p.Parent = chunk
	end
	chunk.Parent = holder
	task.wait()
end

local function fresh(map, name)
	local old = map:FindFirstChild(name)
	if old then
		for _, c in old:GetChildren() do
			c:Destroy()
		end
		old:Destroy()
		task.wait()
	end
end

function BuildStreets.surfaces(map)
	fresh(map, "Streets")
	local root = folderIn(map, "Streets")
	buildGrids(root)
	buildLocals(root)
	buildHighways(root)
	buildCrossings(root)
	buildMarkings(root)
	return #root:GetDescendants()
end

function BuildStreets.graphs(map)
	fresh(map, "Intersections")
	fresh(map, "RoadGraph")
	fresh(map, "WalkGraph")
	local road, walk = BuildStreets.roadNodes(), BuildStreets.walkNodes()
	buildIntersections(map, walk)
	buildGraph(map, "RoadGraph", "RoadNode", road, true)
	buildGraph(map, "WalkGraph", "WalkNode", walk, false)
	return #road, #walk
end

function BuildStreets.build()
	local map = Workspace.Map
	local parts = BuildStreets.surfaces(map)
	local road, walk = BuildStreets.graphs(map)
	return `streets: {parts} instances, {road} road nodes, {walk} walk nodes`
end

return BuildStreets
