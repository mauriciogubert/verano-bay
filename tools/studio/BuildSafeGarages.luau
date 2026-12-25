-- Studio tool: two garages next to a safehouse. Silver shutter: park here, and a stolen car can be claimed (tag
-- "SilverGarage", PriceTagService). Gold shutter with a big lit dollar sign: whatever drives in is sold (tag
-- "GoldGarage", CarBuyerService). Run after BuildStores and BuildTraffic; safe to run again.
--   require(game.ServerStorage.Tools.BuildSafeGarages:Clone()).build()
--   .plan() says what it would do and changes nothing.
-- Leaves Workspace.Map.SafeGarages. The house itself belongs to BuildStores and BuildSafeDoors. The places were
-- measured one by one: only houses with room on the street side are in SITES. Parked cars and small props in the driveway
-- are removed (the summary names them); trees, signals and the like never are.
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local V, CF = Vector3.new, CFrame.new
local Build = {}

local WALL = 0.45
local INSIDE = 14.8
local HIGH = 11

-- x, z: the middle of the two shutters in the lot's own space (its street side is -Z); floor: over the lot. apron: how
-- far the slab runs out at floor height, then `lip` studs down (or up) to `to`. clear: how far ahead the driveway
-- is swept.
-- yard: a neighbour whose mesh spans its whole plot; what it really has standing there was measured.
local SITES = {
	{
		name = "Eastside",
		x = -45.5,
		z = 5,
		deep = 40,
		floor = 0.1,
		apron = 5,
		lip = 1,
		to = 0.02,
		clear = 34,
		lane = 23,
	},
	{
		name = "Docks",
		x = -51.5,
		z = -36,
		deep = 40,
		floor = 0.1,
		apron = 5,
		lip = 1,
		to = 0.02,
		clear = 46,
		lane = 22,
	},
	{
		name = "South Coast",
		x = 51,
		z = -24,
		deep = 40,
		floor = 0.3,
		apron = 5,
		lip = 3.5,
		to = 0.16,
		clear = 9,
		lane = 27,
	},
	{
		name = "Eastvale",
		x = -63,
		z = -27,
		deep = 22,
		floor = 0.5,
		apron = 7.5,
		lip = 1,
		to = 0.42,
		clear = 24,
		lane = 27,
	},
	{
		name = "Sunfield",
		x = -47.3,
		z = -56,
		deep = 39.5,
		floor = 0.5,
		apron = 7.5,
		lip = 1,
		to = 0.42,
		clear = 24,
		lane = 27,
		yard = "HS_D",
	},
	{
		name = "North Loop",
		x = 72,
		z = -26,
		deep = 40,
		floor = 0.3,
		apron = 18,
		lip = 5.6,
		to = -0.06,
		clear = 24,
		lane = 22,
	},
}

local function look(gold)
	return {
		wide = INSIDE + 2 * WALL,
		high = HIGH,
		wall = WALL,
		door = { 13, 9.4 },
		foot = true,
		tag = if gold then "GoldGarage" else "SilverGarage",
		shutter = if gold then "#d9a520" else "#c3c8cf",
		body = if gold then "#3b3424" else "#474c54",
		trim = if gold then "#ffcf3a" else "#e4ecf5",
		sign = if gold then nil else { "PARKING", "#e4ecf5" },
		board = if gold then "$" else nil,
	}
end

local function apron(kit, parent, at, site, wide)
	local concrete = Enum.Material.Concrete
	kit.part(parent, "Drive", V(wide, 3, site.apron), at * CF(0, -1.5, -site.apron / 2), "#74777c", concrete)
	local rise = site.to - site.floor
	local long = math.sqrt(site.lip ^ 2 + rise ^ 2)
	local edge = at * CF(0, 0, -site.apron) * CFrame.Angles(math.atan2(rise, site.lip), 0, 0)
	kit.part(parent, "Lip", V(wide, 1.4, long), edge * CF(0, -0.7, -long / 2), "#74777c", concrete)
end

local function run(kit, dry)
	local map = Workspace:FindFirstChild("Map")
	local old = map:FindFirstChild("SafeGarages")
	if old and not dry then
		old:Destroy()
		old = nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "SafeGarages"
	local built, removed, trouble = {}, {}, {}
	local shift = (INSIDE + WALL) / 2 -- the two share the wall between them
	local wide = 2 * INSIDE + 3 * WALL
	for _, site in SITES do
		local house = map.Stores:FindFirstChild("safehouse_" .. site.name)
		local lot = house and house:GetAttribute("Lot")
		if lot == nil then
			table.insert(trouble, `{site.name}: no safehouse`)
			continue
		end
		local at = lot * CF(site.x, site.floor, site.z)
		local skip = { Workspace.Terrain }
		if old then
			table.insert(skip, old)
		end
		-- Where the walls go: nothing may stand there, or this place is left alone.
		local taken = {}
		for thing in kit.standing(at * CF(0, 8, site.deep / 2), V(wide, 14, site.deep), skip, site.yard) do
			table.insert(taken, thing.Name)
		end
		if #taken > 0 then
			table.insert(trouble, `{site.name}: {table.concat(taken, ", ")} in the way`)
			continue
		end
		for thing in kit.standing(at * CF(0, 4.6, -site.clear / 2), V(site.lane, 7, site.clear), skip, site.yard) do
			if kit.kindOf(thing) == "fixed" then
				table.insert(trouble, `{site.name}: {thing.Name} stands before it`)
			else
				table.insert(removed, `{thing.Name} at {site.name}`)
				if not dry then
					kit.setAside(thing)
				end
			end
		end
		for _, thing in kit.plants(at * CF(0, 6, site.deep / 2), V(wide + 5, 30, site.deep + 5)) do
			table.insert(removed, `{thing.Name} at {site.name}`)
			if not dry then
				kit.setAside(thing)
			end
		end
		table.insert(built, site.name)
		if dry then
			continue
		end
		local pair = kit.group(folder, "garages_" .. site.name)
		for _, gold in { false, true } do
			local o = look(gold)
			o.deep = site.deep
			o.label = `{site.name} {if gold then "car buyer" else "garage"}`
			o.right = if gold then nil else false -- the gold one's left wall is between them
			local middle = at * CF(if gold then shift else -shift, 0, 0)
			kit.room(pair, if gold then "Gold" else "Silver", middle, o)
			if gold then
				-- And one on the ground, for whoever drives up.
				local spot = middle * CF(0, 0.02, -2.6)
				local mark = kit.thin(kit.part(pair, "Dollar", V(4.6, 0.06, 4.6), spot, "#74777c"))
				mark.Transparency = 1
				kit.text(mark, Enum.NormalId.Top, "$", "#ffcf3a", 1)
			end
		end
		apron(kit, pair, at, site, wide)
	end
	folder.Parent = if dry then nil else map
	return `safe garages at {table.concat(built, ", ")}; {if dry then "would remove" else "removed"} {#removed}: `
		.. `{table.concat(removed, ", ")}; notes: {if #trouble > 0 then table.concat(trouble, "; ") else "none"}`
end

function Build.build()
	return run(require(ServerStorage.Tools.GarageKit:Clone()), false)
end

function Build.plan(kit)
	return run(kit or require(ServerStorage.Tools.GarageKit:Clone()), true)
end

return Build
