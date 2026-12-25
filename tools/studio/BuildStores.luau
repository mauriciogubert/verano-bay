-- Studio tool: gun stores, clothing stores, barbershops and safehouses you can walk into, all over the city.
--   require(game.ServerStorage.Tools.BuildStores:Clone()).build()       run after BuildDistricts and BuildPolice; safe to run again
-- (then run BuildSafeDoors: a rebuilt safehouse has no doors)
-- Buildings come from Kit_Stores (ServerStorage.Kit.SV_*); real guns and armor hang inside them.
-- Tags it leaves for the game: ShopCounter / Barber / ClothesCounter (counters), Armory, Closet, ClerkSpot,
-- StoreFront (map blip: Kind, Label), SafehouseZone, SafehouseBed (attribute Safehouse), ContractBoard.
-- A marker's ObjectValue "Subject" names the mesh that glows when a player walks up.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V, CF, ANG = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local Kit = ServerStorage.Kit
local F = 0.5
local M = {}

local LOT = { NB_Diner = { 70, 50 }, NB_Burger = { 70, 60 }, NB_Laundry = { 56, 54 }, NB_Clinic = { 90, 70 }, HS_K = { 60, 120 }, HS_L = { 60, 120 }, GunShop = { 70, 54 }, EastsideSafehouse = { 66, 58 }, HarborSafehouse = { 66, 58 } }

-- kind, name, x, z, what stood there before
M.SITES = {
	{ "gun", "Eastside", 2269.4, 194.3, "GunShop" },
	{ "gun", "Uptown", -973, 1917, "NB_Diner" },
	{ "gun", "North Loop", 263, 2181, "NB_Diner" },
	{ "gun", "Old Town", 3564, 367, "NB_Diner" },
	{ "gun", "Southport", -1077, -2198, "NB_Diner" },
	{ "gun", "Palmera", 5218, -2056, "NB_Diner" },
	{ "gun", "Downtown", 1251, -576, "NB_Diner" },
	{ "gun", "Harborside", -1827, -333, "NB_Diner" },
	{ "gun", "Baywood", 1620, -2091, "NB_Diner" },
	{ "gun", "Sunfield", 4346, 742, "NB_Diner" },
	{ "gun", "South Coast", -379, -3353, "NB_Diner" },
	{ "gun", "Valley Road", -2424, 1254, "NB_Diner" },
	{ "clothes", "Eastside", 2890, -656, "NB_Burger" },
	{ "clothes", "Old Town", 3540, 301, "NB_Burger" },
	{ "clothes", "Southport", -1405, -1603, "NB_Burger" },
	{ "clothes", "Palmera", 5009, -2238, "NB_Burger" },
	{ "clothes", "Baywood", 1297, -1917, "NB_Burger" },
	{ "clothes", "Eastvale", 4074, -129, "NB_Burger" },
	{ "clothes", "Uptown", -133, 1779, "NB_Diner" },
	{ "clothes", "Midtown", -108, -1510, "NB_Diner" },
	{ "clothes", "Riverside", 1927, 246, "NB_Diner" },
	{ "clothes", "Westbrook", -1997, 639, "NB_Diner" },
	{ "barber", "Uptown", 1062, 1651, "NB_Laundry" },
	{ "barber", "Uptown West", -666, 1651, "NB_Laundry" },
	{ "barber", "Eastside", 2551, -545, "NB_Laundry" },
	{ "barber", "Old Town", 3239, 76, "NB_Laundry" },
	{ "barber", "Southport", -1653, -2025, "NB_Laundry" },
	{ "barber", "Palmera", 6148, -2124, "NB_Diner" },
	{ "barber", "Midtown", 846, -1605, "NB_Diner" },
	{ "barber", "Sunfield", 4458, 696, "NB_Diner" },
	{ "safehouse", "Eastside", 3065.5, 360.2, "EastsideSafehouse" },
	{ "safehouse", "Docks", -2970.5, -695.3, "HarborSafehouse" },
	{ "safehouse", "Uptown", 1030, 1261, "NB_Clinic" },
	{ "safehouse", "Harborside", -1261, -1022, "NB_Clinic" },
	{ "safehouse", "Westbrook", -1865, 803, "NB_Clinic" },
	{ "safehouse", "Midtown", 572, -1491, "NB_Clinic" },
	{ "safehouse", "Baywood", 2191, -1522, "NB_Clinic" },
	{ "safehouse", "Old Town", 3207, 687, "NB_Clinic" },
	{ "safehouse", "North Loop", -1261, 2156, "NB_Clinic" },
	{ "safehouse", "Eastvale", 4854, -748, "NB_Clinic" },
	{ "safehouse", "Southport", -758, -2028, "NB_Laundry" },
	{ "safehouse", "Palmera", 6308, -1789, "NB_Diner" },
	{ "safehouse", "South Coast", -252, -3355, "NB_Diner" },
	{ "safehouse", "Sunfield", 4498, 1867, "HS_K" },
}

local function part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color = name, size, cf, color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch = true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function marker(parent, tag, cf, attrs, size, subject)
	local p = part(parent, tag, size or V(4, 1, 4), cf, Color3.new(1, 1, 1))
	p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 1, false, false, false
	for k, v in attrs or {} do
		p:SetAttribute(k, v)
	end
	if subject then
		local o = Instance.new("ObjectValue")
		o.Name, o.Value, o.Parent = "Subject", subject, p
	end
	CollectionService:AddTag(p, tag)
	return p
end
local function ghostly(model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
		elseif d:IsA("JointInstance") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end
end
local function light(parent, at, x, y, z, range, brightness, color)
	local p = part(parent, "Lamp", V(0.4, 0.4, 0.4), at * CF(x, y, z), Color3.new(1, 1, 1))
	p.Transparency, p.CanCollide, p.CanQuery, p.CastShadow = 1, false, false, false
	local l = Instance.new("PointLight")
	l.Range, l.Brightness, l.Color, l.Shadows, l.Parent = range, brightness * 0.64, color, false, p
end
local function kit(parent, name, cf)
	local m = Kit[name]:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("SurfaceGui") then
			local b = d.Parent
			d.MaxDistance = math.clamp(math.max(b.Size.X, b.Size.Y, b.Size.Z) * 22, 90, 700)
		elseif d:IsA("BasePart") and d.Name == "clear" then
			d.Material, d.Transparency, d.CastShadow = Enum.Material.Glass, 0.72, false
		elseif d:IsA("BasePart") and d.Name == "mirror" then
			d.Material, d.Reflectance = Enum.Material.Glass, 0.35
		end
	end
	m:PivotTo(cf)
	m.Parent = parent
	return m
end

local KEEP = { Streets = true, Intersections = true, RoadGraph = true, WalkGraph = true, StopSigns = true, Garages = true, Police = true, Landmarks = true, HeistSites = true, Sites = true, Robberies = true, Stores = true }
local function clear(cf, w, d)
	for _, area in Workspace.Map:GetChildren() do
		if KEEP[area.Name] then
			continue
		end
		for _, group in area:GetChildren() do
			for _, m in if group:IsA("Folder") then group:GetChildren() else {} do
				local at = if m:IsA("Model") then m:GetPivot().Position elseif m:IsA("BasePart") then m.Position else nil
				if at then
					local r = cf:PointToObjectSpace(at)
					if math.abs(r.X) < w / 2 and math.abs(r.Z) < d / 2 then
						m:Destroy()
					end
				end
			end
		end
	end
end

-- Guns -----------------------------------------------------------------------------------------------------------
local function gun(parent, id, cf, scale)
	local src = ReplicatedStorage.Assets.Weapons:FindFirstChild(id)
	if src == nil then
		return
	end
	local g = src:Clone()
	ghostly(g)
	if scale then
		g:ScaleTo(scale)
	end
	local box = g:GetBoundingBox()
	-- the middle of the gun lands on cf
	g:PivotTo(cf * box:ToObjectSpace(g:GetPivot()))
	g.Parent = parent
end
local LONG = { "AWP", "BAR50", "SR1", "MOS", "DMR", "M60", "M249", "M16", "SCAR", "M4", "G36", "GAL", "K7", "AUG", "FAM", "MINI", "TOM", "MX", "VEC", "MP7", "UZI", "P90", "SPAS", "BEN", "AA12", "R12", "DB", "RPG" }
local SHORT = { "P9", "M19", "G18", "FN57", "BR9", "DE50", "RV6", "SNUB", "STUN", "UZI" }

local PLASTER = Color3.fromRGB(150, 153, 160)
local LIMBS = { Head = { 0, 1.5 }, Torso = { 0, 0 }, ["Left Arm"] = { -1.5, 0 }, ["Right Arm"] = { 1.5, 0 }, ["Left Leg"] = { -0.5, -2 }, ["Right Leg"] = { 0.5, -2 } }
local GROUP = { Head = "head", Torso = "torso", ["Left Arm"] = "arms", ["Right Arm"] = "arms", ["Left Leg"] = "legs", ["Right Leg"] = "legs" }
local function dummy(parent, cf, wear)
	local m = Instance.new("Model")
	m.Name = "Dummy"
	for name, at in LIMBS do
		local size = if name == "Head" then V(1.2, 1.2, 1.2) elseif name == "Torso" then V(2, 2, 1) else V(1, 2, 1)
		local limb = part(m, name, size, cf * CF(at[1], at[2], 0), PLASTER)
		limb.CanCollide = name == "Torso"
		if name == "Head" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType, mesh.Scale, mesh.Parent = Enum.MeshType.Head, V(1.04, 1.04, 1.04), limb
			limb.Size = V(2, 1, 1)
			mesh.Scale = V(1.25, 1.25, 1.25)
		end
		for _, id in wear do
			local piece = ReplicatedStorage.Assets.Gear:FindFirstChild(id)
			local group = piece and piece:FindFirstChild(GROUP[name])
			for _, p in if group then group:GetChildren() else {} do
				if p:IsA("BasePart") then
					local c = p:Clone()
					c.Anchored, c.CanCollide, c.CanTouch, c.CanQuery, c.CastShadow = true, false, false, false, false
					c.CFrame = limb.CFrame * group.WorldPivot:ToObjectSpace(p.CFrame)
					c.Parent = m
				end
			end
		end
	end
	m.Parent = parent
end

local WARM, SOFT = Color3.fromRGB(255, 214, 160), Color3.fromRGB(255, 243, 222)
local FIT = {}
function FIT.gun(f, b, at, name)
	local back = 22 - 1.25
	-- wall of long guns, muzzles to the left
	local stock = Instance.new("Model")
	stock.Name = "Stock"
	local flat = ANG(0, rad(90), 0)
	for i, id in LONG do
		local row, col = math.floor((i - 1) / 7), (i - 1) % 7
		gun(stock, id, at * CF(-18.4 + col * 5.8, 12.6 - row * 2.3, back - 0.62) * flat, 1.35)
	end
	for i, id in SHORT do
		gun(stock, id, at * CF(-17.4 + (i - 1) * 3.4, F + 1.85, 11.2) * ANG(0, rad(90), rad(90)), 1.25)
	end
	-- the rack on the left wall
	for i, id in { "M4", "SCAR", "M16", "GAL", "R12", "BEN" } do
		gun(stock, id, at * CF(-31 + 2.5, F + 3.1, -1.8 + i * 2.1) * ANG(rad(90), 0, 0) * ANG(0, 0, rad(90)), 1.3)
	end
	stock.Parent = f
	for i, w in { { "vest2", "helmet6", "arms2", "legs2", "shoes2" }, { "vest9", "helmet2", "arms1", "legs1", "gloves2" }, { "vest7", "helmet8", "legs3", "shoes3", "gloves3" }, { "vest5", "mask3", "gloves1", "shoes1" } } do
		dummy(f, at * CF(27, F + 0.9 + 3, -11.4 + (i - 1) * 4.5) * ANG(0, rad(90), 0), w)
	end
	marker(f, "ShopCounter", at * CF(-1, 3.4, 10.2), { Shop = "GunShop" }, V(4, 1, 2), b.counter)
	marker(f, "Armory", at * CF(-24.9, 4, back - 3), {}, V(6, 4, 1), b.armory)
	marker(f, "Closet", at * CF(26.4, 4, back - 4.4), {}, V(3, 4, 1), b.closet)
	marker(f, "ClerkSpot", at * CF(2, F, 15.4), { Shop = "Gun Store" }, V(2, 0.4, 2))
	marker(f, "ClerkSpot", at * CF(-9, F, 15.4), { Shop = "Gun Store" }, V(2, 0.4, 2))
	for _, p in { { -18, -8 }, { 18, -8 }, { -14, 9 }, { 14, 9 } } do
		light(f, at, p[1], 12, p[2], 30, 1.1, WARM)
	end
	light(f, at, 0, 10, -26, 26, 1.2, Color3.fromRGB(255, 176, 74))
	marker(f, "StoreFront", at * CF(0, 6, -20), { Kind = "gunshop", Label = `Bullet Barn, {name}` }, V(4, 4, 4))
end
function FIT.clothes(f, b, at, name)
	local back = 22 - 1.25
	marker(f, "ClothesCounter", at * CF(0, 3.6, 11), {}, V(4, 1, 2), b.counter)
	for _, x in { -15.5, 22.4 } do
		marker(f, "Closet", at * CF(x, 4, back - 4.4), {}, V(3, 4, 1), b.closet)
	end
	marker(f, "ClerkSpot", at * CF(0, F, 15.6), { Shop = "Clothing Store" }, V(2, 0.4, 2))
	for _, p in { { -19, -8 }, { 19, -8 }, { -17, 9 }, { 17, 9 }, { 0, 2 } } do
		light(f, at, p[1], 12.5, p[2], 30, 1, SOFT)
	end
	marker(f, "StoreFront", at * CF(0, 6, -20), { Kind = "clothes", Label = `Threadline, {name}` }, V(4, 4, 4))
end
function FIT.barber(f, b, at, name)
	local back = 20 - 1.25
	for i = 0, 2 do
		marker(f, "Barber", at * CF(24 - 8.6, 3.4, -10 + i * 9), {}, V(2, 1, 2), b[`chair{i + 1}`])
	end
	marker(f, "Closet", at * CF(15.6, 4, back - 4.4), {}, V(3, 4, 1), b.closet)
	marker(f, "ClerkSpot", at * CF(11.4, F, -3.4) * ANG(0, rad(-60), 0), { Shop = "Barber" }, V(2, 0.4, 2))
	marker(f, "ClerkSpot", at * CF(-12.6, F, 13.4), { Shop = "Barber" }, V(2, 0.4, 2))
	for _, p in { { -12, -6 }, { 12, -6 }, { 0, 9 } } do
		light(f, at, p[1], 12, p[2], 30, 1, SOFT)
	end
	marker(f, "StoreFront", at * CF(0, 6, -18), { Kind = "barber", Label = `Cut Above, {name}` }, V(4, 4, 4))
end
function FIT.safehouse(f, b, at, name)
	local back = 21 - 1.25
	marker(f, "Armory", at * CF(14, 4, back - 3), {}, V(6, 4, 1), b.armory)
	marker(f, "Closet", at * CF(20, 4, 3.6), {}, V(1, 4, 5), b.closet)
	marker(f, "SafehouseBed", at * CF(16, 2.6, -9), { Safehouse = name }, V(4, 1, 4), b.bed)
	marker(f, "ContractBoard", at * CF(-4, 7, back - 0.8), {}, V(6, 4, 0.5), b.board)
	CollectionService:AddTag(marker(f, "SafehouseZone", at * CF(0, 7.5, 0), { Safehouse = name }, V(48, 15, 40)), "Hideout")
	local stock = Instance.new("Model")
	stock.Name = "Stock"
	for i, id in { "M4", "AWP", "UZI" } do
		gun(stock, id, at * CF(5.4, F + 5.9 + i * 1.5, back - 0.5) * ANG(0, rad(90), 0), 1.2)
	end
	gun(stock, "P9", at * CF(-4.6, F + 3.1, 6.3) * ANG(0, 0.6, rad(90)), 1.2)
	stock.Parent = f
	for _, p in { { -13, -5 }, { 14, -7 }, { -2, 6 }, { 15, 10 } } do
		light(f, at, p[1], 11, p[2], 26, 0.9, WARM)
	end
	light(f, at, 0, 9.5, -25, 16, 1, Color3.fromRGB(70, 224, 138))
end
local BUILDING = { gun = { "SV_GunStore", 44 }, clothes = { "SV_Clothes", 44 }, barber = { "SV_Barber", 40 }, safehouse = { "SV_Safehouse", 42 } }

function M.build(from, to)
	local root = Workspace.Map:FindFirstChild("Stores")
	if root == nil then
		root = Instance.new("Folder")
		root.Name = "Stores"
		root.Parent = Workspace.Map
	end
	local report = {}
	for i = from or 1, to or #M.SITES do
		local kind, name, x, z, was = table.unpack(M.SITES[i])
		local id = `{kind}_{name}`
		local cf
		local old = root:FindFirstChild(id)
		if old then
			cf = old:GetAttribute("Lot")
			old:Destroy()
		end
		for _, area in Workspace.Map:GetChildren() do
			local blocks = area:FindFirstChild("Blocks")
			for _, b in if blocks then blocks:GetChildren() else {} do
				if b.Name == was and (b:GetPivot().Position * V(1, 0, 1) - V(x, 0, z)).Magnitude < 3 then
					local _, yaw = b:GetPivot():ToOrientation()
					local p = b:GetPivot().Position
					cf = CF(p.X, if area.Name == "Landmarks" then 0.61 else p.Y, p.Z) * ANG(0, yaw, 0)
					b:Destroy()
				end
			end
		end
		if cf == nil then
			table.insert(report, `MISSING {id}`)
			continue
		end
		local lw, ld = LOT[was][1], LOT[was][2]
		clear(cf, lw - 6, ld - 6)
		local f = Instance.new("Model")
		f.Name = id
		f:SetAttribute("Lot", cf)
		local model, depth = table.unpack(BUILDING[kind])
		part(f, "Lot", V(lw, 0.4, ld), cf * CF(0, -0.15, 0), Color3.fromRGB(150, 154, 163), Enum.Material.Concrete)
		local at = cf * CF(0, 0, -ld / 2 + depth / 2 + math.min(7, (ld - depth) / 2))
		local b = kit(f, model, at)
		local layers = {}
		for _, c in b:GetChildren() do
			layers[c.Name] = c
		end
		FIT[kind](f, layers, at, name)
		-- green round the bigger lots
		if lw > 80 or ld > 90 then
			for _, side in { -1, 1 } do
				for k = -1, 1 do
					if lw > 80 then
						kit(f, if k == 0 then "TR_Bush_A" else "TR_Birch", cf * CF(side * (lw / 2 - 6), 0, k * ld / 3))
					elseif k > -1 then
						kit(f, "TR_Birch", cf * CF(side * (lw / 2 - 8), 0, ld / 2 - 12 - k * 20))
					end
				end
			end
		end
		f.WorldPivot = at
		f.Parent = root
		table.insert(report, `{id} y{math.round(cf.Y * 100) / 100}`)
		task.wait()
	end
	return table.concat(report, "\n")
end
return M
