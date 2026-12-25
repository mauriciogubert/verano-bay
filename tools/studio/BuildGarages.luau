-- Studio tool: a garage to drive into at every Torque Bros (NB_AutoShop), inside the building, behind its middle bay:
-- walls, a roof and a shutter that opens by itself. The part "Bay" inside (tag "ModShop") is where the mechanic works
-- (ModShopService). Run after BuildDistricts and BuildTraffic; safe to run again.
--   require(game.ServerStorage.Tools.BuildGarages:Clone()).kit()   once after Kit_Hoods.NB_AutoShop changed: publishes
--     the shop's trim (one mesh) as Kit.NB_AutoShopOpen
--   require(game.ServerStorage.Tools.BuildGarages:Clone()).build()
--   .plan() says what it would do and changes nothing.
-- The shop's meshes are shells that a car cannot drive into, so they are only drawn: a Model Solid of plain unseen
-- parts in every shop is what stops people, cars and bullets.
-- Parked cars and small props in the way of the driveway are set aside (the summary names them); trees, lamps and the
-- like never are.
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V, CF = Vector3.new, CFrame.new
local Build = {}

-- In the shop's own space: the front of the lot is z = -35, the front wall -12; the bay is 14.8 wide around x = -13 and
-- open from the slab at 0.4 up to 13.4. The gables start at 16, so the garage fits under them.
local BAY_X, FRONT, FLOOR = -13, -11.9, 0.46
local DRIVE = 44 -- the way from the bay to the lane
local ROOM = {
	wide = 23,
	high = 12.4,
	deep = 32,
	wall = 0.6,
	door = { 13, 9.4 },
	foot = false,
	tag = "ModShop",
	label = "Torque Bros",
	shutter = "#8d9299",
	body = "#4a4e55",
	trim = "#ffb040",
	sign = { "DRIVE IN", "#ffb040", 11 },
	dress = true,
}

-- What is solid of the building, x0, x1, y0, y1, z0, z1. The room brings its own walls, floor and front.
local SOLID = {
	{ -45, 45, -3.6, 0.4, -35, 35 }, -- the slab
	{ -43.4, -20.4, 0.4, 16, -13, -12 }, -- the front, around the bay
	{ -5.6, 17, 0.4, 16, -13, -12 },
	{ -20.4, -5.6, 13.4, 16, -13, -12 },
	{ 17, 43.4, 0.4, 14.6, -13, -12 },
	{ -43.4, -43, 0.4, 16, -12, 33 }, -- the sides and the back
	{ 43, 43.4, 0.4, 15.7, -12, 33 },
	{ -43.4, 17, 0.4, 16, 33, 33.6 },
	{ 17, 43.4, 0.4, 15.7, 33, 33.6 },
	{ 17, 43, 12.4, 13.4, -12, 33 }, -- the office's roof and the tyre on it
	{ 24.6, 35.4, 15.3, 25.9, -0.9, 2.1 },
	{ -42.5, -37.5, 0.4, 3.8, -19.5, -14.9 }, -- drums and tyres
	{ 7.8, 14.4, 0.4, 3.7, -19, -14.8 },
	{ 37.4, 40.6, 0.4, 3.7, -18.6, -15.4 },
	{ -42.8, -42, 0.4, 3.4, -21.1, -20.1 }, -- bollards
	{ -23.4, -22.6, 0.4, 3.4, -21.1, -20.1 },
	{ -3.4, -2.6, 0.4, 3.4, -21.1, -20.1 },
}
local GABLES = { -33, -13, 7 } -- a pitched roof over each bay: 10 to each side, from 16 up to 22

local function unseen(solid, size, cf)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = "Wall", size, cf
	p.Anchored, p.CanTouch, p.CastShadow, p.Transparency = true, false, false, 1
	p.Material = Enum.Material.Concrete
	p.Parent = solid
end

local function solidify(shop, at)
	local old = shop:FindFirstChild("Solid")
	if old then
		old:Destroy()
	end
	local solid = Instance.new("Model")
	solid.Name = "Solid"
	for _, b in SOLID do
		local middle = V(b[1] + b[2], b[3] + b[4], b[5] + b[6]) / 2
		unseen(solid, V(b[2] - b[1], b[4] - b[3], b[6] - b[5]), at * CF(middle))
	end
	local slope, long = math.atan2(6, 10), math.sqrt(136)
	for _, x in GABLES do
		for _, s in { -1, 1 } do
			local cf = at * CF(x + s * 5, 19, 10) * CFrame.Angles(0, 0, -s * slope) * CF(0, 0.5, 0)
			unseen(solid, V(long, 1, 49.2), cf)
		end
		for _, z in { -12.4, 33.3 } do -- the gable walls, near enough
			unseen(solid, V(10, 3, 0.6), at * CF(x, 17.5, z))
		end
	end
	solid.Parent = shop
	for _, name in { "trim", "paint" } do
		local mesh = shop:FindFirstChild(name)
		mesh.CanCollide, mesh.CanQuery = false, false
	end
end

-- The trim with the open bay, where it is still the old one: same place, same look.
local function reshell(shop, open)
	local old = shop.trim
	if old.MeshId == open.MeshId then
		return false
	end
	local copy = open:Clone()
	copy.Name, copy.Size, copy.CFrame = "trim", old.Size, old.CFrame
	copy.Material, copy.MaterialVariant, copy.Color = old.Material, old.MaterialVariant, old.Color
	copy.CastShadow = old.CastShadow
	copy.Parent = shop
	old:Destroy()
	return true
end

-- Between the lot and the sidewalk there is often a strip of bare ground, a stud or more lower: a plate over it.
local function bridge(kit, room, at)
	local rays = RaycastParams.new()
	rays.FilterDescendantsInstances = { room }
	local from, y0
	for z = -20, -DRIVE, -0.25 do
		local hit = Workspace:Raycast(at * V(0, 3, z), at.UpVector * -12, rays)
		if hit == nil then
			return false
		end
		local y = at:PointToObjectSpace(hit.Position).Y
		if hit.Instance ~= Workspace.Terrain then
			if from and from - z > 9 then
				return false
			elseif from then
				local a, b = at * V(0, y0 - 0.02, from + 0.5), at * V(0, y - 0.02, z - 0.5)
				local cf = CFrame.lookAt((a + b) / 2, b) * CF(0, -0.25, 0)
				kit.part(room.Floor, "Driveway", V(18, 0.5, (a - b).Magnitude), cf, "#8d8a84", Enum.Material.Concrete)
				return true
			end
			y0 = y
		elseif from == nil then
			from = z
		end
	end
	return false
end

function Build.kit()
	local Tools = ServerStorage.Tools
	local K = require(Tools.Kit_Hoods:Clone()).build("NB_AutoShop", require(Tools.MeshKit:Clone()))
	K.name, K.order, K.signs = "NB_AutoShopOpen", { "trim" }, {}
	K:finish()
	return "Kit.NB_AutoShopOpen published"
end

local function run(kit, dry)
	local map = Workspace:FindFirstChild("Map")
	local spare = ServerStorage.Kit:FindFirstChild("NB_AutoShopOpen")
	local open = spare and spare:FindFirstChild("trim")
	if open == nil and not dry then
		return "no Kit.NB_AutoShopOpen: run kit() first"
	end
	local old = map:FindFirstChild("ModShops")
	if old and not dry then
		old:Destroy()
		old = nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "ModShops"
	local shown, removed, blocked = {}, {}, {}
	local count, shells, bridges = 0, 0, 0
	for _, shop in map:GetDescendants() do
		if shop.Name ~= "NB_AutoShop" or not shop:IsA("Model") then
			continue
		end
		count += 1
		local skip = { shop, Workspace.Terrain }
		if old then
			table.insert(skip, old)
		end
		local at = shop:GetPivot() * CF(BAY_X, FLOOR, FRONT)
		local where = `{math.round(at.X)},{math.round(at.Z)}`
		local way = at * CF(0, 4.6, -DRIVE / 2)
		local middle = kit.standing(way, V(7.6, 6.8, DRIVE - 1), skip) -- as wide as a car
		for thing in kit.standing(way, V(12.6, 6.8, DRIVE - 1), skip) do
			if kit.kindOf(thing) ~= "fixed" then
				table.insert(removed, `{thing.Name} at {where}`)
				if not dry then
					kit.setAside(thing)
				end
			elseif middle[thing] then -- at the edge, a car gets past it
				local z = at:PointToObjectSpace(thing:GetPivot().Position).Z
				table.insert(blocked, `{thing.Name} at {where}, {math.round(-z)} out`)
			end
		end
		if dry then
			continue
		end
		if reshell(shop, open) then
			shells += 1
		end
		solidify(shop, shop:GetPivot())
		local room = kit.room(folder, "Garage", at, ROOM)
		if bridge(kit, room, at) then
			bridges += 1
		end
		-- One symbol on the map for garages close together.
		local lonely = true
		for _, pos in shown do
			if (pos - at.Position).Magnitude < 450 then
				lonely = false
				break
			end
		end
		if lonely then
			table.insert(shown, at.Position)
			room.Bay:SetAttribute("Blip", true)
		end
	end
	folder.Parent = if dry then nil else map
	local still = if #blocked > 0 then table.concat(blocked, "; ") else "nothing"
	return `{count} mod garages, {shells} shops opened, {bridges} driveways bridged; {if dry then "would remove" else "removed"} {#removed}: `
		.. `{table.concat(removed, ", ")}; still in a driveway: {still}`
end

function Build.build()
	return run(require(ServerStorage.Tools.GarageKit:Clone()), false)
end

function Build.plan(kit)
	return run(kit or require(ServerStorage.Tools.GarageKit:Clone()), true)
end

return Build
