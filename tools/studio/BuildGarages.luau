-- Studio tool: a garage to drive into at every Torque Bros (NB_AutoShop), on the forecourt against its wall: walls, a
-- roof and a shutter that opens by itself. The part "Bay" inside (tag "ModShop") is where the mechanic works
-- (ModShopService). Run after BuildDistricts and BuildTraffic; safe to run again.
--   require(game.ServerStorage.Tools.BuildGarages:Clone()).build()
--   .plan() says what it would do and changes nothing.
-- Two places fit the forecourt; it takes the one with the free driveway. Parked cars and small props in the way of that
-- driveway are removed (the summary names them); trees, lamps and the like never are.
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V, CF = Vector3.new, CFrame.new
local Build = {}

-- In the shop's own space: the front of the lot is z = -35, its building starts at -12.4 and the slab lies at 0.4.
local FRONT, DEEP, FLOOR = -35, 22.2, 0.46
local PLACES = { -13, -31.4 }
local ROOM = {
	wide = 16,
	high = 11.6,
	deep = DEEP,
	wall = 0.6,
	door = { 13, 9.4 },
	foot = false,
	tag = "ModShop",
	label = "Torque Bros",
	shutter = "#8d9299",
	body = "#4a4e55",
	trim = "#ffb040",
	sign = { "DRIVE IN", "#ffb040" },
}
local COST = { car = 1, prop = 3, edge = 6, fixed = 30 }

local function survey(kit, shop, x, skip)
	local at = shop:GetPivot() * CF(x, FLOOR, FRONT)
	local list, cost = {}, 0
	local middle = kit.standing(at * CF(0, 4.6, -11), V(7.6, 6.8, 21), skip) -- as wide as a car
	for thing in kit.standing(at * CF(0, 4.6, -11), V(12.6, 6.8, 21), skip) do
		local kind = kit.kindOf(thing)
		if kind == "fixed" and not middle[thing] then
			kind = "edge" -- a car gets past it
		end
		cost += COST[kind]
		table.insert(list, { thing = thing, kind = kind })
	end
	return { x = x, at = at, list = list, cost = cost }
end

local function run(kit, dry)
	local map = Workspace:FindFirstChild("Map")
	local old = map:FindFirstChild("ModShops")
	if old and not dry then
		old:Destroy()
		old = nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "ModShops"
	local shown, removed, blocked = {}, {}, {}
	local count, left = 0, 0
	for _, shop in map:GetDescendants() do
		if shop.Name ~= "NB_AutoShop" or not shop:IsA("Model") then
			continue
		end
		count += 1
		local skip = { shop, Workspace.Terrain }
		if old then
			table.insert(skip, old)
		end
		local best
		for _, x in PLACES do
			local s = survey(kit, shop, x, skip)
			if best == nil or s.cost < best.cost then
				best = s
			end
		end
		if best.x == PLACES[2] then
			left += 1
		end
		local where = `{math.round(best.at.X)},{math.round(best.at.Z)}`
		for _, item in best.list do
			if item.kind == "fixed" then
				table.insert(blocked, `{item.thing.Name} at {where}`)
			elseif item.kind ~= "edge" then
				table.insert(removed, `{item.thing.Name} at {where}`)
				if not dry then
					kit.setAside(item.thing)
				end
			end
		end
		if dry then
			continue
		end
		local room = kit.room(folder, "Garage", best.at, ROOM)
		-- One symbol on the map for garages close together.
		local lonely = true
		for _, pos in shown do
			if (pos - best.at.Position).Magnitude < 450 then
				lonely = false
				break
			end
		end
		if lonely then
			table.insert(shown, best.at.Position)
			room.Bay:SetAttribute("Blip", true)
		end
	end
	folder.Parent = if dry then nil else map
	local still = if #blocked > 0 then table.concat(blocked, ", ") else "nothing"
	return `{count} mod garages, {left} of them on the left; {if dry then "would remove" else "removed"} {#removed}: `
		.. `{table.concat(removed, ", ")}; still in a driveway: {still}`
end

function Build.build()
	return run(require(ServerStorage.Tools.GarageKit:Clone()), false)
end

function Build.plan(kit)
	return run(kit or require(ServerStorage.Tools.GarageKit:Clone()), true)
end

return Build
