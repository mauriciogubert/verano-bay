-- Studio tool: works out where people stand, sit, talk, queue, work and dance, from the city as it is built, and writes
-- it to ReplicatedStorage.Shared.Config.CrowdSpots (read by the client's AmbientCrowdController). Run after BuildDistricts:
--   require(game.ServerStorage.Tools.BuildCrowd:Clone()).build()
-- A line of data is one group of people: role|anim x y z yaw|anim x y z yaw ...   (position of the body's middle)
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = game:GetService("ServerStorage").Kit
local Crowd = {}

local STAND, SEAT = 3, 1.5 -- the root above the ground / above a seat
local NOT_HERE = { Street = true, Road = true, Shoulder = true, Lane = true, Runway = true, Taxiway = true, Line = true }

function Crowd.build()
	local rng = Random.new(5)
	local lines, count, tried = {}, 0, 0
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = { Workspace.Terrain }
	over.MaxParts = 24
	local function chance(p)
		return rng:NextNumber() < p
	end
	local function one(list)
		return list[rng:NextInteger(1, #list)]
	end
	-- Garages and the way into them stay free (BuildGarages and BuildSafeGarages have run by now).
	local bays = {}
	for _, tag in { "SilverGarage", "GoldGarage", "ModShop" } do
		for _, bay in game:GetService("CollectionService"):GetTagged(tag) do
			if bay:IsA("BasePart") and bay:IsDescendantOf(Workspace) then
				table.insert(bays, { bay = bay, lane = if tag == "ModShop" then 24 else 60 })
			end
		end
	end
	local function driveway(p)
		for _, b in bays do
			local q, half = b.bay.CFrame:PointToObjectSpace(p), b.bay.Size / 2
			if math.abs(q.X) < half.X + 3 and q.Z < half.Z + 3 and q.Z > -half.Z - b.lane and math.abs(q.Y) < 12 then
				return true
			end
		end
		return false
	end
	-- A standing place near cf * (x, z): level ground, off the road, nothing solid there. Returns the root position.
	local function stand(cf, x, z)
		tried += 1
		local p = (cf * CFrame.new(x, 0, z)).Position
		if driveway(p) then
			return nil
		end
		local hit = Workspace:Raycast(p + Vector3.new(0, 6, 0), Vector3.new(0, -9, 0))
		if not hit or hit.Normal.Y < 0.9 or NOT_HERE[hit.Instance.Name] or math.abs(hit.Position.Y - p.Y) > 1.9 or hit.Material == Enum.Material.Water then
			return nil
		end
		for _, q in Workspace:GetPartBoundsInBox(CFrame.new(hit.Position + Vector3.new(0, 2.8, 0)), Vector3.new(1.7, 3.6, 1.7), over) do
			if q.CanCollide and q ~= hit.Instance then
				-- Mesh bounds are generous: ask with short rays whether something solid is really there.
				for _, d in { Vector3.new(1.4, 0, 0), Vector3.new(-1.4, 0, 0), Vector3.new(0, 0, 1.4), Vector3.new(0, 0, -1.4) } do
					if Workspace:Raycast(hit.Position + Vector3.new(0, 2.4, 0) - d, d * 2) then
						return nil
					end
				end
				break
			end
		end
		return hit.Position + Vector3.new(0, STAND, 0)
	end
	local function yawOf(cf, turn)
		local look = cf.LookVector
		return math.floor((math.deg(math.atan2(-look.X, -look.Z)) + (turn or 0)) % 360 + 0.5)
	end
	-- members: { { anim, x, z, turn, seat? } }
	local function group(role, cf, members, least)
		local out = {}
		for _, m in members do
			local at = if m[5] then (cf * CFrame.new(m[2], m[5] + SEAT, m[3])).Position else stand(cf, m[2], m[3])
			if at then
				table.insert(out, string.format("%s %.1f %.1f %.1f %d", m[1], at.X, at.Y, at.Z, yawOf(cf, m[4])))
			end
		end
		if #out >= (least or 1) then
			table.insert(lines, role .. "|" .. table.concat(out, "|"))
			count += #out
		end
	end
	-- n people in a ring facing each other.
	local function talkers(role, cf, x, z, n)
		local members, start = {}, rng:NextNumber(0, 360)
		for k = 1, n do
			local a = start + k * 360 / n
			local r = math.rad(a)
			-- standing at (sin, cos) * 1.9 looking at the middle: yaw a faces (-sin, -cos)
			table.insert(members, { if k == 1 then "talk" else one({ "listen", "listen", "drink", "talk" }), x + math.sin(r) * 1.9, z + math.cos(r) * 1.9, a })
		end
		group(role, cf, members, 2)
	end
	local function customers(cf, front, n)
		local members = {}
		for k = 1, n do
			table.insert(members, { if k == 1 then "browse" else one({ "idle", "text", "listen", "idle" }), (k % 2 - 0.5) * 0.9, front - (k - 1) * 2.6, 180 })
		end
		group("street", cf, members)
	end
	local function around(cf, radius, groups)
		for k = 1, groups do
			local a = rng:NextNumber(0, 2 * math.pi)
			talkers("street", cf, math.sin(a) * radius, math.cos(a) * radius, rng:NextInteger(2, 3))
		end
	end

	local RULES = {
		ST_Bench = function(cf)
			if chance(0.55) then
				if chance(0.5) then
					group("street", cf, { { "sitTalk", 1.5, -0.2, 12, 2.2 }, { "sit", -1.5, -0.2, -12, 2.2 } })
				else
					group("street", cf, { { one({ "sitText", "sit" }), one({ -1.4, 1.4 }), -0.2, 0, 2.2 } })
				end
			end
		end,
		ST_Cafe = function(cf)
			-- two tables with three chairs each
			local a = { { "sitTalk", -4, -2, 180, 2.1 }, { "sit", -4, 3.7, 0, 2.1 }, { "sitText", -7, 1, -90, 2.1 } }
			local b = { { "sit", 4, -4, 180, 2.1 }, { "sitTalk", 4, 2, 0, 2.1 }, { "sit", 7, -1, 90, 2.1 } }
			for _, t in { a, b } do
				if chance(0.85) then
					table.remove(t, rng:NextInteger(1, 3))
					group("street", cf, t)
				end
			end
		end,
		ST_BusStop = function(cf)
			group("street", cf, { { "text", -5, -4.6, 0 }, { "idle", -1.5, -4.6, 0 }, { "listen", 3.5, -4.6, 0 } })
		end,
		SX_Hotdog = function(cf)
			group("vendor", cf, { { "serve", 0, 2.5, 0 } })
			if chance(0.7) then
				customers(cf, -3.4, rng:NextInteger(1, 3))
			end
		end,
		SX_Flowercart = function(cf)
			group("vendor", cf, { { "serve", 0, 2.9, 0 } })
			if chance(0.6) then
				customers(cf, -3.6, 1)
			end
		end,
		SX_Roadwork = function(cf)
			group("worker", cf, { { "work", -1.5, 4.6, 0 }, { "listen", 3.4, 4.2, 40 } })
		end,
		SX_Crates = function(cf)
			if chance(0.2) then
				group("vendor", cf, { { "browse", 0, -4, 180 } })
			end
		end,
		SX_Photobooth = function(cf)
			talkers("street", cf, 0, -6, 2)
		end,
		SX_Totem = function(cf)
			if chance(0.35) then
				group("street", cf, { { "browse", 0, -3, 180 } })
			end
		end,
		SX_TreeLights = function(cf)
			if chance(0.8) then
				around(cf, 8, 1)
			end
		end,
		PK_Fountain = function(cf)
			around(cf, 29, 5)
		end,
		PK_Statue = function(cf)
			around(cf, 11, 2)
		end,
		PK_Gazebo = function(cf)
			around(cf, 17, 1)
		end,
		PK_Pond = function(cf)
			around(cf, 30, 1)
		end,
		LS_Court = function(cf)
			group("street", cf, { { "cheer", 8, 0, 90 }, { "cheer", -8, 4, -90 }, { "browse", 0, -10, 180 }, { "wave", 4, 10, 0 } })
		end,
		LS_Tennis = function(cf)
			group("street", cf, { { "cheer", 0, 20, 0 }, { "browse", 0, -20, 180 } })
		end,
		LS_Skate = function(cf)
			talkers("street", cf, 10, -14, 3)
		end,
		LS_Playground = function(cf)
			talkers("street", cf, -12, -16, 3)
			group("street", cf, { { "cheer", 4, -14, 180 }, { "wave", 12, -8, 120 } })
		end,
		LS_Pool = function(cf)
			talkers("beach", cf, 14, -14, 3)
			talkers("beach", cf, -14, -14, 2)
		end,
		LS_Camp = function(cf)
			talkers("farmer", cf, 0, -12, 3)
		end,
		BE_Umbrellas = function(cf)
			talkers("beach", cf, 0, 0, 3)
			talkers("beach", cf, 6, -12, 2)
			group("beach", cf, { { "cheer", -4, 9, 0 }, { "wave", 3, 12, 20 } })
		end,
		BE_Bar = function(cf)
			group("beach", cf, { { "dance", -7, -17, 160 }, { "danceB", -2, -19, 180 }, { "dance", 3, -17, 200 }, { "danceB", 8, -19, 190 } })
			talkers("beach", cf, 13, -14, 3)
		end,
		BE_Lifeguard = function(cf)
			group("beach", cf, { { "wave", 5, -7, 0 } })
		end,
		BE_Cabins = function(cf)
			talkers("beach", cf, 0, -12, 2)
		end,
		IN_Yard = function(cf)
			group("worker", cf, { { "work", 5, -8, 20 }, { "talk", -6, -10, 90 }, { "listen", -9.8, -10, -90 } })
		end,
		IN_Scrap = function(cf)
			group("worker", cf, { { "work", 0, -12, 180 }, { "listen", 8, -14, 100 } })
		end,
		FM_Yard = function(cf)
			talkers("farmer", cf, 20, -30, 3)
			group("farmer", cf, { { "work", -20, -40, 0 }, { "work", -34, 10, 90 }, { "wave", 40, 20, 180 } })
		end,
		FM_Stable = function(cf)
			group("farmer", cf, { { "work", 6, -24, 0 }, { "idle", -8, -26, 30 } })
		end,
		SubwayEntrance = function(cf)
			talkers("street", cf, 9, 0, 3)
			group("street", cf, { { "text", -9, 0, 90 } })
		end,
	}
	for _, n in { "CT_Stall_A", "CT_Stall_B", "FoodCart" } do
		RULES[n] = function(cf)
			group("vendor", cf, { { "serve", 0, 4, 0 } })
			customers(cf, -4.8, rng:NextInteger(1, 3))
		end
	end
	for _, n in { "FT_Taco", "FT_Burger", "FT_Icecream", "FT_Coffee" } do
		RULES[n] = function(cf)
			customers(cf * CFrame.new(-2, 0, 0), -6.6, rng:NextInteger(2, 4))
			if chance(0.5) then
				talkers("street", cf, 7, -10, 2)
			end
		end
	end
	RULES.NB_AutoShop = function(cf) -- the mechanics, beside the bay
		group("worker", cf, { { "stand", -4, -22, 90 } })
		group("worker", cf, { { "text", -22.5, -17, -40 } })
	end
	RULES.FT_Kiosk = function(cf)
		customers(cf, -6.8, rng:NextInteger(1, 2))
	end
	local function shoppers(cf, trade)
		if trade == "speakers" then
			if chance(0.8) then
				group("club", cf, { { "dance", -3, -7, 150 }, { "danceB", 0, -8.6, 180 }, { "dance", 3, -7, 210 } }, 2)
			end
		elseif trade == "ropes" then
			if chance(0.7) then
				group("guard", cf, { { "listen", 3.2, -2.4, 0 } })
				customers(cf, -4.8, 2)
			end
		elseif chance(0.26) then
			local x = rng:NextNumber(-1.5, 1.5)
			if chance(0.45) then
				talkers("street", cf, x, -7, 2)
			else
				group("street", cf, { { one({ "browse", "browse", "text", "drink", "idle" }), x, -5.4, one({ 180, 180, 160, 200 }) } })
			end
		end
	end
	local function home(cf, name)
		if chance(0.5) then
			local k = Kit:FindFirstChild(name)
			local d = (k and k:GetAttribute("D") or 50) / 2
			local w = (k and k:GetAttribute("W") or 50) / 2
			if chance(0.4) then
				talkers("street", cf, rng:NextNumber(-w * 0.6, w * 0.6), -d + 4, 2)
			else
				group("street", cf, { { one({ "work", "wave", "idle", "text", "drink" }), rng:NextNumber(-w * 0.7, w * 0.7), -d + 3, one({ 0, 30, -30 }) } })
			end
		end
	end

	-- Verano Bay Prison: inmates in the yard, at the tables and at work.
	local lockup = Workspace.Map:FindFirstChild("Lockup")
	if lockup and lockup:FindFirstChild("Yard") then
		local Y = lockup.Yard.CFrame
		local function at(x, z, yaw)
			return Y * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw or 0), 0)
		end
		for _, g in { { 60, -20, 3 }, { -58, -70, 2 }, { 38, 20, 3 }, { 20, 58, 2 }, { -70, 56, 3 }, { 112, 30, 2 }, { 24, -110, 2 }, { -116, -40, 2 }, { 30, -60, 3 } } do
			talkers("inmate", at(g[1], g[2]), 0, 0, g[3])
		end
		for _, g in { { 68, -46, "cheer" }, { 82, -40, "stand" }, { 98, -50, "cheer" }, { 74, 8, "work" }, { 90, 8, "work" }, { -86, -107.6, "work" }, { -71, -98.6, "work" }, { -20, 4, "stand" }, { -44, 12, "wave" }, { 4, -8, "idle" }, { -33, 64, "idle" } } do
			group("inmate", at(g[1], g[2], if g[3] == "work" then 180 else rng:NextNumber(0, 360)), { { g[3], 0, 0, 0 } })
		end
		-- on the stands: first row, 1.6 up
		for _, x in { -36, -30, -20 } do
			group("inmate", at(x, -50, 180), { { if x == -30 then "sitTalk" else "sit", 0, 1.2, 0, 1.6 } })
			group("inmate", at(x + 4, 57, 0), { { "sit", 0, 1.2, 0, 1.6 } })
		end
		-- tables (centre, length, floor): stools stand 3.1 either side, every 3 studs
		for _, t in { { -113, 74, 12 }, { -113, 98, 12 }, { -96, 86, 12 }, { -96, 98, 12 }, { -81, 88, 9 }, { -42, 84, 9 }, { 22, 95, 9 }, { 42, 84, 9 } } do
			local members = {}
			for i = 0, t[3] / 3 - 1 do
				for _, side in { -1, 1 } do
					if chance(0.45) then
						table.insert(members, { one({ "sit", "sitTalk", "sit" }), -t[3] / 2 + 1.5 + i * 3, side * 3.1, if side < 0 then 180 else 0, 2.3 })
					end
				end
			end
			group("inmate", at(t[1], t[2]), members)
		end
		group("inmate", at(80, 120.4, 180), { { "work", 0, 0, 0 } })
		group("inmate", at(-92, 111.4, 0), { { "serve", 0, 0, 0 } })
		group("inmate", at(-48 + 14 * 2, 117, 0), { { "idle", 0, 0, 0 } })
		group("inmate", at(-48 + 14 * 6, 117, 0), { { "stand", 0, 0, 0 } })
		group("inmate", at(14.5, 74, 180), { { "listen", 0, 0, 0 } })
	end

	-- What every placed thing is, and where its kit model's origin stands.
	local byMesh = {}
	for _, k in Kit:GetChildren() do
		if string.find(k.Name, "^SF_PR_") then
			local p = k:FindFirstChildWhichIsA("MeshPart")
			byMesh[p.MeshId] = { string.sub(k.Name, 7), p.Position }
		end
	end
	local single = {}
	for i, d in Workspace.Map:GetDescendants() do
		if i % 4000 == 0 then
			task.wait()
		end
		if d:IsA("MeshPart") and d.Name == "PR" then
			local info = byMesh[d.MeshId]
			if info then
				shoppers(d.CFrame * CFrame.new(-info[2]), info[1])
			end
		elseif d:IsA("Model") or d:IsA("MeshPart") then
			local rule = RULES[d.Name]
			local house = not rule and string.find(d.Name, "^HS_")
			if rule or house then
				local cf
				if d:IsA("Model") then
					local k = Kit:FindFirstChild(d.Name)
					local part = d:FindFirstChildWhichIsA("MeshPart")
					local from = part and k and k:FindFirstChild(part.Name)
					cf = if from then part.CFrame * CFrame.new(-from.Position * (part.Size / from.Size)) else d:GetPivot()
				else
					local mid = single[d.Name]
					if mid == nil then
						local k = Kit:FindFirstChild(d.Name)
						local p = k and k:FindFirstChildWhichIsA("BasePart", true)
						mid = p and p.Position or false
						single[d.Name] = mid
					end
					cf = if mid then d.CFrame * CFrame.new(-mid) else nil
				end
				if cf and rule then
					rule(cf)
				elseif cf then
					home(cf, d.Name)
				end
			end
		end
	end

	-- People inside buildings, left by the builders: parts tagged CrowdGroup (Role, Members = "anim x z yaw seat;...").
	for _, p in game:GetService("CollectionService"):GetTagged("CrowdGroup") do
		if p:IsDescendantOf(Workspace) then
			local members = {}
			for anim, x, z, yaw, seat in string.gmatch(p:GetAttribute("Members"), "(%a+) ([%d%.%-]+) ([%d%.%-]+) ([%d%.%-]+) ([%d%.%-]+)") do
				-- a seat height of 0 is somebody standing
				table.insert(members, { anim, tonumber(x), tonumber(z), tonumber(yaw), if tonumber(seat) == 0 then STAND - SEAT else tonumber(seat) })
			end
			group(p:GetAttribute("Role"), p.CFrame, members)
		end
	end

	-- The sidewalks: nodes and the links between them that do not cross a street.
	local nodes, index, cross = {}, {}, {}
	for _, n in game:GetService("CollectionService"):GetTagged("WalkNode") do
		if n:IsDescendantOf(Workspace) then
			local id = tostring(n:GetAttribute("Id"))
			cross[id] = n:GetAttribute("Crosswalk") == true
			table.insert(nodes, { id, n.Position, n:GetAttribute("Links"), n:GetAttribute("Intersection") })
			index[id] = #nodes
		end
	end
	local walk = {}
	for _, n in nodes do
		local links = {}
		for id in string.gmatch(tostring(n[3]), "[^,]+") do
			local to = index[id]
			if to and not (cross[n[1]] and cross[id]) then
				table.insert(links, to)
			end
		end
		table.insert(walk, string.format("%.1f %.1f %.1f %s", n[2].X, n[2].Y + STAND - 0.05, n[2].Z, table.concat(links, ",")))
	end

	-- Written in chunks: a script holds 200,000 characters at most.
	local config = ReplicatedStorage.Shared.Config
	local old = config:FindFirstChild("CrowdSpots")
	if old then
		old:Destroy()
	end
	local main = Instance.new("ModuleScript")
	main.Name = "CrowdSpots"
	main.Source = "--!strict\n-- Written by ServerStorage.Tools.BuildCrowd; do not edit. groups: role|anim x y z yaw|...  walk: x y z links\n"
		.. "local out = { groups = {} :: { string }, walk = {} :: { string } }\nfor _, child in script:GetChildren() do\n\tlocal list = if string.find(child.Name, \"^Walk\") then out.walk else out.groups\n"
		.. "\tfor line in string.gmatch((require :: any)(child), \"[^\\n]+\") do\n\t\ttable.insert(list, line)\n\tend\nend\nreturn out\n"
	local function write(name, list)
		local chunk, size, k = {}, 0, 0
		local function flush()
			if #chunk > 0 then
				k += 1
				local part = Instance.new("ModuleScript")
				part.Name = name .. k
				part.Source = "return [[\n" .. table.concat(chunk, "\n") .. "\n]]\n"
				part.Parent = main
				chunk, size = {}, 0
			end
		end
		for _, line in list do
			table.insert(chunk, line)
			size += #line + 1
			if size > 150000 and name ~= "Walk" then
				flush()
			end
		end
		flush()
	end
	write("Groups", lines)
	write("Walk", walk)
	main.Parent = config
	return `{#lines} groups, {count} people, {tried} places tried, {#walk} walk nodes`
end

return Crowd
