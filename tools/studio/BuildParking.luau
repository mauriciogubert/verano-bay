-- Studio tool: cars parked along the kerbs, everywhere a car may stand. Called by BuildTraffic (it needs the lane plan):
-- bays with white lines on the big streets, loose rows on the small ones. Every car, also the ones in yards and driveways,
-- gets the tag "ParkedCar" and the attribute Spec: ParkedCarService turns them into real cars when a player comes near.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local D = City.Downtown
local V = Vector3.new
local M = {}

-- How many of the places are taken, and how much more often an expensive car stands there.
local FILL = { Downtown = 0.5, Uptown = 0.46, Eastside = 0.5, Harborside = 0.4, Chinatown = 0.55, Southport = 0.45, Palmera = 0.5, Roads = 0.5 }
local RICH = { Downtown = 2, Uptown = 2.5, Palmera = 4, Harborside = 0.4, Southport = 0.5, Eastside = 0.6 }
local SUBURB = 0.24
local COMMON = { { "KaitoSora", 10 }, { "BrandtArlo", 9 }, { "KaitoMino", 7 }, { "HaldenHauler", 7 }, { "VoltraArc", 5 }, { "HaldenBaron", 5 }, { "HaldenRidge", 5 },
	{ "BrandtFalke", 4 }, { "BrandtRegent", 3 }, { "HaldenBrawler", 4 }, { "KaitoHachi", 3 }, { "BrandtKestrel", 3 }, { "HaldenStallion", 2 } }
local FINE = { { "KaitoRyujin", 0.8 }, { "HaldenManta", 0.8 }, { "ReinhardtNeun", 0.6 }, { "VarroStrada", 0.4 }, { "CorsoVento", 0.4 }, { "KaitoTora", 0.8 },
	{ "AldaneVelo", 0.3 }, { "AshcombeMonarch", 0.3 }, { "VoltraSlab", 0.5 }, { "VarroQuaranta", 0.1 }, { "CorsoCuneo", 0.12 }, { "ValmontSouverain", 0.08 } }

local rng = Random.new(41)
local kit

local function pick(district)
	local list, total = {}, 0
	for _, set in { { COMMON, 1 }, { FINE, RICH[district] or 1 } } do
		for _, e in set[1] do
			if kit:FindFirstChild("PC_" .. e[1]) then
				total += e[2] * set[2]
				table.insert(list, { e[1], e[2] * set[2] })
			end
		end
	end
	local r = rng:NextNumber() * total
	for _, e in list do
		r -= e[2]
		if r <= 0 then
			return e[1]
		end
	end
	return "KaitoSora"
end

local function mark(m)
	m:SetAttribute("Spec", (m.Name:sub(4)))
	CollectionService:AddTag(m, "ParkedCar")
end

function M.car(id, cf, parent)
	local source = kit["PC_" .. id]
	local tints = source:GetAttribute("Tints")
	local m = source:Clone()
	for k in m:GetAttributes() do
		m:SetAttribute(k, nil)
	end
	local paint = m:FindFirstChild("paint")
	if paint and type(tints) == "string" and #tints > 0 then
		local list = {}
		for hex in string.gmatch(tints, "%x%x%x%x%x%x") do
			table.insert(list, Color3.fromHex(hex))
		end
		if #list > 0 then
			paint.Color = list[rng:NextInteger(1, #list)]
		end
	end
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "paint" then
			p.CastShadow = false
		end
	end
	m:PivotTo(cf)
	mark(m)
	m.Parent = parent
	return m
end

-- Lines of n bays: one mesh, along Z, the kerb at +X.
local function bays(n)
	local name = "RD_Bays" .. n
	local have = kit:FindFirstChild(name)
	if not have then
		local MK = require(ServerStorage.Tools.MeshKit:Clone())
		local K = MK.new(name)
		K.collide = { trim = "none" }
		K:layer("trim")
		K:color("#f2f2f0")
		local w, len = 24 - D.parkLine, n * D.parkBay
		local function flat(x0, x1, z0, z1)
			K:quad(V(x0, 0.05, z1), V(x1, 0.05, z1), V(x1, 0.05, z0), V(x0, 0.05, z0))
		end
		for i = 0, n do
			local z = -len / 2 + i * D.parkBay
			flat(-w / 2, w / 2 - 0.4, z - 0.22, z + 0.22)
			if i < n then
				flat(-w / 2 - 0.2, -w / 2 + 0.2, z, z + 5)
				flat(-w / 2 - 0.2, -w / 2 + 0.2, z + D.parkBay - 5, z + D.parkBay)
			end
		end
		have = K:finish()
		have.Parent = kit
	end
	return have:FindFirstChildWhichIsA("MeshPart")
end

function M.clear()
	local old = Workspace.Map:FindFirstChild("Parked")
	if old then
		for _, c in old:GetChildren() do
			c:Destroy()
			task.wait()
		end
		old:Destroy()
	end
	for _, m in Workspace.Map["Street furniture"]:GetChildren() do
		if m.Name:sub(1, 3) == "PC_" or m.Name == "ST_ParkedTruck" then
			m:Destroy()
		end
	end
end

function M.build(plan)
	kit = ServerStorage.Kit
	local root = Instance.new("Folder")
	root.Name = "Parked"
	root.Parent = Workspace.Map
	local chunk, made, slots = nil, 0, 0
	local function home()
		if chunk == nil or made % 60 == 0 then
			chunk = Instance.new("Folder")
			chunk.Name = "Cars"
			chunk.Parent = root
			task.wait()
		end
		return chunk
	end
	local lines = Instance.new("Folder")
	lines.Name = "Bays"
	lines.Parent = root
	local ov = OverlapParams.new()
	ov.MaxParts = 12
	ov.FilterDescendantsInstances = { Workspace.Map.Streets, Workspace.Map.StopSigns, root }
	local function free(cf)
		for _, h in Workspace:GetPartBoundsInBox(cf * CFrame.new(0, 4, 0), V(6.6, 5, 17), ov) do
			if h.Transparency < 1 and h.CanCollide then
				return false
			end
		end
		return true
	end
	local ints, segs = City.network()
	-- The big streets: rows of bays.
	for _, s in segs do
		if #s.pts ~= 2 then
			continue
		end
		local total = City.length(s.pts)
		local span = total - 2 * D.stopDistance
		local back = math.min(D.pocketLength, span / math.max(3, math.round(span / 108)) / 2)
		local district = ints[s.a].district
		for _, way in { 1, -1 } do
			local a = if way == 1 then s.pts[1] else s.pts[2]
			local d = (s.pts[2] - s.pts[1]).Unit * way
			local right = V(-d.Z, 0, d.X)
			local shut = {} -- stretches with no parking
			local function block(p, before, after)
				local rel = V(p.X, 0, p.Z) - a
				if math.abs(rel:Dot(right)) < 32 and rel:Dot(d) > -40 and rel:Dot(d) < total + 40 then
					table.insert(shut, { rel:Dot(d) - before, rel:Dot(d) + after })
				end
			end
			for _, g in plan.garages do
				if g.out:Dot(right) > 0.9 then
					block(g.at, 22, 22)
				end
			end
			for _, leg in plan.legs do
				for _, e in { { leg.a, leg.amine }, { leg.b, leg.bmine } } do
					if e[1].kind == "seg" and e[1].seg == s and e[2].out:Dot(right) > 0.3 then
						block(e[1].at, 36, 34)
					end
				end
			end
			for _, b in plan.stops do
				if b.spot.seg == s and b.spot.dir:Dot(d) > 0.9 then
					block(b.spot.at, 52, 46)
				end
			end
			local from, to = D.stopDistance + 8, total - D.stopDistance - back - 38
			local count = math.floor((to - from) / D.parkBay)
			local run = {}
			local function flush()
				if #run > 0 then
					local first, last = run[1], run[#run]
					local mid = a + d * ((first + last) / 2)
					local at = mid + right * ((D.parkLine + 24) / 2) + V(0, City.ROAD_TOP + 0.05, 0)
					local p = bays(#run):Clone()
					p.CFrame = CFrame.lookAt(at, at + d) * p.CFrame.Rotation
					p.Name = "Bays"
					p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
					p.Parent = lines
				end
				table.clear(run)
			end
			for i = 1, count do
				local m = from + (i - 0.5) * D.parkBay
				local ok = true
				for _, r in shut do
					ok = ok and (m + D.parkBay / 2 < r[1] or m - D.parkBay / 2 > r[2])
				end
				if not ok then
					flush()
					continue
				end
				table.insert(run, m)
				slots += 1
				if rng:NextNumber() < (FILL[district] or 0.45) then
					local at = a + d * (m + rng:NextNumber(-1.2, 1.2)) + right * (D.parkOffset + rng:NextNumber(-0.25, 0.3)) + V(0, City.ROAD_TOP, 0)
					local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(0, math.rad(rng:NextNumber(-1.2, 1.2)), 0)
					if free(cf) then
						M.car(pick(district), cf, home())
						made += 1
					end
				end
			end
			flush()
		end
	end
	local big = made
	-- The small ones: against the kerb between the junctions.
	local B = require(ServerStorage.Tools.BuildLocalRoads:Clone())
	for _, leg in plan.legs do
		local L = leg.L
		local offset = B.BAY[L.w]
		if L.highway or L.dirt or not offset or (L.w == 48 and L.name ~= "Meridian Avenue") then
			continue
		end
		local town = L.w >= 42
		for _, side in { 1, -1 } do
			local m = leg.s0 + 22 + rng:NextNumber(0, 8)
			while m < leg.s1 - 22 do
				local p = B.at(L, m)
				local d = B.heading(L, m) * side
				local right = V(-d.Z, 0, d.X)
				local at = p + right * offset
				local ok = rng:NextNumber() < (if town then FILL[L.district] or 0.5 else SUBURB)
				if B.angle(B.heading(L, m - 10), B.heading(L, m + 10)) > 12 then
					ok = false -- a tight bend
				end
				for _, b in plan.bays do
					ok = ok and (b.pos - at).Magnitude > 24
				end
				if ok then
					local cf = CFrame.lookAt(at, at + d) * CFrame.Angles(0, math.rad(rng:NextNumber(-1.5, 1.5)), 0)
					if free(cf) then
						M.car(pick(L.district), cf, home())
						made += 1
					end
				end
				slots += 1
				m += if town then 24 else 30
			end
		end
	end
	-- The ones already standing in yards, car parks and driveways.
	local yard = 0
	for _, m in Workspace.Map:GetDescendants() do
		if m:IsA("Model") and m.Name:sub(1, 3) == "PC_" and not m:IsDescendantOf(root) and not m:IsDescendantOf(Workspace.Map.Police) then
			mark(m)
			yard += 1
		end
	end
	return { slots = slots, big = big, small = made - big, yards = yard }
end

return M
