-- Studio tool: aircraft to fly. Makes their bodies in ReplicatedStorage.Assets.Vehicles (helicopters from the police
-- helicopter's own kit, the propeller plane from the airfield's, the jets out of parts), and puts them where they stand.
--   require(game.ServerStorage.Tools.BuildAircraft:Clone()).build()     run after BuildHaul and BuildPolice; safe to run again
-- Markers it leaves for CrimeWatchService: ParkedAircraft (free to take) and ArmyVehicle in Fort Gannet, attributes
-- Vehicle and Color. Bodies face -Z and stand on y = 0; the attribute Spin on a part is for AircraftController.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local hex = Color3.fromHex
local M = {}

local GLASS, DARK, STEEL, RUBBER = hex("#141c28"), hex("#23272f"), hex("#9aa1ab"), hex("#1b1c20")

local function dress(p, name, size, cf, color, parent)
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
-- A body under construction: every call adds a part; paint parts take the aircraft's colour.
local function body()
	local m = Instance.new("Model")
	local b = { model = m }
	local function done(p, color)
		if color == nil then
			p.Color = Color3.new(1, 1, 1)
			p:SetAttribute("Paint", true)
		end
		return p
	end
	function b.box(size, cf, color)
		return done(dress(Instance.new("Part"), "Box", size, cf, color or Color3.new(1, 1, 1), m), color)
	end
	-- an egg: width, height, length
	function b.egg(size, cf, color)
		local p = done(dress(Instance.new("Part"), "Egg", size, cf, color or Color3.new(1, 1, 1), m), color)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
		return p
	end
	-- a tube along z
	function b.tube(d, length, at, color)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		return done(dress(p, "Tube", V(length, d, d), CF(at) * ANG(0, math.pi / 2, 0), color or Color3.new(1, 1, 1), m), color)
	end
	-- a wheel, its axle across
	function b.wheel(d, w, at)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		return dress(p, "Wheel", V(w, d, d), CF(at), RUBBER, m)
	end
	-- a flat triangle, t thick, out of two wedges
	local function tri(a, c, d, t, color)
		local ab, ac, bc = c - a, d - a, d - c
		local x, y, z = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if x > y and x > z then
			d, a = a, d
		elseif y > z and y > x then
			c, a = a, c
		end
		ab, ac, bc = c - a, d - a, d - c
		local right = ac:Cross(ab).Unit
		local up = bc:Cross(right).Unit
		local back = bc.Unit
		local h = math.abs(ab:Dot(up))
		for _, w in {
			{ V(t, h, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + c) / 2, right, up, back) },
			{ V(t, h, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + d) / 2, -right, up, -back) },
		} do
			if w[1].Z > 0.02 then
				done(dress(Instance.new("WedgePart"), "Plate", w[1], w[2], color or Color3.new(1, 1, 1), m), color)
			end
		end
	end
	-- a flat plate with four corners, in order round its edge; both: and its mirror image on the other side
	function b.plate(p1, p2, p3, p4, t, color, both)
		for _, s in if both then { 1, -1 } else { 1 } do
			local f = V(s, 1, 1)
			tri(p1 * f, p2 * f, p3 * f, t, color)
			tri(p1 * f, p3 * f, p4 * f, t, color)
		end
	end
	function b.leg(x, top, z, d)
		b.box(V(0.35, top - d / 2, 0.35), CF(x, d / 2 + (top - d / 2) / 2, z), STEEL)
		b.wheel(d, 0.6, V(x, d / 2, z))
	end
	return b
end

local function finish(m, name, wheelbase)
	local folder = ReplicatedStorage.Assets.Vehicles
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	m.Name = name
	m.PrimaryPart = nil
	m.WorldPivot = CF()
	m:SetAttribute("Wheelbase", wheelbase)
	m.Parent = folder
	return m
end

-- the parts of a kit put into a body at `at`
local function take(m, kit, at, spin)
	local copy = kit:Clone()
	copy:PivotTo(at)
	for _, p in copy:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Sign" and p.Name ~= "Block" and p.Transparency < 1 then
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
			for k in p:GetAttributes() do
				p:SetAttribute(k, nil)
			end
			for _, t in p:GetTags() do
				p:RemoveTag(t)
			end
			for _, w in p:GetChildren() do
				if not w:IsA("SurfaceAppearance") then
					w:Destroy()
				end
			end
			if p.Name == "paint" or p.Name == "deco" then
				p.Color = Color3.new(1, 1, 1)
				p:SetAttribute("Paint", true)
			end
			p:SetAttribute("Spin", spin)
			p.Parent = m
		end
	end
	copy:Destroy()
end

function M.bodies()
	local police = ReplicatedStorage.Assets.Police
	for _, name in { "HaldenHeron", "HaldenWarden" } do
		local m = Instance.new("Model")
		take(m, police.PD_Heli, CF())
		take(m, police.PD_Rotor, CF(0, 10.5, -0.4), "rotor")
		take(m, police.PD_TailRotor, CF(0.6, 8.6, 18.6), "tail")
		finish(m, name, 12)
	end

	-- the propeller plane: kept in ServerStorage.Kit; the first time it comes from the airfield
	do
		local b = body()
		take(b.model, assert(ServerStorage.Kit:FindFirstChild("AF_Light1"), "no kit AF_Light1"), CF())
		local disc = b.tube(8.6, 0.12, V(0, 4.8, -14), DARK)
		disc.Transparency = 0.72
		disc:SetAttribute("Spin", "blur")
		finish(b.model, "BrandtSwift", 13)
	end

	-- the business jet
	do
		local b = body()
		b.tube(5.6, 26, V(0, 5.1, -1))
		b.egg(V(5.6, 5.6, 18), CF(0, 5.1, -14))
		b.egg(V(5.6, 5.6, 25), CF(0, 5.1, 12) * ANG(math.rad(2), 0, 0))
		b.egg(V(4.5, 2.6, 6.4), CF(0, 6.5, -17) * ANG(math.rad(-14), 0, 0), GLASS)
		for _, s in { -1, 1 } do
			for i = 0, 5 do
				b.egg(V(0.3, 1.05, 0.85), CF(s * 2.74, 5.75, -10.4 + i * 3), GLASS)
			end
			b.box(V(0.08, 0.35, 25.6), CF(s * 2.8, 4.7, -1), hex("#2f5d86"))
			-- engines on the tail
			b.tube(2.7, 6, V(s * 4.35, 6.6, 9.4))
			b.egg(V(2.7, 2.7, 4), CF(s * 4.35, 6.6, 12.4), STEEL)
			b.tube(2.35, 0.1, V(s * 4.35, 6.6, 6.38), DARK)
			b.tube(1.3, 0.3, V(s * 4.35, 6.6, 14.1), DARK)
			b.box(V(1.6, 0.4, 3.6), CF(s * 2.9, 6.5, 9.6))
			b.plate(V(s * 21.6, 4.6, 9.8), V(s * 21.6, 4.6, 12.2), V(s * 22.2, 7, 13.4), V(s * 22.2, 7, 12), 0.22)
			b.leg(s * 3, 3.6, 7, 1.5)
		end
		b.box(V(4.6, 1.2, 12), CF(0, 2.9, 3.6))
		b.plate(V(1.6, 3.1, -1.5), V(21.6, 4.6, 9.8), V(21.6, 4.6, 12.2), V(1.6, 3.1, 8.4), 0.42, nil, true)
		b.plate(V(0, 7.2, 13), V(0, 13.6, 20.4), V(0, 13.6, 24), V(0, 6.2, 21.4), 0.4)
		b.plate(V(0, 13.6, 20), V(7.6, 13.8, 22.8), V(7.6, 13.8, 24.8), V(0, 13.6, 24), 0.28, nil, true)
		b.leg(0, 3.4, -14.5, 1.3)
		finish(b.model, "ValmontAzur", 22)
	end

	-- the fighter
	do
		local b = body()
		b.egg(V(3.5, 3.5, 27), CF(0, 4.8, -7.5))
		b.egg(V(5.4, 3.6, 33), CF(0, 4.9, 4.5))
		b.egg(V(5.2, 3.4, 13), CF(0, 5.4, -8.6))
		b.egg(V(1, 1, 5), CF(0, 4.8, -19.4), DARK)
		local canopy = b.egg(V(3, 4.6, 10), CF(0, 6.3, -9.4), hex("#c9a24a"))
		canopy.Transparency, canopy.Material = 0.55, Enum.Material.Glass
		for _, s in { -1, 1 } do
			b.box(V(1.7, 2.4, 14), CF(s * 2.6, 4.7, 5))
			b.box(V(1.35, 2, 0.1), CF(s * 2.6, 4.7, -2.02), DARK)
			b.tube(2.5, 6, V(s * 1.45, 4.9, 16.6))
			b.tube(2.15, 1.6, V(s * 1.45, 4.9, 20.1), DARK)
			local flame = b.egg(V(1.7, 1.7, 9), CF(s * 1.45, 4.9, 22.6), hex("#ff9a3c"))
			flame.Material, flame.Transparency = Enum.Material.Neon, 0.25
			flame:SetAttribute("Spin", "burner")
			b.plate(V(s * 2.3, 6, 9.5), V(s * 4, 11.4, 15.6), V(s * 4, 11.4, 18.8), V(s * 2.3, 6, 17), 0.3)
			b.tube(0.5, 7, V(s * 15.4, 5, 8.6), DARK)
			b.leg(s * 2.6, 3.9, 8, 1.7)
		end
		b.plate(V(2.8, 5, -3.4), V(15.2, 5, 7.6), V(15.2, 5, 10.8), V(2.8, 5, 12.2), 0.34, nil, true)
		b.plate(V(1.2, 5, -10.5), V(3, 5, -2.4), V(3, 5, 1), V(1.2, 5, 1), 0.3, nil, true)
		b.plate(V(2.4, 4.9, 13.6), V(8, 4.9, 18.2), V(8, 4.9, 20.6), V(2.4, 4.9, 19.4), 0.28, nil, true)
		b.leg(0, 3.6, -11, 1.4)
		finish(b.model, "HaldenWasp", 20)
	end
end

-- { vehicle, x, y, z, yaw (0 faces -Z, 90 faces -X), colour, pad }
M.PLACES = {
	{ "BrandtSwift", -1520, 0.6, 830, 90, "#f4f5f7" },
	{ "BrandtSwift", -1520, 0.6, 892, 90, "#ffd45e" },
	{ "ValmontAzur", -1520, 0.6, 962, 90, "#f4f6fa" },
	{ "HaldenHeron", -1560, 1.2, 1010, 90, "#e0463e" },
	{ "HaldenHeron", 5624, 14, 1744, 0, "#f2c23c", true },
	{ "HaldenHeron", 872, 8, -3584, 0, "#3f8fd6", true },
}
M.ARMY = {
	{ "HaldenWarden", -3751, 10, 1672, 90, "#77815a" },
	{ "HaldenWarden", -3841, 10, 1672, 90, "#77815a" },
	{ "HaldenWasp", -3961, 9, 2100, 0, "#8d97a3" },
	{ "HaldenWasp", -3961, 9, 1660, 180, "#6f7a86" },
}

local function ground(x, y, z)
	local params = RaycastParams.new()
	params.RespectCanCollide = true
	local hit = Workspace:Raycast(V(x, y + 12, z), V(0, -40, 0), params)
	return if hit then hit.Position.Y else y
end

function M.place()
	local map = Workspace.Map
	local old = map:FindFirstChild("Aircraft")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Aircraft"
	local out = {}
	for tag, list in { ParkedAircraft = M.PLACES, ArmyVehicle = M.ARMY } do
		for _, p in list do
			local y = ground(p[2], p[3], p[4])
			local at = CF(p[2], y, p[4]) * ANG(0, math.rad(p[5]), 0)
			if p[7] then
				local pad = Instance.new("Part")
				pad.Shape = Enum.PartType.Cylinder
				dress(pad, "Pad", V(0.5, 44, 44), at * CF(0, 0.05, 0) * ANG(0, 0, math.pi / 2), hex("#7d828a"), folder)
				pad.CanCollide, pad.CanQuery, pad.Material = true, true, Enum.Material.Concrete
				for _, s in { { -4, 0, 2, 16 }, { 4, 0, 2, 16 }, { 0, 0, 6.2, 2 } } do
					local line = dress(Instance.new("Part"), "PadLine", V(s[3], 0.06, s[4]), at * CF(s[1], 0.32, s[2]), hex("#f2f3f5"), folder)
					line.CastShadow = false
				end
				at *= CF(0, 0.3, 0)
			end
			local mark = dress(Instance.new("Part"), tag, V(4, 1, 4), at * CF(0, 0.2, 0), Color3.new(1, 1, 1), folder)
			mark.Transparency, mark.CastShadow = 1, false
			mark:SetAttribute("Vehicle", p[1])
			if p[6] then
				mark:SetAttribute("Color", hex(p[6]))
			end
			CollectionService:AddTag(mark, tag)
			table.insert(out, `{p[1]} at {mark.Position}`)
		end
	end
	folder.Parent = map
	return table.concat(out, "\n")
end

-- The planes that only stood there make way for the ones that fly; one is kept as the kit.
function M.clear()
	local rooms = Workspace.Map.HeistSites.PelicanFieldDecor.Rooms
	for i = 1, 4 do
		local plane = rooms:FindFirstChild("AF_Light" .. i)
		if plane then
			if i == 1 and ServerStorage.Kit:FindFirstChild("AF_Light1") == nil then
				plane:Clone().Parent = ServerStorage.Kit
			end
			for _, p in rooms:GetChildren() do
				if p:IsA("BasePart") and p.Name == "Block" and (p.Position - plane:GetPivot().Position).Magnitude < 22 then
					p:Destroy()
				end
			end
			plane:Destroy()
		end
	end
end

function M.build()
	M.clear()
	M.bodies()
	return M.place()
end
return M
