-- Studio tool: Verano Bay Prison. Places the PR_* models of Kit_Prison in Workspace.Map.Lockup and adds what moves,
-- glows or can be used. Replaces the whole Lockup. Run after BuildParks (it clears the garden the storm drain comes up in):
--   require(game.ServerStorage.Tools.BuildPrison:Clone()).build()
-- Local space: middle of the yard, ground y = 0, main gate at -Z.
-- Tags read by ArrestService and PrisonService:
--   JailCell (Cell)      where an inmate is put             JailExit   where a released one comes out
--   JailJob (Action, Label)   work that shortens the sentence    JailStash (Label)   places to search
--   JailPanel (Kind)     something to act on: fuse, crack, grate, rope, gate, card
--   JailMover (Kind, Move, Turn)   the piece that moves when that is done; JailRope the rope's path (Order)
--   JailPatrol (Route, Order)   JailAlarm lamps   PrisonLight (Index) the searchlights
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local Kit = game:GetService("ServerStorage").Kit
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad

local BuildPrison = {}
BuildPrison.FRAME = CF(2816.952, 0, 1021.369) * ANG(0, rad(5.384), 0)

local function part(parent, name, size, cf, col, material)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Anchored = name, size, cf, col, true
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function BuildPrison.build()
	local map = Workspace.Map
	local Y = BuildPrison.FRAME
	local old = map:FindFirstChild("Lockup")
	if old then
		old:Destroy()
	end
	local lockup = Instance.new("Folder")
	lockup.Name = "Lockup"
	lockup.Parent = map

	-- What stood where the drain comes up.
	for _, group in map.Midtown:GetChildren() do
		for _, m in if group:IsA("Folder") then group:GetChildren() else {} do
			local at = if m:IsA("Model") then m:GetPivot().Position elseif m:IsA("BasePart") then m.Position else nil
			if at then
				local l = Y:PointToObjectSpace(at)
				if (math.abs(l.X) < 138 and math.abs(l.Z) < 138) or (l.X > 125 and l.X < 182 and l.Z > 88 and l.Z < 136) then
					m:Destroy()
				end
			end
		end
	end

	local function kit(name, cf, as)
		local m = Kit[name]:Clone()
		for _, d in m:GetDescendants() do
			if d:IsA("SurfaceGui") then
				local b = d.Parent
				d.MaxDistance = math.clamp(math.max(b.Size.X, b.Size.Y) * 22, 90, 900)
			elseif d:IsA("BasePart") and (d.Name == "clear" or d.Name == "clear2") then
				d.Material, d.Transparency, d.CastShadow = Enum.Material.Glass, if d.Name == "clear" then 0.72 else 0.2, false
			elseif d:IsA("BasePart") and (d.Name == "wire" or d.Name == "cloth") then
				d.CanCollide = false
			end
		end
		m.Name = as or name
		m:PivotTo(Y * cf)
		m.Parent = lockup
		return m
	end
	local function tag(p, name, attrs)
		for k, v in attrs or {} do
			p:SetAttribute(k, v)
		end
		CollectionService:AddTag(p, name)
		return p
	end
	-- An invisible place. subject = what lights up when somebody stands at it.
	local function spot(name, cf, attrs, size, subject)
		local p = part(lockup, name, size or V(3, 1, 3), Y * cf, Color3.new(1, 1, 1))
		p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 1, false, false, false
		if subject then
			local o = Instance.new("ObjectValue")
			o.Name, o.Value, o.Parent = "Subject", subject, p
		end
		return tag(p, name, attrs)
	end
	local function lamp(x, y, z, range, brightness, color)
		local p = part(lockup, "Lamp", V(0.4, 0.4, 0.4), Y * CF(x, y, z), Color3.new(1, 1, 1))
		p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 1, false, false, false
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows, l.Parent = range, brightness * 0.5, color or Color3.fromRGB(255, 232, 200), false, p
	end

	-- Ground, with a gap over the storm drain (x > 107, z 104.7 to 119.3).
	local yard = part(lockup, "Yard", V(1, 1, 1), Y, Color3.new(1, 1, 1))
	yard.Transparency, yard.CanCollide, yard.CanQuery, yard.CastShadow = 1, false, false, false
	local DIRT = Color3.fromRGB(196, 180, 148)
	for _, g in { { -131, 107, -131, 131 }, { 107, 131, -131, 104.7 }, { 107, 131, 119.3, 131 } } do
		part(lockup, "Ground", V(g[2] - g[1], 1, g[4] - g[3]), Y * CF((g[1] + g[2]) / 2, -0.5, (g[3] + g[4]) / 2), DIRT, Enum.Material.Sand)
	end
	Workspace.Terrain:FillBlock(Y * CF(137, -6.6, 112), V(64, 12.4, 15), Enum.Material.Air)

	for _, name in { "PR_Wall", "PR_Gate", "PR_Block", "PR_Mess", "PR_Works", "PR_Admin", "PR_Yard", "PR_Drain" } do
		kit(name, CF())
	end
	for i, c in { { -130, -130, 45 }, { 130, -130, -45 }, { 130, 130, -135 }, { -130, 130, 135 } } do
		local tower = kit("PR_Tower", CF(c[1], 0, c[2]) * ANG(0, rad(c[3]), 0))
		if i <= 2 then
			-- the lamp itself: turned by PrisonController on every client, aimed by Logic.Searchlight
			local at = Y * CF(c[1], 32.2, c[2]) * ANG(0, rad(c[3]), 0) * CF(0, 0, 7.6)
			local head = part(lockup, "SearchLamp", V(2.6, 2.6, 3), at, Color3.fromRGB(46, 52, 62), Enum.Material.Metal)
			head.CanCollide = false
			local lens = part(head, "Lens", V(2.1, 2.1, 0.3), at * CF(0, 0, 1.5), Color3.fromRGB(255, 246, 214), Enum.Material.Neon)
			lens.CanCollide = false
			tag(head, "PrisonLight", { Index = i })
			tower:SetAttribute("Lamp", i)
		end
	end

	-- What moves ---------------------------------------------------------------------------------------------------
	local function mover(kitName, cf, kind, move, turn)
		local m = kit(kitName, cf, "Mover_" .. kind)
		return tag(m, "JailMover", { Kind = kind, Move = move, Turn = turn })
	end
	mover("PR_Leaf", CF(-6, 0, -130), "gate", V(-11.6, 0, 0))
	mover("PR_Leaf", CF(6, 0, -130), "gate", V(11.6, 0, 0))
	mover("PR_Door", CF(-130, 0, -53) * ANG(0, rad(90), 0), "fuse", V(0, 10.2, 0))
	local crack = mover("PR_Crack", CF(130, 0, 0) * ANG(0, rad(90), 0), "crack")
	local grate = mover("PR_Grate", CF(115, 0.3, 112), "grate", V(-8.6, 0.12, 0))
	local inner = mover("PR_KeyDoor", CF(84, 0.3, -88.45), "cardIn", V(-7.3, 0, 0))
	local outer = mover("PR_KeyDoor", CF(100, 0.3, -130.75), "cardOut", V(-7.3, 0, 0))
	local fuse = kit("PR_Fuse", CF(-128.1, 0, -41.5) * ANG(0, rad(90), 0))

	-- keycard readers
	local function reader(cf)
		local m = Instance.new("Model")
		m.Name = "Reader"
		part(m, "Box", V(1.1, 1.8, 0.4), Y * cf, Color3.fromRGB(38, 43, 51))
		part(m, "Slot", V(0.8, 0.25, 0.1), Y * cf * CF(0, 0.45, -0.22), Color3.fromRGB(255, 70, 58), Enum.Material.Neon)
		part(m, "Pad", V(0.8, 0.8, 0.1), Y * cf * CF(0, -0.3, -0.22), Color3.fromRGB(120, 130, 142))
		m.Parent = lockup
		return m
	end
	local function panel(kind, cf, subject, size)
		return spot("JailPanel", cf, { Kind = kind }, size or V(2, 2, 2), subject)
	end
	panel("fuse", CF(-126.4, 4.4, -41.5), fuse)
	panel("crack", CF(127.8, 4.6, 0), crack)
	panel("crack", CF(132.4, 4.6, 0), crack)
	panel("grate", CF(115, 1.4, 112), grate)
	panel("cardIn", CF(90, 4.6, -87.2), reader(CF(90, 4.6, -87.7) * ANG(0, rad(180), 0)))
	panel("cardIn", CF(90, 4.6, -90.4), reader(CF(90, 4.6, -89.6)))
	panel("cardOut", CF(106, 4.6, -129), reader(CF(106, 4.6, -129.8) * ANG(0, rad(180), 0)))
	panel("cardOut", CF(106, 4.6, -132.4), reader(CF(106, 4.6, -131.7)))
	panel("gate", CF(11, 4.6, -121.4), reader(CF(13, 4.6, -123.2) * ANG(0, rad(180), 0)))
	panel("gate", CF(11, 4.6, -138.6), reader(CF(13, 4.6, -136.8)))
	-- the sheet rope: hooks on the west wall, and the way over it
	local hook = Instance.new("Model")
	hook.Name = "RopeHook"
	for _, z in { -0.8, 0.8 } do
		part(hook, "Hook", V(1.6, 0.4, 0.4), Y * CF(-128.2, 3.2, -92 + z), Color3.fromRGB(217, 163, 43), Enum.Material.Metal)
	end
	part(hook, "Plate", V(0.3, 5, 3.4), Y * CF(-128.7, 5, -92), Color3.fromRGB(122, 74, 54), Enum.Material.Brick)
	hook.Parent = lockup
	panel("rope", CF(-126.6, 3.6, -92), hook)
	for i, p in { { -127, 3, -92 }, { -127, 25.4, -92 }, { -133.4, 25.4, -92 }, { -134.6, 3, -92 } } do
		spot("JailRope", CF(p[1], p[2], p[3]) * ANG(0, rad(90), 0), { Order = i }, V(1, 1, 1))
	end
	-- the crack in the wall is easier to find with a lamp over it
	for _, l in { { -127.6, 12.4, -53 }, { 127.6, 13, 0 } } do
		local bulb = part(lockup, "Bulkhead", V(0.8, 0.9, 2.2), Y * CF(l[1], l[2], l[3]), Color3.fromRGB(255, 214, 150), Enum.Material.Neon)
		local pl = Instance.new("PointLight")
		pl.Range, pl.Brightness, pl.Color, pl.Shadows, pl.Parent = 22, 0.8, Color3.fromRGB(255, 214, 150), false, bulb
		CollectionService:AddTag(bulb, "NightLight")
	end

	-- People's places ----------------------------------------------------------------------------------------------
	for tier = 0, 1 do
		for k = 1, 8 do
			spot("JailCell", CF(-48 + (k - 1) * 14, (if tier == 0 then 0.3 else 13.4) + 1.2, 119), { Cell = tier * 8 + k })
		end
	end
	spot("JailExit", CF(0, 1.2, -146))
	for _, j in {
		{ "Press plates", "Plate press", 80, 84.4, "PR_Works" },
		{ "Press plates", "Plate press", 94, 84.4 },
		{ "Sort plates", "Conveyor", 111, 86 },
		{ "Fold laundry", "Laundry table", 82, 106.6 },
		{ "Load washer", "Washers", 80, 120.6 },
		{ "Load washer", "Dryers", 91, 120.6 },
		{ "Serve food", "Serving line", -104, 110.6 },
		{ "Scrub pots", "Stove", -110, 120.8 },
		{ "Bus tables", "Cafeteria tables", -104.5, 86 },
		{ "Lift weights", "Weight benches", 82, 8 },
	} do
		spot("JailJob", CF(j[3], 3.4, j[4]), { Action = j[1], Label = j[2] }, V(2, 2, 2))
	end
	local rng = Random.new(3)
	local function bundle(x, y, z, label)
		local m = Instance.new("Model")
		m.Name = "Stash"
		for i = 1, 3 do
			local c = ({ Color3.fromRGB(222, 124, 58), Color3.fromRGB(240, 236, 226), Color3.fromRGB(112, 126, 142) })[i]
			part(m, "Cloth", V(2.2 - i * 0.3, 0.5, 1.7 - i * 0.2), Y * CF(x, y + 0.25 + (i - 1) * 0.45, z) * ANG(0, rng:NextNumber(-0.5, 0.5), rad(rng:NextNumber(-6, 6))), c, Enum.Material.Fabric)
		end
		m.Parent = lockup
		spot("JailStash", CF(x, y + 1.2, z), { Label = label }, V(2, 2, 2), m)
	end
	bundle(-34, 0.3, 125.4, "Loose bundle")
	bundle(22, 13.4, 125.4, "Loose bundle")
	bundle(104, 0.3, 124.6, "Laundry pile")
	bundle(74, 0.3, 100, "Laundry pile")
	bundle(-73.4, 0.3, 110, "Old aprons")
	bundle(103, 0.1, 22, "Gym towels")

	-- Officers' rounds
	for route, points in {
		{ { -54, 101.6 }, { 54, 101.6 } },
		{ { 10, -70 }, { 10, 36 }, { 45, 36 }, { 45, -66 } },
		{ { 74, 76 }, { 98, 76 }, { 98, 100 }, { 98, 76 } },
		{ { -104.5, 67 }, { -104.5, 103 } },
		{ { -112, -76 }, { -18, -76 } },
	} do
		for order, p in points do
			spot("JailPatrol", CF(p[1], 0.4, p[2]), { Route = route, Order = order }, V(1, 0.2, 1))
		end
	end

	-- Lamps --------------------------------------------------------------------------------------------------------
	for x = -52, 52, 26 do
		lamp(x, 20, 86, 34, 1.1)
		lamp(x, 11, 108, 22, 0.8)
		lamp(x, 23, 112, 24, 0.8)
	end
	for _, l in { { -113, 80 }, { -96, 92 }, { -80, 80 }, { -110, 118 }, { -86, 118 } } do
		lamp(l[1], 13, l[2], 30, 1)
	end
	for _, l in { { 82, 78 }, { 110, 78 }, { 82, 110 }, { 108, 112 } } do
		lamp(l[1], 13, l[2], 30, 1, Color3.fromRGB(226, 238, 255))
	end
	for _, l in { { 84, -110 }, { 108, -110 } } do
		lamp(l[1], 10, l[2], 28, 0.9)
	end
	for _, x in { 113, 128, 142 } do
		local b = part(lockup, "TunnelLamp", V(1.6, 0.4, 0.8), Y * CF(x, -2.5, 109.4), Color3.fromRGB(255, 190, 110), Enum.Material.Neon)
		b.CanCollide = false
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows, l.Parent = 16, 1.2, Color3.fromRGB(255, 190, 110), false, b
	end
	for _, m in { { -112, -112 }, { 44, -78 }, { 116, 48 }, { -112, 52 } } do
		local head = part(lockup, "Flood", V(1, 1, 1), Y * CF(m[1], 33, m[2]), Color3.fromRGB(255, 243, 214), Enum.Material.Neon)
		head.CanCollide = false
		local l = Instance.new("PointLight")
		l.Range, l.Brightness, l.Color, l.Shadows, l.Enabled, l.Parent = 60, 1.6, Color3.fromRGB(255, 236, 205), false, false, head
		CollectionService:AddTag(head, "NightLight")
	end
	for _, a in { { -66, 14, 69 }, { 66, 14, 69 }, { -124, 14, 61 }, { 124, 14, 61 }, { 12, 22, -124 }, { -12, 22, -124 }, { 62, 20, -87 }, { -7, 13, 72 }, { 7, 13, 72 } } do
		local l = part(lockup, "AlarmLamp", V(1.5, 1.5, 1.5), Y * CF(a[1], a[2], a[3]), Color3.fromRGB(110, 20, 20))
		l.Shape, l.CanCollide = Enum.PartType.Ball, false
		tag(l, "JailAlarm")
	end
	BuildPrison.traffic()
	return #lockup:GetDescendants()
end

-- The dead end in front of the gate: long lorries turned with their nose through it. Moves the turn 26 studs back in
-- the finished traffic data (BuildTraffic writes it afresh; run this tool after it).
function BuildPrison.traffic()
	local moved = 0
	for _, chunk in game:GetService("ReplicatedStorage").Shared.Traffic.LocalRoads:GetChildren() do
		local text = chunk.Source
		if string.find(text, "DPrisonRoad", 1, true) then
			local new = string.gsub(text, "(\n%d+ )(%S+) (%S+) (%S+)([^\n]*DPrisonRoad[^\n]*)", function(id, x, y, z, rest)
				local l = BuildPrison.FRAME:PointToObjectSpace(V(tonumber(x), 0, tonumber(z)))
				if string.find(rest, "turn") and l.Z < -150 and l.Z > -160 and math.abs(l.X) < 6 then
					return nil -- done before
				end
				if l.Z > -156 then
					moved += 1
					local p = BuildPrison.FRAME * V(l.X - 1, 0, l.Z - 26)
					return id .. string.format("%.2f %s %.2f", p.X, y, p.Z) .. rest
				end
				return nil
			end)
			chunk.Source = new
		end
	end
	return moved
end

return BuildPrison
