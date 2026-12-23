--!strict
-- Studio tool: furnishes the bank, the jewelers and the casino (.casino() is called by BuildSites.casino) (rooms and loot from Kit_Vaults) and hangs the models on the live
-- steps in Map.Robberies. Shell, doors and step parts are GenerateGraybox's; the street front is Kit_Heroes'.
--   require(game.ServerStorage.Tools.BuildVaults).bank() / .jeweler()      Re-running replaces its own output.
local Workspace = game:GetService("Workspace")
local SiteKit = require(script.Parent.SiteKit) :: any
local CF, V = CFrame.new, Vector3.new
local Build = {}

local function open(name: string)
	local map = (Workspace :: any).Map
	local shell: any
	for _, d in map:GetDescendants() do
		if d.Name == name and d:FindFirstChild("Floor") then
			shell = d
			break
		end
	end
	local origin = shell.Floor.CFrame * CF(0, shell.Floor.Size.Y / 2, 0)
	local decor = map.HeistSites[name .. "Decor"]
	local half = shell.Floor.Size / 2
	for _, d in decor:GetChildren() do -- block furniture from before
		local at = if d:IsA("BasePart") then origin:PointToObjectSpace(d.Position) else nil
		if d.Name == "Rooms" or (at and math.abs(at.X) < half.X + 0.4 and math.abs(at.Z) < half.Z + 0.4) then
			d:Destroy()
		end
	end
	local rooms = Instance.new("Model")
	rooms.Name = "Rooms"
	return SiteKit.new(rooms, origin), map.Robberies[name], shell, decor
end

local dress = SiteKit.dress

local function floorOf(s: any, part: BasePart): CFrame
	local at = s.origin:PointToObjectSpace(part.Position)
	return CF(at.X, 0, at.Z)
end

local function sorted(model: Instance, name: string, s: any): { any }
	local list = {}
	for _, d in model:GetChildren() do
		if d.Name == name then
			table.insert(list, d)
		end
	end
	table.sort(list, function(a: any, b: any)
		local p, q = s.origin:PointToObjectSpace(a.Position), s.origin:PointToObjectSpace(b.Position)
		if math.abs(p.Z - q.Z) > 0.5 then
			return p.Z < q.Z
		end
		return p.X < q.X
	end)
	return list
end

local function guards(s: any, live: any, posts: { any })
	for i, g in sorted(live, "GuardPost", s) do
		local p = posts[i]
		g.CFrame = s.origin * CF(p[1], 0.1, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0)
		g:SetAttribute("Patrol", V(p[4], 0, p[5]))
	end
end

function Build.bank()
	local s, live, shell, decor = open("FirstVeranoBank")
	s:kit("BK_Hall")
	shell.Teller.Transparency = 1
	for i, cart in sorted(live, "Cart", s) do
		local at = floorOf(s, cart) * CFrame.Angles(0, math.rad((i * 47) % 14 - 7), 0)
		dress(cart, s:kit("BK_Cart" .. ({ 1, 2, 3, 1, 3 })[i % 5 + 1], at), s:kit("BK_CartEmpty", at))
		s:block(V(3.6, 2, 2.8), at * CF(0, 1, 0))
	end
	dress(live.VaultDoor, s:kit("BK_Door", CF(0, 0, 3.6)), s:kit("BK_DoorOpen", CF(0, 0, 3.6)))
	dress(live.DrillMount, nil, s:kit("BK_Drill", CF(2.6, 0, 1.4)))
	dress(live.Keypad)
	for _, x in { -36, 36 } do
		for _, z in { -34, -7 } do
			s:block(V(3, 29, 3), CF(x, 14.5, z))
		end
	end
	for x = -45, 45, 30 do
		for _, z in { -32, -8 } do
			s:light(x, 19, z, 40, 0.42, SiteKit.WARM)
		end
	end
	for x = -45, 45, 22.5 do
		s:light(x, 12, 25, 32, 0.42, SiteKit.COOL)
	end
	for _, x in { -17.2, 0, 17.2 } do
		s:marker("ClerkSpot", CF(x, 0, -16.6), { Shop = "First Verano Bank" })
	end
	s:people("office", CF(), "sit -50.4 -32 -90 2.2;sit 50.4 -12 90 2.2;sitTalk 43 -33.9 -90 2.2;sitText -43 -9.6 90 2.2")
	s:people("street", CF(), "idle 0 -31 0 0;text 1.4 -35 10 0;idle -0.6 -38 -8 0;serve 17 -25 180 0;browse 21 -30.6 0 0;talk -26 -27 90 0;listen -29.4 -27 -90 0")
	guards(s, live, { { -20, -39.6, 180, -16, 0 }, { 20, -39.6, 180, 16, 0 }, { 39.9, -18, 90, 0, 14 } })
	s.parent.Parent = decor
	return #s.parent:GetDescendants()
end

function Build.jeweler()
	local s, live, _, decor = open("MarisolJewelers")
	s:kit("JW_Hall")
	for i, case in sorted(live, "Case", s) do
		local at = floorOf(s, case)
		s:kit("JW_Case", at)
		s:block(V(5, 2.4, 3), at * CF(0, 1.2, 0))
		local subject = Instance.new("Model")
		subject.Name = "Jewels"
		subject.Parent = s.parent
		s:kit("JW_Set" .. ((i * 2 + (i - 1) // 8) % 5 + 1), at, subject)
		s:kit("JW_Glass", at, subject)
		dress(case, subject, s:kit("JW_Smashed", at))
	end
	dress(live.FrontGlass, s:kit("JW_Front", CF(0, 0, -34.5)), s:kit("JW_FrontBroken", CF(0, 0, -34.5)))
	dress(live.BackDoor, s:kit("JW_Door", CF(30, 0, 34.5)), s:kit("JW_DoorOpen", CF(30, 0, 34.5)))
	local safe = CF(-41.4, 0, 30) * CFrame.Angles(0, math.rad(-90), 0) -- back to the wall, looking into the room
	dress(live.Safe, s:kit("HL_Safe", safe), s:kit("HL_SafeOpen", safe))
	for _, d in decor:GetChildren() do -- the block shopfront
		if table.find({ "Hedge", "Planter", "WindowAwning", "FasciaGlow", "DoorPier" }, d.Name) then
			d:Destroy()
		end
	end
	s:kit("JW_Shop", CF(0, 0, -35.1))
	for x = -33, 33, 22 do
		s:light(x, 13, -22, 34, 0.4, SiteKit.WARM)
		s:light(x, 13, -3, 34, 0.4, SiteKit.WARM)
	end
	for x = -33, 33, 22 do
		s:light(x, 14, 22, 28, 0.4, SiteKit.COOL)
	end
	s:marker("ClerkSpot", CF(-7, 0, 7.4), { Shop = "Marisol Jewelers" })
	s:marker("ClerkSpot", CF(-16, 0, 7.4), { Shop = "Marisol Jewelers" })
	s:people("office", CF(), "browse -25 -18.6 180 0;talk 14 -3.6 180 0;listen 17.4 -3.6 180 0;browse 36 -18.6 180 0;sitText -40 -24 -90 2.2")
	guards(s, live, { { 10, -9.6, 180, 22, 0 }, { -27, 16, 90, 0, 9 } })
	s.parent.Parent = decor
	return #s.parent:GetDescendants()
end

-- The Golden Tern: BuildSites.casino makes the shell, this puts everything in it (and the fountain before it).
function Build.casino()
	local map = (Workspace :: any).Map
	local decor, live = map.HeistSites.GoldenTernDecor, map.Robberies.GoldenTern
	local old = decor:FindFirstChild("Rooms")
	if old then
		old:Destroy()
	end
	local rooms = Instance.new("Model")
	rooms.Name = "Rooms"
	local s = SiteKit.new(rooms, CF(1585, 0.6, 400))
	local FLOOR = 0.15
	s:kit("CS_Hall")
	s:kit("CS_Fountain", CF(0, 0, -122))
	-- the floor
	local n = 0
	for _, x in { -76, -62, 62, 76 } do -- banks of slot machines, back to back
		for k = 0, 6 do
			for _, turn in { -1, 1 } do
				n += 1
				s:kit("CS_Slot" .. ((n * 3 + n // 5) % 4 + 1), CF(x + turn * 1.55, FLOOR, -49 + k * 2.9) * CFrame.Angles(0, math.rad(-90 * turn), 0))
			end
		end
		s:people("street", CF(x, FLOOR, 0), "sit 4.95 -43.2 90 2.2;sit 4.95 -34.5 90 2.2;sit -4.95 -46.1 -90 2.2;sit -4.95 -37.4 -90 2.2;cheer 7.8 -40 90 0")
	end
	local function game_(kit: string, x: number, z: number, yaw: number, people: string)
		local at = CF(x, FLOOR, z) * CFrame.Angles(0, math.rad(yaw), 0)
		s:kit(kit, at)
		s:people("dealer", at, if kit == "CS_Craps" then "serve 0 5 0 0" elseif kit == "CS_Blackjack" then "serve 0 2.9 0 0" else "serve 1 4.8 0 0")
		s:people("street", at, people)
	end
	game_("CS_Roulette", -36, -36, 0, "sit -1.6 -5 180 2.2;sitTalk 1 -5 180 2.2;sit 6.2 -5 180 2.2;cheer -9.6 0 -90 0")
	game_("CS_Roulette", 36, -36, 0, "sit 1 -5 180 2.2;sit 3.6 -5 180 2.2;browse 9.4 -1 90 0")
	game_("CS_Blackjack", -46, -14, 0, "sit -5.8 -3.7 238 2.2;sitTalk 0 -6.5 180 2.2;sit 5.8 -3.7 122 2.2")
	game_("CS_Blackjack", -27, -14, 0, "sit 0 -6.5 180 2.2;sit 7.1 -2.2 105 2.2")
	game_("CS_Blackjack", 46, -14, 0, "sit -5.8 -3.7 238 2.2;sit 0 -6.5 180 2.2")
	game_("CS_Blackjack", 27, -14, 0, "sitTalk -5.8 -3.7 238 2.2;sit 5.8 -3.7 122 2.2;listen 9.6 -5 110 0")
	game_("CS_Craps", -34, 4, 0, "cheer -4 -5 180 0;talk 0 -5 180 0;cheer 4 -5 180 0;drink 9.4 0 90 0")
	game_("CS_Craps", 33, 4, 0, "cheer -3 -5 180 0;listen 2.4 -5 180 0;cheer 5 -5 180 0")
	s:kit("CS_Wheel", CF(33, FLOOR, -55.6) * CFrame.Angles(0, math.pi, 0))
	s:people("dealer", CF(27.4, FLOOR, -53), "wave 0 0 180 0")
	-- the car that can be won
	s:kit("CS_Podium", CF(0, FLOOR, -20))
	s:kit("PC_CorsoVento", CF(0, FLOOR + 0.93, -20) * CFrame.Angles(0, math.rad(-32), 0))
	s:block(V(12, 7, 18), CF(0, 4.5, -20) * CFrame.Angles(0, math.rad(-32), 0))
	s:people("street", CF(0, FLOOR, -20), "browse -7 -12 210 0;talk 4 -13.6 190 0;listen 6.8 -12.4 150 0;text 13.4 3 90 0")
	-- the bar and the stage
	s:people("dealer", CF(-88.2, FLOOR, -4) * CFrame.Angles(0, math.rad(-90), 0), "serve -5 -5.6 0 0;work 6 -5.6 0 0")
	s:people("club", CF(-88.2, FLOOR, -4) * CFrame.Angles(0, math.rad(-90), 0), "sit -7.5 -12.8 180 2.2;sitTalk -4.5 -12.8 180 2.2;sit 4.5 -12.8 180 2.2;drink 0 -15.6 0 0")
	s:people("club", CF(88.4, FLOOR + 1.6, -4) * CFrame.Angles(0, math.rad(90), 0), "danceB -4 -8 0 0;dance 1 -6 10 0")
	s:people("street", CF(88.4, FLOOR, -4) * CFrame.Angles(0, math.rad(90), 0), "sit -11.8 -20.1 130 1.7;sit 2.8 -21.6 230 1.7;sitTalk 6.2 -20.1 130 1.7;cheer -4 -24 180 0")
	s:marker("ClerkSpot", CF(-8, FLOOR, 18), { Shop = "Golden Tern" })
	s:marker("ClerkSpot", CF(8, FLOOR, 18), { Shop = "Golden Tern" })
	s:people("street", CF(0, FLOOR, 0), "browse -8 8.6 180 0;idle 8 8.6 180 0;text 9 4.6 180 0;talk -12 -51 200 0;listen -9 -52.4 60 0;sit -34 -55.4 180 1.7;sitText 55.6 -55.4 180 1.7")
	-- what can be taken
	local parts: { [string]: { any } } = {}
	for _, p in live:GetDescendants() do
		if p:IsA("BasePart") then
			local id = p:GetAttribute("StepId") or p:GetAttribute("Step") or p.Name
			parts[id] = parts[id] or {}
			table.insert(parts[id], p)
		end
	end
	for i, p in parts.cage do
		local at = s.origin:ToObjectSpace(p.CFrame).Position
		dress(p, s:kit("CS_Till" .. ((i - 1) % 3 + 1), CF(at.X, 4.4, at.Z)))
	end
	for i, p in parts.cart do
		local at = s.origin:ToObjectSpace(p.CFrame).Position
		local cf = CF(at.X, 0.26, at.Z) * CFrame.Angles(0, math.rad(90 + (i * 47) % 12 - 6), 0)
		dress(p, s:kit("BK_Cart" .. ({ 1, 2, 3, 1, 3 })[i % 5 + 1], cf), s:kit("BK_CartEmpty", cf))
		s:block(V(3.6, 2, 2.8), cf * CF(0, 1, 0))
	end
	dress(parts.keycard[1], s:kit("CS_Card", CF(63, 3.62, 43) * CFrame.Angles(0, 0.4, 0)))
	dress(parts.keypad[1])
	dress(live.VaultHatch, s:kit("CS_Door", CF(-58, 0.1, 14.6)), s:kit("CS_DoorOpen", CF(-58, 0.1, 14.6)))
	-- light
	for x = -75, 75, 30 do
		for _, z in { -46, -22, 2 } do
			s:light(x, 20, z, 40, 0.36, SiteKit.WARM)
		end
	end
	for _, q in { { -46, -24 }, { 0, -22 }, { 46, -24 } } do
		s:light(q[1], 13, q[2], 30, 0.45, Color3.fromRGB(255, 150, 200))
	end
	for _, x in { -76, -42 } do
		s:light(x, 12, 28, 32, 0.42, SiteKit.COOL)
		s:light(x, 12, 48, 32, 0.42, SiteKit.COOL)
	end
	for _, q in { { -14, 28 }, { 14, 28 }, { 0, 48 } } do
		s:light(q[1], 12, q[2], 32, 0.4, SiteKit.SOFT)
	end
	for _, q in { { 44, 26 }, { 76, 26 }, { 60, 46 } } do
		s:light(q[1], 13, q[2], 32, 0.4, SiteKit.WARM)
	end
	rooms.Parent = decor
	return #rooms:GetDescendants()
end

return Build
