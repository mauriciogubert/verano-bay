--!strict
-- Studio tool: Pelican Field (cargo plane, hangar, compound, light aircraft) and the freight train as models from Kit_Haul,
-- the exotic showroom from Kit_Show and the three corner stores from Kit_Store.
--   .airfield(), .showroom() are called by BuildSites, .train(site) by BuildRailway; .stores() on its own.
-- The block work underneath stays as invisible collision. Re-running replaces its own output.
local Workspace = game:GetService("Workspace")
local SiteKit = require(script.Parent.SiteKit) :: any
local CF, V, ANG = CFrame.new, Vector3.new, CFrame.Angles
local rad = math.rad
local dress = SiteKit.dress
local Build = {}

local function rooms(decor: Instance, origin: CFrame): any
	local old = decor:FindFirstChild("Rooms")
	if old then
		old:Destroy()
	end
	local m = Instance.new("Model")
	m.Name = "Rooms"
	return SiteKit.new(m, origin)
end
local function steps(live: Instance, origin: CFrame): { [string]: { any } }
	local by: { [string]: { any } } = {}
	for _, p in live:GetDescendants() do
		local id = if p:IsA("BasePart") then p:GetAttribute("Step") else nil
		if id then
			by[id] = by[id] or {}
			table.insert(by[id], { part = p, at = origin:ToObjectSpace((p :: BasePart).CFrame).Position })
		end
	end
	return by
end
-- a kit drawn 14 (or so) long along x, pulled to length
local function stretch(m: Model, base: CFrame, f: number)
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local at = base:ToObjectSpace(d.CFrame)
			d.Size *= V(f, 1, 1)
			d.CFrame = base * (at - at.Position + at.Position * V(f, 1, 1))
		end
	end
end

function Build.airfield()
	local map = (Workspace :: any).Map
	local field = map.HeistSites.PelicanFieldDecor
	local f = rooms(field, CF(-1580, 0.6, 680))
	SiteKit.sweep(field, { "PlaneBody", "PlaneStripe", "PlaneCabin", "PlaneWing", "PlaneTail", "PlaneTailWing", "PlaneProp", "PlaneGear" }, {})
	for k = 0, 3 do
		local at = CF(60, 0, 150 + k * 62) * ANG(0, rad(90 + (k * 37) % 9 - 4), 0)
		f:kit("AF_Light" .. (k + 1), at)
		f:block(V(4.6, 4.6, 28), at * CF(0, 5, 0))
		f:block(V(38, 0.6, 5), at * CF(0, 9.3, -2))
	end
	f:people("street", CF(60, 0, 150), "talk -4 12 0 0;listen -4 8.6 180 0")
	f:people("worker", CF(60, 0, 212), "work -16.4 0 -90 0;browse 4 8 0 0")
	f.parent.Parent = field

	local decor, live = map.HeistSites.PelicanCargoDecor, map.Robberies.PelicanCargo
	for _, p in decor:GetChildren() do -- the hangar's shell in clean sheet metal
		if p:IsA("BasePart") and p.Material == Enum.Material.CorrodedMetal then
			p.Material, p.Color = Enum.Material.Metal, Color3.fromHex("#d3dbe2")
		end
	end
	local s = rooms(decor, CF(-1480, 0.6, 490))
	SiteKit.sweep(decor, {
		"FencePost", "GuardhouseGlass", "GuardhouseRoof", "Truss", "LightPanel", "OfficeDesk", "FreightBox", "Cheatline", "Wing", "Engine", "Propeller",
		"TailWing", "GearPod", "GearWheel", "CockpitGlass", "TailBoom", "TailFin", "HoldRib", "TugBody", "TugCab", "BaggageCart",
	}, { "FenceMesh", "Guardhouse", "HoldFloor", "HoldKeel", "HoldWall", "HoldShoulder", "HoldRoof", "Bulkhead", "NoseUpper", "NoseLower", "NoseTip", "NoseGear", "Ramp", "Pallet" })
	local by = steps(live, s.origin)

	-- the fence: { from x, z, to x, z, yaw so that the barbed wire leans out }
	for _, r in { { -116, -150, 36, -150, 0 }, { 64, -150, 116, -150, 0 }, { -116, 150, 116, 150, 180 }, { -116, -150, -116, 55, 90 }, { -116, 65, -116, 150, 90 }, { 116, -150, 116, 150, -90 } } do
		local a, b = V(r[1], 0, r[2]), V(r[3], 0, r[4])
		local l = (b - a).Magnitude
		local n = math.floor(l / 14 + 0.5)
		for i = 0, n - 1 do
			local cf = CF(a:Lerp(b, (i + 0.5) / n)) * ANG(0, rad(r[5]), 0)
			stretch(s:kit("AF_Fence", cf), s.origin * cf, l / n / 14)
		end
		for _, p in { a, b } do
			local post = s:part("Post", V(10.6, 0.7, 0.7), CF(p + V(0, 5.3, 0)) * ANG(0, 0, rad(90)), Color3.fromHex("#b4becb"))
			post.Shape = Enum.PartType.Cylinder
		end
	end
	local gate = CF(-116, 0, 60) * ANG(0, rad(90), 0)
	dress(by.fence[1].part, s:kit("AF_Gate", gate), s:kit("AF_GateCut", gate))
	dress(by.barrier[1].part, s:kit("AF_Barrier", CF(50, 0, -150)), s:kit("AF_BarrierUp", CF(50, 0, -150)))
	s:kit("AF_Guardhouse", CF(74, 0, -142))

	-- the hangar
	s:kit("AF_Hangar")
	s:block(V(5, 3.4, 14), CF(68, 1.7, 126))
	dress(by.manifest[1].part, s:kit("AF_Terminal", CF(68, 3.4, 126)))
	for _, x in { -54, -18, 18, 54 } do
		for _, z in { 56, 100 } do
			s:light(x, 28, z, 52, 0.42, SiteKit.SOFT)
		end
	end
	s:light(-18, 26, 130, 44, 0.36, SiteKit.SOFT)
	for _, z in { 114, 134 } do
		s:light(62, 10.4, z, 28, 0.42, SiteKit.WARM)
	end
	s:people("worker", CF(0, 0.16, 0), "work 69.6 84 -90 0;work 69.6 60 -90 0;work 37.6 82 -60 0;talk -50 104 20 0;listen -52 100 200 0;text 8 116 180 0;browse -30 131 180 0")
	s:people("office", CF(0, 0.3, 0), "sitText 72.6 126 90 2.2;sit 60 141.4 0 1.7")

	-- the plane
	local P = CF(-24, 0, 0)
	s:kit("AF_Plane", P)
	for _, a in { -1, 1 } do
		s:block(V(80, 1.6, 13), P * CF(a * 46, 24.6, -46) * ANG(0, rad(-a * 7), 0))
		s:block(V(5, 5, 24), P * CF(a * 30, 22, -53))
		s:block(V(5, 5, 24), P * CF(a * 56, 22.4, -51))
		s:block(V(6, 7, 34), P * CF(a * 11, 3.6, -45))
	end
	s:block(V(10, 8, 26), P * CF(0, 21.4, 34))
	s:block(V(1.8, 26, 24), P * CF(0, 36, 30))
	s:block(V(4, 6, 6), P * CF(0, 10, -117))
	for _, z in { -80, -50, -20 } do
		s:light(-24, 18, z, 30, 0.46, SiteKit.SOFT)
	end
	for _, c in by.crate do
		local at = CF(c.at.X, 7, c.at.Z)
		dress(c.part, s:kit("AF_Crate", at), s:kit("AF_CrateGone", at))
	end

	-- ground gear
	for i, p in { { 20, -110, 0 }, { 88, -40, 0 }, { -90, -110, 0 } } do
		local at = CF(p[1], 0, p[2]) * ANG(0, rad(({ 6, -4, 12 })[i]), 0)
		s:kit("AF_Tug", at)
		s:kit("AF_Cart", at * CF(0, 0, 12.4))
		s:kit("AF_Cart", at * CF(0.5, 0, 23.4) * ANG(0, rad(5), 0))
	end
	s:kit("AF_Loader", CF(12, 0, -14) * ANG(0, rad(20), 0))
	for _, p in { { 92, 4, 0 }, { 92, 13, 3 }, { 101, 5, -4 }, { -100, -40, 6 }, { -99, -30, -3 }, { 60, -8, 14 } } do
		s:kit("AF_Pod", CF(p[1], 0, p[2]) * ANG(0, rad(p[3]), 0))
	end
	s:people("worker", CF(), "talk -8 26 100 0;listen -11.6 27 -80 0;work 85.4 8 -90 0;text 26 -104 90 0;wave 6 -120 0 0")
	s.parent.Parent = decor
	return #s.parent:GetDescendants()
end

-- t = the HeistKit site while it is being built; everything lands in t.decor, which BuildRailway welds to the root.
function Build.train(t: any)
	local cars = t.decor
	local DECK = 5.6
	SiteKit.sweep(cars, {
		"Bogie", "Wheel", "DeckSill", "LocoStripe", "LocoGlass", "LocoPlow", "LocoFan", "RailStake", "DeckPlank", "VaultRib", "CabooseGlass", "LightPanel",
	}, { "Deck", "LocoHood", "LocoCab", "LocoNose", "Headlamp", "CatchRail", "Tarp", "SpoolStack", "VaultWall", "VaultRoof", "VaultEnd", "VaultLintel", "BullionRack", "Caboose", "CabooseRoof", "Walkway" })
	for _, root in cars:GetChildren() do
		if root:GetAttribute("Seat") then
			root.Transparency = 1
		end
	end
	local s = SiteKit.new(cars, t.origin)
	for _, c in { { "FT_Loco", 120 }, { "FT_FlatA", 60 }, { "FT_Vault", 0 }, { "FT_FlatB", -60 }, { "FT_Caboose", -120 }, { "FT_Walk", -90 }, { "FT_Walk", -30 }, { "FT_Walk", 30 }, { "FT_Walk", 90 } } do
		s:kit(c[1], CF(c[2], 0, 0))
	end
	local by = steps(t.model, t.origin)
	for kind, turn in { hatchA = 0, hatchB = 180 } do
		local at = CF(by[kind][1].at.X, DECK, 0) * ANG(0, rad(turn), 0)
		dress(by[kind][1].part, s:kit("FT_Hatch", at), s:kit("FT_HatchCut", at))
	end
	for _, c in by.bullion do
		dress(c.part, s:kit("FT_Gold", CF(c.at.X, DECK + 1.2, c.at.Z)))
	end
	local flare = CF(by.flare[1].at.X, DECK, by.flare[1].at.Z) * ANG(0, rad(180), 0)
	dress(by.flare[1].part, s:kit("FT_Flare", flare), s:kit("FT_FlareLit", flare))
	for _, x in { -17, 0, 17 } do
		s:light(x, DECK + 8.6, 0, 26, 0.5, SiteKit.COOL)
	end
end

function Build.showroom()
	local map = (Workspace :: any).Map
	local decor, live = map.HeistSites.CorsoMarinaDecor, map.Robberies.CorsoMarina
	local s = rooms(decor, CF(1580, 0.6, -420) * ANG(0, math.pi, 0))
	SiteKit.sweep(decor, { "SalesDesk", "SalesTop", "TyreRack", "Tyre", "LoungeChair", "LoungeBack", "Softbox", "TurntableTop" }, { "Turntable" })
	local by = steps(live, s.origin)
	s:kit("SH_Hall")
	for _, q in { { 0, 2 }, { -40, 6 }, { 40, 6 } } do
		s:kit("SH_Table", CF(q[1], 0, q[2]))
	end
	local pane, shutter, door, keys = CF(-24, 0.2, -40), CF(0, 0, -40), CF(48, 0, 40), CF(-14, 6, 38.7)
	dress(by.glass[1].part, s:kit("SH_Pane", pane), s:kit("SH_PaneBroken", pane))
	dress(live.Shutter, s:kit("SH_Shutter", shutter), s:kit("SH_ShutterUp", shutter))
	dress(by.lockpick[1].part, s:kit("SH_Door", door), s:kit("SH_DoorOpen", door))
	dress(by.keys[1].part, s:kit("SH_Keys", keys), s:kit("SH_KeysOpen", keys))
	for _, q in { { 40, 0 }, { -40, 0 } } do -- the cars on show can't be walked through
		s:block(V(7.6, 4.6, 15), CF(q[1], 2.8, 6) * ANG(0, rad(if q[1] < 0 then 30 else -30), 0))
	end
	for x = -48, 48, 32 do
		for _, z in { -27, 27 } do
			s:light(x, 15, z, 38, 0.4, SiteKit.WARM)
		end
	end
	for _, q in { { 0, 2 }, { -40, 6 }, { 40, 6 } } do
		s:light(q[1], 16, q[2], 34, 0.6, SiteKit.SOFT)
	end
	s:people("office", CF(0, 0.2, 0), "sitText -45 33.4 180 2.2;sit -35 33.4 180 2.2;talk -24 9 90 0;serve 30 -26 0 0")
	s:people("street", CF(0, 0.2, 0), "listen -21 9.4 -90 0;browse 20 21 180 0;browse 12 35 180 0;sitTalk -58 -27.4 -90 1.7;sit -47 -19.4 0 1.7;text 56 8 90 0;browse 47 -26 0 0;drink -40 -33 60 0")
	s.parent.Parent = decor
	return #s.parent:GetDescendants()
end

function Build.stores()
	local map = (Workspace :: any).Map
	local n = 0
	for name, col in { SunnyMart = "#f08a24", HarborsideMart = "#2a8fd0", BaylineGas = "#2f9e6a" } do
		local shell, live = map.Landmarks.Blocks[name], map.Robberies[name]
		local s = rooms(shell, shell.Floor.CFrame * CF(0, shell.Floor.Size.Y / 2, 0))
		local hall = s:kit("ST_Hall")
		for _, d in hall:GetChildren() do
			if string.match(d.Name, "^paint") then
				d.Color = Color3.fromHex(col)
			end
		end
		for _, p in live:GetDescendants() do
			if p:IsA("BasePart") then
				local at = s.origin:ToObjectSpace(p.CFrame).Position
				if p.Name == "Counter" or p.Name == "Shelf" then
					p.Transparency, p.CastShadow = 1, false
				elseif p.Name == "Register" then
					local cf = CF(at.X, 4.04, at.Z)
					dress(p, s:kit("ST_Register", cf), s:kit("ST_RegisterOpen", cf))
				elseif p.Name == "CashPile" then
					local cf = CF(at.X, 3.9, at.Z) * ANG(0, rad(if at.X < -10 then -90 elseif at.X > 10 then 90 else 0), 0)
					dress(p, s:kit("ST_Cash", cf), s:kit("ST_CashGone", cf))
				end
			end
		end
		for _, x in { -23, 0, 23 } do
			for _, z in { -13, 11 } do
				s:light(x, 12.6, z, 32, 0.36, SiteKit.SOFT)
			end
		end
		s:people("street", CF(0, 0.1, 0), "browse -16 -12 -90 0;browse 16.4 -4 90 0;text 24.4 8.6 200 0;browse -24 16 180 0;browse 29.6 -8 -90 0")
		s.parent.Parent = shell
		n += #s.parent:GetDescendants()
	end
	return n
end

return Build
