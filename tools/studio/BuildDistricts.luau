-- Studio tool: fills the street plan with buildings, homes, farms, parks and trees from ServerStorage.Kit, so that no part
-- of the island is empty. Run after BuildStreets from the Edit command bar, then save the place:
--   require(game.ServerStorage.Tools.BuildDistricts).build()
-- Rebuilds only its own output: one folder per district under Map (names in DISTRICTS). Buildings sit in <district>.Blocks.
-- How it works: every road, heist site and landmark claims its ground first; blocks are filled from the street inwards;
-- streets without blocks get lots along both sides; what is left becomes parks, woods, rocks and beach.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Config = script.Parent:FindFirstChild("Config") or ReplicatedStorage.Shared.Config
local City = require(Config.City)
local Island = require(Config.Island)
local TrackPath = require(ReplicatedStorage.Shared.Logic.TrackPath)
local Kit = ServerStorage.Kit

local Build = {}

Build.DISTRICTS = { "Downtown", "Uptown", "Eastside", "Harborside", "Chinatown", "Southport", "Palmera", "Suburbs", "Midtown", "Countryside", "Nature", "Street furniture" }

local D = City.Downtown
local HALF = D.streetWidth / 2
local LOT_TOP = City.SIDEWALK_TOP + 0.06
local up = Vector3.new(0, 1, 0)
local rng = Random.new(11)
local missing, placed = {}, 0
local folders = {}

-- Claimed ground ---------------------------------------------------------------------------------------------------

local CELL = 120
local cells = {}

local function box(cf, w, d, tag)
	local r = cf.RightVector
	local m = math.sqrt(r.X * r.X + r.Z * r.Z)
	return { x = cf.X, z = cf.Z, ux = r.X / m, uz = r.Z / m, hw = w / 2, hd = d / 2, tag = tag }
end

local function eachCell(b, fn)
	local ax, az = math.abs(b.ux), math.abs(b.uz)
	local rx, rz = ax * b.hw + az * b.hd, az * b.hw + ax * b.hd
	for i = math.floor((b.x - rx) / CELL), math.floor((b.x + rx) / CELL) do
		for j = math.floor((b.z - rz) / CELL), math.floor((b.z + rz) / CELL) do
			if fn(i * 4096 + j) then
				return true
			end
		end
	end
	return false
end

local function claim(b)
	eachCell(b, function(k)
		local c = cells[k]
		if not c then
			c = {}
			cells[k] = c
		end
		table.insert(c, b)
		return false
	end)
end

local function apart(a, b, dx, dz)
	-- Is there a gap along one of a's two axes?
	local along = math.abs(dx * a.ux + dz * a.uz)
	local across = math.abs(-dx * a.uz + dz * a.ux)
	local c = math.abs(a.ux * b.ux + a.uz * b.uz)
	local s = math.abs(a.ux * b.uz - a.uz * b.ux)
	return along > a.hw + c * b.hw + s * b.hd or across > a.hd + s * b.hw + c * b.hd
end

local function free(b, ignore)
	return not eachCell(b, function(k)
		for _, o in cells[k] or {} do
			if o.tag ~= ignore or ignore == nil then
				local dx, dz = o.x - b.x, o.z - b.z
				if not apart(b, o, dx, dz) and not apart(o, b, dx, dz) then
					return true
				end
			end
		end
		return false
	end)
end

local function claimLine(pts, width, tag)
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local len = (b - a).Magnitude
		local n = math.max(1, math.ceil(len / 160))
		for k = 1, n do
			local p, q = a:Lerp(b, (k - 1) / n), a:Lerp(b, k / n)
			local flatQ = Vector3.new(q.X, p.Y, q.Z)
			if (flatQ - p).Magnitude > 0.1 then
				claim(box(CFrame.lookAt((p + flatQ) / 2, flatQ), width, (flatQ - p).Magnitude + 2, tag))
			end
		end
	end
end

-- Placing models ---------------------------------------------------------------------------------------------------

local sizes = {}
local function sizeOf(name)
	local s = sizes[name]
	if s == nil then
		local m = Kit:FindFirstChild(name)
		if not m then
			missing[name] = (missing[name] or 0) + 1
			return nil
		end
		local tints = {}
		for hex in string.gmatch(m:GetAttribute("Tints") or "", "#%x+") do
			table.insert(tints, Color3.fromHex(hex))
		end
		-- A copy tuned for speed: small signs fade out early, low things cast no shadow, nothing fires touch events.
		m = m:Clone()
		local low = (m:GetAttribute("H") or 10) < 7 or string.find(name, "^TR_Meadow") or string.find(name, "^FM_")
		for _, d in m:GetDescendants() do
			if d:IsA("SurfaceGui") then
				local board = d.Parent
				local wide = if board:IsA("BasePart") then math.max(board.Size.X, board.Size.Y, board.Size.Z) else 10
				d.MaxDistance = math.clamp(wide * 22, 180, 900)
			elseif d:IsA("BasePart") then
				d.CanTouch = false
				if low or d.Name == "Sign" or d.Name == "neon" or d.Name == "night" then
					d.CastShadow = false
				end
			end
		end
		-- The skyline is always loaded: every tall building, and all of downtown's.
		if m:IsA("Model") and not string.find(name, "^HB_") and ((m:GetAttribute("H") or 0) >= 80 or string.find(name, "^Mid_") or string.find(name, "^Flat_") or string.find(name, "^Holo_")) then
			m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end
		-- Street lamps carry a light that NightController switches on after dark.
		local bulb = string.find(name, "^ST_Lamp") and not m:FindFirstChildWhichIsA("PointLight", true) and (m:FindFirstChild("night") or m:FindFirstChild("neon"))
		if bulb then
			local light = Instance.new("PointLight")
			light.Range = 34
			light.Brightness = 1.1
			light.Color = if name == "ST_LampNeon" then Color3.fromRGB(120, 210, 255) else Color3.fromRGB(255, 214, 160)
			light.Shadows = false
			light.Enabled = false
			light.Parent = bulb
			bulb:AddTag("NightLight")
		end
		s = { w = m:GetAttribute("W") or 10, d = m:GetAttribute("D") or 10, h = m:GetAttribute("H") or 10, model = m, tints = tints, single = nil }
		sizes[name] = s
	end
	return s
end

local function folderFor(district, sub)
	local key = `{district}/{sub or ""}`
	local f = folders[key]
	if not f then
		local map = Workspace.Map
		local top = map:FindFirstChild(district)
		if not top then
			top = Instance.new("Folder")
			top.Name = district
			top.Parent = map
		end
		f = top
		if sub then
			f = top:FindFirstChild(sub)
			if not f then
				f = Instance.new("Folder")
				f.Name = sub
				f.Parent = top
			end
		end
		folders[key] = f
	end
	return f
end

-- Parked cars: the old names stand for any car of Tools.Kit_Cars that has a parked copy.
local PARKED = { { "KaitoSora", 10 }, { "BrandtArlo", 9 }, { "KaitoMino", 7 }, { "HaldenHauler", 7 }, { "VoltraArc", 5 }, { "HaldenBaron", 5 }, { "HaldenRidge", 5 },
	{ "BrandtFalke", 4 }, { "BrandtRegent", 4 }, { "HaldenBrawler", 4 }, { "KaitoHachi", 3 }, { "BrandtKestrel", 3 }, { "HaldenStallion", 2 }, { "KaitoRyujin", 1 },
	{ "HaldenManta", 1 }, { "ReinhardtNeun", 1 }, { "VarroStrada", 0.6 }, { "CorsoVento", 0.6 } }
local parkedRng = Random.new(77)
local function parkedCar()
	local total = 0
	for _, e in PARKED do
		total += e[2]
	end
	local r = parkedRng:NextNumber() * total
	for _, e in PARKED do
		r -= e[2]
		if r <= 0 then
			return "PC_" .. e[1]
		end
	end
	return "PC_KaitoSora"
end

local function put(name, cf, parent, scale, still)
	if name:sub(1, 13) == "ST_ParkedCar_" then
		name = parkedCar()
	end
	local s = sizeOf(name)
	if not s then
		return nil
	end
	local m = s.model:Clone()
	for k in m:GetAttributes() do
		m:SetAttribute(k, nil)
	end
	local paint = m:FindFirstChild("paint")
	if paint and #s.tints > 0 then
		paint.Color = s.tints[rng:NextInteger(1, #s.tints)]
	end
	if scale then
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				local size = p.CFrame:VectorToWorldSpace(p.Size)
				size = Vector3.new(math.abs(size.X), math.abs(size.Y), math.abs(size.Z)) * scale
				size = p.CFrame:VectorToObjectSpace(size)
				p.Size = Vector3.new(math.abs(size.X), math.abs(size.Y), math.abs(size.Z))
				p.CFrame = CFrame.new(p.Position * scale) * p.CFrame.Rotation
			end
		end
	end
	m:PivotTo(cf)
	if still then
		for _, p in m:GetChildren() do
			if p:IsA("BasePart") then
				p.CastShadow = still ~= "noshadow" and p.CastShadow
			end
		end
	end
	placed += 1
	if placed % 60 == 0 then
		task.wait()
	end
	local kids = m:GetChildren()
	if #kids == 1 and kids[1]:IsA("BasePart") then
		local only = kids[1]
		only.Name = name
		only.Parent = parent
		m:Destroy()
		return only
	end
	m.Parent = parent
	-- Tall buildings are always loaded; the shopfronts at their feet stream in on their own.
	local dress = m:FindFirstChild("Dress")
	if dress and m.ModelStreamingMode == Enum.ModelStreamingMode.Persistent then
		dress.Parent = parent
	end
	return m
end

-- Weighted choice that does not repeat the last few picks. list = { "name", ... } or { { "name", weight }, ... }.
local function picker(list, memory)
	local last = {}
	return function(maxWidth)
		local total, pool = 0, {}
		for _, e in list do
			local name, w = e, 1
			if type(e) == "table" then
				name, w = e[1], e[2]
			end
			local s = sizeOf(name)
			if s and (not maxWidth or s.w <= maxWidth) then
				if table.find(last, name) then
					w *= 0.04
				end
				total += w
				table.insert(pool, { name, w })
			end
		end
		if total <= 0 then
			return nil
		end
		local r = rng:NextNumber() * total
		for _, e in pool do
			r -= e[2]
			if r <= 0 then
				table.insert(last, 1, e[1])
				last[(memory or 3) + 1] = nil
				return e[1]
			end
		end
		return pool[#pool][1]
	end
end

-- Ground under a lot: lowest, highest; nil over water.
local function groundUnder(cf, w, d)
	local lo, hi = math.huge, -math.huge
	for _, c in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { 0, -1 }, { 0, 1 } } do
		local p = cf * Vector3.new(c[1] * w / 2, 0, c[2] * d / 2)
		if Island.padDistance(p.X, p.Z) > 0 and Island.shore(p.X, p.Z) < 25 then
			return nil
		end
		local y = Island.ground(p.X, p.Z)
		lo, hi = math.min(lo, y), math.max(hi, y)
	end
	return lo, hi
end

-- One lot: its front edge centred on `front`, reaching `n` (unit, away from the street). opts { y | spread, tag, scale }.
local function lot(name, front, n, parent, opts)
	local s = sizeOf(name)
	if not s then
		return nil
	end
	local c = front + n * (s.d / 2)
	local cf = CFrame.lookAt(Vector3.new(c.X, 0, c.Z), Vector3.new(c.X - n.X, 0, c.Z - n.Z))
	local b = box(cf, s.w - 0.8, s.d - 0.8, opts.tag)
	if not free(b) then
		return nil
	end
	local y = opts.y
	if opts.spread then
		local lo, hi = groundUnder(cf, s.w, s.d)
		if not lo or hi - lo > (if string.find(name, "Hill") then opts.spread + 14 else opts.spread) then
			return nil
		end
		y = if opts.y and hi - opts.y < 0.5 and opts.y - lo < 3 then opts.y else hi - 0.2
	end
	claim(b)
	return put(name, cf + up * y, parent, opts.scale) or true, s
end

-- Lots side by side along a street. side = 1 right / -1 left of the direction of pts; off = kerb-to-lot distance from the centre.
local function rowAlong(pts, side, off, pick, parent, opts)
	local total = City.length(pts)
	local s, stop = opts.from or 0, total - (opts.tail or 0)
	local count = 0
	while s < stop - 12 do
		local done = false
		for try = 1, opts.tries or 4 do
			local room = stop - s
			local name = pick(if try > 2 then math.max(room * 0.6, 40) else room)
			if not name then
				break
			end
			local w = sizeOf(name).w
			local p, d = City.along(pts, s + w / 2)
			local n = Vector3.new(-d.Z, 0, d.X).Unit * side
			local sag = 0
			for _, e in { s, s + w } do
				local q = City.along(pts, math.clamp(e, 0, total))
				sag = math.max(sag, (q - p):Dot(n))
			end
			local o = opts
			if opts.high then
				o = table.clone(opts)
				o.y = p.Y + opts.high
			end
			if lot(name, p + n * (off + sag), n, parent, o) then
				s += w + (opts.gap or 0)
				count += 1
				done = true
				break
			end
		end
		if not done then
			s += opts.step or 8
		end
	end
	return count
end

local CORNER_YAW = { ["1 -1"] = 0, ["-1 -1"] = 90, ["-1 1"] = 180, ["1 1"] = -90 }

-- Buildings around the edge of a block, corners first. b = { cf, w, d } (kerb to kerb), inset = pavement width.
local function perimeter(b, inset, y, parent, corner, edge, opts)
	opts = opts or {}
	local hw, hd = b.w / 2 - inset, b.d / 2 - inset
	local base = CFrame.new(b.cf.X, 0, b.cf.Z) * b.cf.Rotation
	if corner then
		for _, c in { { 1, -1 }, { -1, -1 }, { -1, 1 }, { 1, 1 } } do
			local name = corner()
			local s = name and sizeOf(name)
			if s and rng:NextNumber() < (opts.corners or 1) then
				local cf = base * CFrame.new(c[1] * (hw - s.w / 2), 0, c[2] * (hd - s.d / 2)) * CFrame.Angles(0, math.rad(CORNER_YAW[`{c[1]} {c[2]}`]), 0)
				local at = box(cf, s.w - 0.8, s.d - 0.8)
				if free(at) then
					claim(at)
					put(name, cf + up * y, parent)
				end
			end
		end
	end
	for _, e in { { -hw, -hd, hw, -hd }, { hw, hd, -hw, hd }, { hw, -hd, hw, hd }, { -hw, hd, -hw, -hd } } do
		local p, q = base * Vector3.new(e[1], 0, e[2]), base * Vector3.new(e[3], 0, e[4])
		rowAlong({ p, q }, 1, 0, edge, parent, { y = y, step = 4, gap = opts.gap or 0, tries = 5 })
	end
end

-- Fills what is left inside a rectangle with things from `pick`, on a grid of tries.
local function scatter(b, inset, y, parent, pick, step, opts)
	opts = opts or {}
	local hw, hd = b.w / 2 - inset, b.d / 2 - inset
	local base = CFrame.new(b.cf.X, 0, b.cf.Z) * b.cf.Rotation
	local count = 0
	for u = -hw + step / 2, hw, step do
		for v = -hd + step / 2, hd, step do
			local name = pick()
			local s = name and sizeOf(name)
			if s then
				local quarter = rng:NextInteger(0, 3)
				local w, d = s.w, s.d
				if quarter % 2 == 1 then
					w, d = d, w
				end
				local x = math.clamp(u + rng:NextNumber(-1, 1) * (opts.jitter or 0), -hw + w / 2, math.max(hw - w / 2, -hw + w / 2))
				local z = math.clamp(v + rng:NextNumber(-1, 1) * (opts.jitter or 0), -hd + d / 2, math.max(hd - d / 2, -hd + d / 2))
				local turn = if opts.spin and not string.find(name, "^ST_Parked") then rng:NextNumber(0, math.pi * 2) else quarter * math.pi / 2
				local cf = base * CFrame.new(x, 0, z) * CFrame.Angles(0, turn, 0)
				local at = box(cf, s.w - 0.8 + (opts.margin or 0), s.d - 0.8 + (opts.margin or 0))
				if w <= hw * 2 + 1 and d <= hd * 2 + 1 and free(at) then
					local base2 = y
					if opts.spread then
						local lo, hi = groundUnder(cf, s.w, s.d)
						base2 = if lo and hi - lo <= opts.spread then hi - 0.2 else nil
					end
					if base2 then
						claim(at)
						put(name, cf + up * base2, parent)
						count += 1
					end
				end
			end
		end
	end
	return count
end

local function centred(name, b, x, z, yaw, y, parent, scale)
	local s = sizeOf(name)
	if not s then
		return nil
	end
	local cf = CFrame.new(b.cf.X, 0, b.cf.Z) * b.cf.Rotation * CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local k = scale or Vector3.one
	local at = box(cf, s.w * k.X - 0.8, s.d * k.Z - 0.8)
	if not free(at) then
		return nil
	end
	claim(at)
	return put(name, cf + up * y, parent, scale)
end

local function slab(parent, name, cf, size, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Parent = parent
	return p
end

-- Building lists ----------------------------------------------------------------------------------------------------

local ROWS = { "NB_Row_A", "NB_Row_B", "NB_Row_C", "NB_Row_D", "NB_Row_E" }
local HOMES = { "HS_A", "HS_B", "HS_C", "HS_D", "HS_E", "HS_F", "HS_G", "HS_H", "HS_I", "HS_J", { "HS_K", 0.7 }, { "HS_L", 0.7 }, { "HS_Duplex", 0.7 } }
local GREEN = { "TR_Oak_A", "TR_Oak_B", "TR_Oak_C", "TR_Birch", "TR_Cherry", { "TR_Bush_A", 2 }, { "TR_Bush_B", 2 }, { "TR_Flowers", 2 } }

local function with(list, extra)
	local out = table.clone(list)
	for _, e in extra do
		table.insert(out, e)
	end
	return out
end

-- Slim shop houses with flats, food trucks and small street things.
local SLIM = { "NB_Slim_A", "NB_Slim_B", "NB_Slim_C", "NB_Slim_D", "NB_Slim_E", "NB_Slim_F", "NB_Slim_G", "NB_Slim_H" }
local TRUCKS = { "FT_Taco", "FT_Burger", "FT_Icecream", "FT_Coffee", { "FT_Kiosk", 1.5 } }
local STREET = { { "SX_Bikes", 1.4 }, "SX_Scooters", "SX_Column", "SX_Totem", { "SX_Hedge", 2 }, "SX_Charger", { "SX_Photobooth", 0.6 }, "SX_Flowercart", "SX_Hotdog", { "SX_Crates", 1.2 }, { "SX_Roadwork", 0.4 } }

local LISTS = {
	uptown = with(with(ROWS, SLIM), { { "NB_Apt_C", 0.8 }, { "NB_Laundry", 0.5 }, { "NB_Office_B", 0.4 }, { "NB_Diner", 0.4 } }),
	eastside = with(with(ROWS, SLIM), { { "NB_Apt_A", 2.5 }, { "NB_Apt_B", 2.5 }, { "NB_Apt_C", 2.5 }, { "NB_Apt_D", 1.5 }, { "NB_Office_A", 1.5 }, { "NB_Office_B", 1.5 }, "NB_Diner", "NB_Gym", { "NB_Strip", 1.4 }, "NB_Burger", "NB_Laundry", { "NB_Clinic", 0.6 }, { "NB_AutoShop", 0.7 } }),
	southport = with(with(ROWS, SLIM), { { "NB_Apt_A", 1.5 }, { "NB_Apt_C", 1.5 }, "NB_Apt_B", "NB_Diner", "NB_Laundry", "NB_Gym", { "NB_AutoShop", 0.8 }, "NB_Strip", "NB_Burger" }),
	harbor = { { "IN_Warehouse_A", 2 }, { "IN_Warehouse_B", 2 }, { "IN_Warehouse_C", 2 }, { "IN_Warehouse_D", 2 }, "IN_Brewery", { "IN_Containers_A", 1.5 }, { "IN_Containers_B", 1.5 }, { "IN_Containers_C", 1.5 }, "IN_Yard", { "IN_Scrap", 0.5 }, { "HB_FishMarket", 0.8 }, { "IN_Substation", 0.4 } },
	china = { "CT_Shop_A", "CT_Shop_B", "CT_Shop_C", "CT_Shop_D", "CT_Shop_E", "CT_Shop_F" },
	palmera = { { "NB_Slim_C", 1.4 }, { "NB_Slim_F", 1.4 }, "NB_Slim_G", { "NB_Motel", 1.5 }, { "NB_Apt_B", 1.5 }, { "NB_Apt_D", 1.5 }, "NB_Diner", "NB_Burger", { "NB_Strip", 1.3 }, { "LS_Pool", 1.2 }, "NB_Apt_A", "BE_Bar", "NB_Gym" },
	strip = { { "Mid_A", 1.2 }, { "Mid_B", 1.2 }, { "Mid_C", 1.2 }, { "Mid_D", 1.2 }, { "Mid_E", 1.2 }, { "Mid_F", 1.2 }, "NB_Motel", "ParkingDeck", "NB_Cinema", "NB_Diner" },
	midtown = { { "NB_Slim_A", 0.8 }, { "NB_Slim_B", 0.8 }, { "NB_Slim_D", 0.8 }, { "NB_Slim_E", 0.8 }, { "NB_Slim_H", 0.8 }, { "NB_Apt_A", 2 }, { "NB_Apt_B", 2 }, { "NB_Apt_C", 2 }, "NB_Apt_D", { "NB_Office_A", 1.5 }, { "NB_Office_B", 1.5 }, "NB_Gym", "NB_AutoShop", "NB_Fuel", "NB_Strip", "NB_Clinic", "NB_Grocer", "NB_Diner", { "NB_ParkingLot", 0.7 } },
	rail = { "IN_Warehouse_A", "IN_Warehouse_B", "IN_Warehouse_C", "IN_Warehouse_D", "IN_Yard", "IN_Containers_A", "IN_Containers_B", "IN_Containers_C", "NB_AutoShop", "IN_Scrap", "IN_Brewery" },
	works = { "IN_Tanks", "IN_Warehouse_A", "IN_Warehouse_C", "IN_Substation", "IN_Scrap", "IN_Yard", "IN_Containers_B" },
	roadside = { "NB_Fuel", "NB_Motel", "NB_Diner", "NB_Burger", "NB_AutoShop", "NB_Grocer", "NB_Strip" },
	country = { { "HS_Cabin_A", 1.5 }, { "HS_Cabin_B", 1.5 }, { "HS_Hill_A", 1.4 }, { "HS_Hill_B", 1.4 }, { "HS_Trailer_A", 0.5 }, { "HS_Trailer_B", 0.5 }, { "LS_Camp", 0.6 }, { "FM_Stable", 0.4 }, { "FM_Windmill", 0.4 }, { "TR_ClusterPine", 3 }, { "TR_ClusterOak", 3 } },
	yard = { { "NB_ParkingLot", 2 }, { "LS_Court", 1 }, { "LS_Playground", 1 }, { "PK_Gazebo", 0.5 } },
}

-- Claims ------------------------------------------------------------------------------------------------------------

local function rect(x0, x1, z0, z1, tag)
	claim(box(CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2), x1 - x0, z1 - z0, tag))
end

local function claimAll()
	local _, segs = City.network()
	for _, s in segs do
		claimLine(s.pts, D.streetWidth + 28, "road")
	end
	for _, st in City.locals() do
		claimLine(st.pts, st.w + 2 * st.s + (if st.s == 0 then 8 else 0), st)
		if st.bulb then
			local p = st.pts[#st.pts]
			claim(box(CFrame.new(p.X, 0, p.Z), (st.bulb + st.s) * 1.8, (st.bulb + st.s) * 1.8, st))
		end
	end
	for _, samples in Island.roadSamples() do
		local pts = {}
		for i = 1, #samples, 2 do
			table.insert(pts, samples[i].pos)
		end
		if #samples % 2 == 0 then
			table.insert(pts, samples[#samples].pos)
		end
		claimLine(pts, Island.ROAD_WIDTH + 14, "highway")
	end
	-- The railway round the island, with room for a ramp on either side.
	local track, line = TrackPath.main(), {}
	for s = 0, track.length, 80 do
		table.insert(line, track:at(s).Position)
	end
	table.insert(line, line[1])
	claimLine(line, 52, "railway")
	-- Heist sites, landmarks and the older parts of the island that stay.
	-- The casino, the showroom and the garage: exactly what stands there, with a little room around it.
	for _, name in { "GoldenTernDecor", "CorsoMarinaDecor", "NightHeronDecor" } do
		local site = Workspace.Map.HeistSites:FindFirstChild(name)
		for _, p in if site then site:GetDescendants() else {} do
			if p:IsA("BasePart") and p.Name ~= "Head" then
				local r, s = p.CFrame.Rotation, p.Size
				local w = math.abs(r.XVector.X) * s.X + math.abs(r.YVector.X) * s.Y + math.abs(r.ZVector.X) * s.Z
				local d = math.abs(r.XVector.Z) * s.X + math.abs(r.YVector.Z) * s.Y + math.abs(r.ZVector.Z) * s.Z
				if math.max(w, d) > 5 then
					claim(box(CFrame.new(p.Position.X, 0, p.Position.Z), w + 8, d + 8, "site"))
				end
			end
		end
	end
	rect(-1778, -1354, 40, 1248) -- Pelican airfield
	rect(-1705, 3045, -1396, -1302) -- railway and its bike ramps
	rect(-1676, -1344, -1396, -1346) -- the freight train
	rect(-1580, -1440, -1304, -1222) -- the square in front of the freight station
	rect(2684, 2950, 880, 1154) -- the Lockup
	rect(2760, 4200, -2300, -1480) -- Old Town
	local oval = {} -- the speedway's ring, and the driving school's lanes
	for k = 0, 24 do
		local t = math.pi / 2 + k / 24 * math.pi
		table.insert(oval, Vector3.new(-300 + math.cos(t) * 150, 0, -2750 + math.sin(t) * 150))
	end
	for k = 0, 24 do
		local t = -math.pi / 2 + k / 24 * math.pi
		table.insert(oval, Vector3.new(300 + math.cos(t) * 150, 0, -2750 + math.sin(t) * 150))
	end
	table.insert(oval, oval[1])
	claimLine(oval, 58, "track")
	rect(-414, -346, -2520, -2080)
	rect(-134, -26, -2230, -2110)
	rect(126, 174, -2570, -1985)
	rect(270, 330, -2620, -2070)
	rect(388, 460, -2582, -2118)
	rect(780, 852, -2582, -2118)
	rect(460, 780, -2582, -2510)
	rect(460, 780, -2190, -2118)
	task.wait()
end

-- Districts ---------------------------------------------------------------------------------------------------------

local function byHeight(names)
	local list = {}
	for _, n in names do
		local s = sizeOf(n)
		if s then
			table.insert(list, { n, s.h })
		end
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	return list
end

local FRONT = { [-1] = 0, [1] = 180 } -- a building on the block's -Z side faces -Z

local SITE_BLOCKS = { ["0_1"] = "dealer", ["3_2"] = "jewel", ["4_1"] = "hospital", ["2_3"] = "bank", ["3_3"] = "halcyon", ["1_4"] = "police" }
local MEGA = { ["2_1"] = "Mega_A", ["4_4"] = "Mega_B", ["5_2"] = "Mega_A", ["1_2"] = "Mega_B" }

local function downtown()
	local blocks, ground = folderFor("Downtown", "Blocks"), folderFor("Downtown", "Plazas")
	local towers = byHeight({ "Tower_A", "Tower_B", "Tower_C", "Tower_D", "Tower_E", "Tower_F", "Tower_G", "Tower_H", "Tower_I", "Tower_J", "Tower_K", "Tower_L" })
	local mids = picker({ "Mid_A", "Mid_B", "Mid_C", "Mid_D", "Mid_E", "Mid_F" })
	local holo = picker({ "Holo_A", "Holo_B", "Holo_C" }, 2)
	local flat = 0
	local recent = {}
	local function tower(b, x, z, yaw, used)
		local at = b.cf * Vector3.new(x, 0, z)
		local far = math.sqrt(at.X * at.X + at.Z * at.Z) / 1500
		if #towers == 0 then
			return
		end
		local best, score = nil, math.huge
		for i, t in towers do
			local want = far * #towers
			local v = math.abs(i - want) + rng:NextNumber(0, 5) + (if used[t[1]] then 50 else 0) + (if table.find(recent, t[1]) then 4 else 0)
			if v < score then
				best, score = t, v
			end
		end
		used[best[1]] = true
		table.insert(recent, 1, best[1])
		recent[7] = nil
		local m = centred(best[1], b, x, z, yaw, LOT_TOP, blocks, Vector3.new(1, rng:NextNumber(0.88, 1.18), 1))
		if m and m:IsA("Model") then
			m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		end
	end
	for _, b in City.blocks() do
		if b.prefix ~= "I" or b.j >= City.UPTOWN_ROW then
			continue
		end
		local key = `{b.i}_{b.j}`
		local used = {}
		if b.cut then
			for _, c in { { -1, 1, 90 }, { 1, -1, -90 } } do
				flat += 1
				local name = if flat % 2 == 0 then "Flat_A" else "Flat_B"
				if sizeOf(name) then
					put(name, b.cf * CFrame.new(c[1] * 28, LOT_TOP, c[2] * 28) * CFrame.Angles(0, math.rad(c[3]), 0), blocks)
				end
			end
			claim(box(b.cf, b.w, b.d))
		elseif MEGA[key] then
			local m = centred(MEGA[key], b, 0, 0, if b.i % 2 == 0 then 0 else 180, LOT_TOP, blocks)
			if m then
				m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end
		elseif key == "3_4" then
			-- Neon Plaza: the square in front of Halcyon Tower.
			centred("PK_Fountain", b, 0, 0, 0, LOT_TOP, ground)
			for k, p in { { -95, -70 }, { 95, -70 }, { 0, 100 } } do
				centred(({ "Holo_A", "Holo_B", "Holo_C" })[k], b, p[1], p[2], if p[2] > 0 then 180 else 0, LOT_TOP, ground)
			end
			for k = 1, 4 do
				centred("FoodCart", b, -120 + k * 48, -128, 0, LOT_TOP, ground)
			end
			centred("SubwayEntrance", b, -130, 60, 90, LOT_TOP, ground)
			centred("SubwayEntrance", b, 130, 60, -90, LOT_TOP, ground)
			scatter(b, 16, LOT_TOP, ground, picker(with(with(TRUCKS, STREET), { { "ST_TreePit", 3 }, "ST_Planter", { "ST_Bench", 2 }, { "ST_Cafe", 2 }, "TR_Cherry", { "SX_TreeLights", 4 } }), 4), 21, { jitter = 4, margin = 6 })
		elseif SITE_BLOCKS[key] then
			local kind = SITE_BLOCKS[key]
			-- Trees in rows either side of a centre piece: the square in front of the landmark's door (-Z).
			local function forecourt(z0, z1, half, centre)
				if centre then
					centred(centre, b, 0, (z0 + z1) / 2, 0, LOT_TOP, ground)
				end
				local n = math.max(1, math.floor((z1 - z0) / 24))
				for k = 0, n do
					local z = z0 + (z1 - z0) * k / n
					for _, sx in { -1, 1 } do
						centred("ST_TreePit", b, sx * half, z, 0, LOT_TOP, ground)
						if k < n then
							centred(if k % 2 == 0 then "ST_Bench" else "ST_Planter", b, sx * (half - 9), z + 12, -sx * 90, LOT_TOP, ground)
						end
					end
				end
			end
			if kind == "halcyon" then
				claim(box(b.cf, 164, 176))
				centred("PK_Fountain", b, 0, -120, 0, LOT_TOP, ground)
				centred("Holo_A", b, -64, -122, 0, LOT_TOP, ground)
				centred("Holo_B", b, 64, -122, 0, LOT_TOP, ground)
				for _, sx in { -1, 1 } do
					centred(if sx < 0 then "NB_Corner_A" else "NB_Corner_B", b, sx * 124, 124, if sx < 0 then 180 else -90, LOT_TOP, blocks)
					centred("SubwayEntrance", b, sx * 124, 0, sx * -90, LOT_TOP, ground)
					for z = -130, 70, 25 do
						centred("ST_TreePit", b, sx * 148, z, 0, LOT_TOP, ground)
						centred(if z % 2 == 0 then "ST_Cafe" else "ST_Planter", b, sx * 112, z + 12, sx * -90, LOT_TOP, ground)
					end
				end
				for x = -70, 70, 28 do
					if math.abs(x) > 12 then
						centred("ST_TreePit", b, x, 146, 0, LOT_TOP, ground)
						centred("ST_Bench", b, x + 12, 134, 180, LOT_TOP, ground)
					end
				end
			elseif kind == "hospital" then
				centred("Hospital", b, 0, 30, 0, LOT_TOP, blocks)
				scatter(b, 16, LOT_TOP, ground, picker(with(STREET, { { "ST_TreePit", 3 }, "ST_Planter", { "ST_Bench", 2 }, { "SX_TreeLights", 3 }, "TR_Bush_A", "FT_Coffee" })), 18, { margin = 5 })
			else
				-- The landmark in the middle, mid-rises on three sides, the square open to the street in front.
				local keep = if kind == "dealer" then 154 else 130
				claim(box(b.cf, keep, 122))
				local edge = keep / 2 + 1
				local depth = (156 - edge) / 100
				for _, sx in { -1, 1 } do
					for _, sz in { -1, 1 } do
						local s = mids()
						if s then
							centred(s, b, sx * (edge + 156) / 2, sz * 65, if sx < 0 then 90 else -90, LOT_TOP, blocks, Vector3.new(0.9, 1, depth))
						end
					end
				end
				local s = mids()
				if s then
					centred(s, b, 0, 111, 180, LOT_TOP, blocks, Vector3.new(0.9, 1, 0.88))
				end
				forecourt(-150, -68, keep / 2 - 8, ({ bank = "PK_Statue", jewel = "PK_Fountain", dealer = "Holo_C", police = "PK_Statue" })[kind])
				scatter({ cf = b.cf, w = b.w, d = b.d }, 18, LOT_TOP, ground, picker(with(STREET, { { "SX_TreeLights", 2 }, "ST_Cafe" }), 4), 22, { margin = 9 })
			end
		else
			local style = (b.i * 5 + b.j * 3) % 4
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					if style == 1 and sx == 1 then
						local s = mids()
						if s then
							centred(s, b, 110, sz * 75, -90, LOT_TOP, blocks)
						end
					elseif style == 3 and sx == -1 and sz == 1 then
						local n = if rng:NextNumber() < 0.5 then "ParkingDeck" else "SkyDeck"
						if not centred(n, b, sx * 80, sz * 80, FRONT[sz], LOT_TOP, blocks) then
							tower(b, sx * 80, sz * 80, FRONT[sz], used)
						end
					else
						tower(b, sx * 80, sz * 80, FRONT[sz], used)
					end
				end
			end
			if style == 1 and rng:NextNumber() < 0.8 then
				local h = holo()
				if h then
					centred(h, b, 30, 0, 0, LOT_TOP, ground)
				end
			end
			scatter(b, 16, LOT_TOP, ground, picker(with(with(TRUCKS, STREET), { "ST_Dumpster", "VendingRow", "ST_Planter", { "SX_TreeLights", 3 }, { "ST_Cafe", 2 }, { "ST_TreePit", 2 } }), 5), 16, { margin = 3, jitter = 3 })
		end
		claim(box(b.cf, b.w, b.d))
	end
	-- Neon arches over a few avenues.
	for _, a in { { -396, 594, 0 }, { 396, -594, 0 }, { 594, 0, 90 }, { -594, 0, 90 }, { 0, 990, 0 }, { 792, 594, 0 } } do
		put("NeonArch", CFrame.new(a[1], City.SIDEWALK_TOP, a[2]) * CFrame.Angles(0, math.rad(a[3]), 0), ground)
	end
	return placed
end

local function uptown()
	local blocks, yards = folderFor("Uptown", "Blocks"), folderFor("Uptown", "Yards")
	local rows, corners = picker(LISTS.uptown), picker({ "NB_Corner_A", "NB_Corner_B" }, 1)
	local special = { ["1_7"] = { "NB_School", 0, 180 }, ["4_8"] = { "NB_Church", -90, 0, "NB_Library", 60, 0 }, ["2_6"] = { "NB_Cinema", -80, 0, "NB_Grocer", 70, 0 }, ["5_6"] = { "NB_Fire", -90, 0, "NB_Clinic", 40, 0 } }
	for _, b in City.blocks() do
		if b.prefix ~= "I" or b.j < City.UPTOWN_ROW then
			continue
		end
		local key = `{b.i}_{b.j}`
		if key == "3_8" or key == "0_9" then
			-- A park.
			centred("PK_Pond", b, -60, 10, 0, LOT_TOP, yards)
			centred("PK_Gazebo", b, 60, 0, 0, LOT_TOP, yards)
			centred("LS_Playground", b, 120, -40, 0, LOT_TOP, yards)
			centred("PK_Statue", b, 20, -60, 0, LOT_TOP, yards)
			slab(yards, "Lawn", b.cf + up * (LOT_TOP - 0.1), Vector3.new(b.w - 30, 0.4, b.d - 30), Color3.fromRGB(116, 172, 88))
			scatter(b, 18, LOT_TOP, yards, picker(GREEN), 26, { jitter = 8, margin = 3, spin = true })
		else
			local sp = special[key]
			if sp then
				for i = 1, #sp, 3 do
					local s = sizeOf(sp[i])
					if s then
						centred(sp[i], b, sp[i + 1], -b.d / 2 + 14 + s.d / 2, 0, LOT_TOP, blocks)
					end
				end
			end
			perimeter(b, 14, LOT_TOP, blocks, corners, rows)
			slab(yards, "Lawn", b.cf + up * (LOT_TOP - 0.1), Vector3.new(b.w - 150, 0.4, math.max(b.d - 140, 20)), Color3.fromRGB(116, 172, 88))
			scatter(b, 40, LOT_TOP, yards, picker(with(with(GREEN, STREET), { "ST_ParkedCar_A", "ST_ParkedCar_B", "ST_Dumpster" })), 15, { jitter = 3, margin = 3 })
		end
		claim(box(b.cf, b.w, b.d))
	end
end

local EAST_SITES = { ["1_1"] = { 74, 54, -62 }, ["3_2"] = { 74, 90, 0 }, ["2_3"] = { 70, 60, -60 }, ["0_2"] = { 64, 50, 0 }, ["3_0"] = { 130, 40, 0 } }

local function eastside(reserveSites)
	local blocks, yards = folderFor("Eastside", "Blocks"), folderFor("Eastside", "Yards")
	local edge, corners = picker(LISTS.eastside), picker({ "NB_Corner_A", "NB_Corner_B", { "NB_Office_B", 0.6 }, { "NB_Apt_D", 0.6 } }, 1)
	for _, b in City.blocks() do
		if b.prefix ~= "E" then
			continue
		end
		local key = `{b.i}_{b.j}`
		if key == "1_2" then
			-- Arrival Square: where new players start.
			claim(box(b.cf * CFrame.new(-60, 0, 0), 40, 40))
			slab(yards, "Lawn", b.cf + up * (LOT_TOP - 0.1), Vector3.new(b.w - 60, 0.4, b.d - 60), Color3.fromRGB(116, 172, 88))
			centred("PK_Statue", b, 0, 40, 0, LOT_TOP, yards)
			centred("PK_Fountain", b, 60, -40, 0, LOT_TOP, yards)
			centred("PK_Gazebo", b, -80, 80, 0, LOT_TOP, yards)
			centred("LS_Playground", b, 90, 80, 0, LOT_TOP, yards)
			scatter(b, 20, LOT_TOP, yards, picker(with(GREEN, { { "ST_Bench", 2 }, "ST_Cafe" })), 26, { jitter = 7, margin = 4, spin = true })
		elseif reserveSites[key] then
			for _, r in reserveSites[key] do
				claim(r)
			end
			perimeter(b, 14, LOT_TOP, blocks, corners, edge, { corners = 0.8 })
			scatter(b, 20, LOT_TOP, yards, picker({ "NB_ParkingLot" }), 60)
			scatter(b, 18, LOT_TOP, yards, picker(with(GREEN, { "ST_ParkedCar_A", "ST_ParkedCar_C", "ST_Bench" })), 24, { jitter = 4, margin = 5 })
		else
			if key == "0_0" then
				centred("NB_Grocer", b, -60, -90, 0, LOT_TOP, blocks)
			elseif key == "3_3" then
				centred("NB_Cinema", b, 0, -90, 0, LOT_TOP, blocks)
			elseif key == "0_3" then
				centred("NB_Fire", b, 0, -100, 0, LOT_TOP, blocks)
			elseif key == "2_1" then
				centred("NB_Church", b, 0, -86, 0, LOT_TOP, blocks)
			end
			perimeter(b, 14, LOT_TOP, blocks, corners, edge)
			scatter(b, 60, LOT_TOP, yards, picker(LISTS.yard), 50)
			scatter(b, 30, LOT_TOP, yards, picker(with(with(GREEN, STREET), { "ST_ParkedCar_B", "ST_ParkedCar_D", "ST_Dumpster", { "FT_Burger", 0.5 } })), 15, { jitter = 3, margin = 3 })
		end
		claim(box(b.cf, b.w, b.d))
	end
end

local function harborside()
	local blocks, yards = folderFor("Harborside", "Blocks"), folderFor("Harborside", "Yards")
	local edge = picker(LISTS.harbor)
	for _, b in City.blocks() do
		if b.prefix ~= "H" then
			continue
		end
		local key = `{b.i}_{b.j}`
		if key == "0_1" then
			claim(box(CFrame.new(-2970, 0, -714), 72, 76))
		elseif key == "2_0" then
			claim(box(CFrame.new(-2178, 0, -1118), 84, 74))
		elseif key == "1_1" then
			centred("IN_Factory", b, 0, 0, 0, LOT_TOP, blocks)
		elseif key == "0_0" then
			centred("IN_Tanks", b, -80, 80, 0, LOT_TOP, blocks)
		end
		perimeter(b, 14, LOT_TOP, blocks, nil, edge, { gap = 5 })
		scatter(b, 30, LOT_TOP, yards, picker({ "IN_Containers_A", "IN_Containers_B", "IN_Containers_C", "IN_Yard" }), 46)
		scatter(b, 16, LOT_TOP, yards, picker({ { "IN_Truck", 2 }, "ST_Dumpster", "ST_Barrier", "ST_ParkedTruck", "ST_ParkedCar_D" }), 34, { jitter = 6, margin = 5 })
		claim(box(b.cf, b.w, b.d))
	end
	-- The quays: cranes and ships west and south of the grid.
	local stone, line = Color3.fromRGB(168, 166, 160), Color3.fromRGB(232, 186, 60)
	local function quay(x0, x1, z0, z1)
		local top = City.SIDEWALK_TOP + 0.02
		slab(yards, "Quay", CFrame.new((x0 + x1) / 2, top - 15, (z0 + z1) / 2), Vector3.new(x1 - x0, 30, z1 - z0), stone)
		claim(box(CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2), x1 - x0, z1 - z0, "quay"))
	end
	quay(-3292, -3191, -1264, 26)
	quay(-3191, -1938, -1264, -1211)
	slab(yards, "QuayLine", CFrame.new(-3287, 0.72, -619), Vector3.new(2, 0.3, 1286), line)
	slab(yards, "QuayLine", CFrame.new(-2612, 0.72, -1259), Vector3.new(1346, 0.3, 2), line)
	for k = 0, 2 do
		put("HB_Crane", CFrame.new(-3278, 0.6, -1000 + k * 330) * CFrame.Angles(0, math.rad(90), 0), blocks)
	end
	put("HB_Ship", CFrame.new(-3334, Island.WATER_TOP, -640) * CFrame.Angles(0, math.rad(90), 0), blocks)
	put("HB_Ship", CFrame.new(-2620, Island.WATER_TOP, -1304), blocks)
	put("HB_Yacht", CFrame.new(-2110, Island.WATER_TOP, -1300) * CFrame.Angles(0, math.rad(90), 0), blocks)
	local cargo = picker({ "IN_Containers_A", "IN_Containers_B", "IN_Containers_C" }, 1)
	for k = 0, 6 do
		local name = cargo()
		local s = sizeOf(name)
		if s and k % 3 ~= 1 then
			put(name, CFrame.new(-3000 + k * 150, 0.58, -1238), blocks, Vector3.new(1, 1, math.min(1, 40 / s.d)))
		end
	end
end

local function chinatown()
	local blocks, yards = folderFor("Chinatown", "Blocks"), folderFor("Chinatown", "Yards")
	local edge, corners = picker(LISTS.china), picker({ "CT_Corner_A", "CT_Corner_B" }, 1)
	local first
	for _, b in City.localBlocks() do
		if b.district ~= "Chinatown" then
			continue
		end
		first = first or b
		local y = b.cf.Y
		slab(yards, "Paving", b.cf + up * -0.6, Vector3.new(b.w, 1.2, b.d), Color3.fromRGB(172, 150, 132))
		local key = `{b.i}_{b.j}`
		if key == "1_2" then
			-- Temple square with the pagoda.
			centred("CT_Temple", b, 0, 36, 0, y, blocks)
			centred("CT_Pagoda", b, 78, -66, 0, y, blocks)
			scatter(b, 6, y, yards, picker({ { "TR_Cherry", 3 }, "ST_Bench", "ST_Planter", { "CT_Stall_A", 1.2 }, { "CT_Stall_B", 1.2 } }), 26, { jitter = 4, margin = 6 })
		else
			if key == "0_1" then
				centred("CT_Market", b, 0, -b.d / 2 + 45, 0, y, blocks)
			elseif key == "2_3" then
				centred("CT_Hotel", b, -b.w / 2 + 35, -b.d / 2 + 35, 0, y, blocks)
			elseif key == "1_0" then
				centred("CT_Hotel", b, b.w / 2 - 35, b.d / 2 - 35, 180, y, blocks)
			end
			perimeter(b, 0, y, blocks, corners, edge)
			scatter(b, 30, y, yards, picker({ "CT_Stall_A", "CT_Stall_B", { "TR_Cherry", 2 }, "ST_Dumpster", "ST_Planter", { "SX_Crates", 2 }, "SX_Bikes", "SX_Flowercart" }), 14, { jitter = 2, margin = 3 })
		end
		claim(box(b.cf, b.w, b.d))
	end
	-- Gates at the ways in, strings of lanterns over the streets.
	for _, g in City.LOCAL_GRIDS do
		if g.name == "Chinatown" then
			local cf = City.frame(g)
			local y = Island.streetLevel(g.x, g.z)
			for _, p in { { -435, -622, 0 }, { 435, -622, 0 }, { -145, 622, 180 }, { 407, 390, 90 }, { -407, -390, -90 } } do
				put("CT_Gate", cf * CFrame.new(p[1], y, p[2]) * CFrame.Angles(0, math.rad(p[3]), 0), blocks, Vector3.new(0.92, 1, 1))
			end
			for _, u in g.us do
				for j = 1, #g.vs - 1 do
					for _, t in { 0.3, 0.7 } do
						put("CT_Lanterns", cf * CFrame.new(u, y - 0.1, g.vs[j] + (g.vs[j + 1] - g.vs[j]) * t), yards, Vector3.new(0.74, 1, 1))
					end
				end
			end
			for _, v in g.vs do
				for i = 1, #g.us - 1 do
					put("CT_Lanterns", cf * CFrame.new((g.us[i] + g.us[i + 1]) / 2, y - 0.1, v) * CFrame.Angles(0, math.pi / 2, 0), yards, Vector3.new(0.74, 1, 1))
				end
			end
		end
	end
end

local function southport()
	local blocks, yards = folderFor("Southport", "Blocks"), folderFor("Southport", "Yards")
	local edge, corners = picker(LISTS.southport), picker({ "NB_Corner_A", "NB_Corner_B" }, 1)
	local special = { ["0_1"] = "NB_School", ["1_2"] = "NB_Church", ["2_0"] = "NB_Grocer", ["0_3"] = "NB_Library", ["2_3"] = "NB_Cinema", ["1_0"] = "NB_Fuel" }
	for _, b in City.localBlocks() do
		if b.district ~= "Southport" then
			continue
		end
		local y = b.cf.Y
		slab(yards, "Paving", b.cf + up * -0.6, Vector3.new(b.w, 1.2, b.d), Color3.fromRGB(160, 156, 148))
		local key = `{b.i}_{b.j}`
		if key == "1_1" then
			slab(yards, "Lawn", b.cf + up * -0.1, Vector3.new(b.w - 14, 0.4, b.d - 14), Color3.fromRGB(116, 172, 88))
			centred("PK_Fountain", b, 0, 0, 0, y, yards)
			centred("LS_Playground", b, 80, 60, 0, y, yards)
			centred("LS_Court", b, -90, 50, 0, y, yards)
			scatter(b, 6, y, yards, picker(with(GREEN, { { "ST_Bench", 2 } })), 28, { jitter = 7, margin = 4, spin = true })
		else
			local sp = special[key] and sizeOf(special[key])
			if sp then
				centred(special[key], b, 0, -b.d / 2 + sp.d / 2, 0, y, blocks)
			end
			perimeter(b, 0, y, blocks, corners, edge)
			scatter(b, 30, y, yards, picker(with(with(GREEN, STREET), { "ST_ParkedCar_A", "ST_ParkedCar_C", "ST_Dumpster" })), 15, { jitter = 3, margin = 3 })
		end
		claim(box(b.cf, b.w, b.d))
	end
end

local function palmera()
	local blocks, yards = folderFor("Palmera", "Blocks"), folderFor("Palmera", "Yards")
	local edge = picker(LISTS.palmera)
	for _, b in City.localBlocks() do
		if b.district ~= "Palmera" then
			continue
		end
		local y = b.cf.Y
		slab(yards, "Paving", b.cf + up * -0.6, Vector3.new(b.w, 1.2, b.d), Color3.fromRGB(214, 196, 164))
		local key = `{b.i}_{b.j}`
		if key == "2_0" then
			-- The pier funfair, on the sea side.
			centred("LS_Ferris", b, -50, 30, 0, y, blocks)
			centred("LS_Carousel", b, 60, -50, 0, y, blocks)
			centred("LS_Coaster", b, 0, 0, 0, y, blocks)
		end
		perimeter(b, 0, y, blocks, nil, edge, { gap = 6 })
		scatter(b, 8, y, yards, picker({ { "TR_Palm_A", 2 }, { "TR_Palm_B", 2 }, { "TR_Palm_C", 2 }, "TR_Bush_A", "TR_Flowers", "ST_ParkedCar_C", "FT_Icecream", "SX_Hedge", "SX_Bikes", "SX_Scooters" }), 17, { jitter = 4, margin = 3, spin = true })
		claim(box(b.cf, b.w, b.d))
	end
end

local SPECIALS = {
	Northridge = { "NB_Church", "LS_Playground", "NB_Grocer" },
	Sunfield = { "NB_School", "NB_Grocer", "LS_Tennis", "NB_Church" },
	Eastvale = { "NB_School", "NB_Strip", "NB_Clinic", "LS_Pitch", "NB_Fuel", "NB_Church" },
	Baywood = { "NB_Grocer", "LS_Playground", "NB_Diner" },
	Westbrook = { "NB_Strip", "NB_Church", "LS_Court" },
}

local function suburbs()
	local homes, yards = folderFor("Suburbs", "Blocks"), folderFor("Suburbs", "Yards")
	for district, list in SPECIALS do
		-- Shops and schools first, on the collector streets.
		local spots = {}
		for _, st in City.locals() do
			if st.district == district and st.collector then
				table.insert(spots, st)
			end
		end
		for k, name in list do
			local st = spots[(k - 1) % #spots + 1]
			local done = false
			for _, side in { if k % 2 == 0 then 1 else -1, if k % 2 == 0 then -1 else 1 } do
				local s = 70 + (k - 1) * 90
				local total = City.length(st.pts)
				while not done and s < total - 60 do
					local w = sizeOf(name)
					if not w then
						break
					end
					local used = false
					rowAlong(st.pts, side, st.w / 2 + st.s, function()
						if used then
							return nil
						end
						used = true
						return name
					end, homes, { y = st.y - 0.5, spread = 2.5, from = s, tail = total - s - w.w - 13, tries = 1 })
					local p, d = City.along(st.pts, s + w.w / 2)
					local n = Vector3.new(-d.Z, 0, d.X) * side
					done = not free(box(CFrame.new(p + n * (st.w / 2 + st.s + w.d / 2)), 4, 4))
					s += 40
				end
				if done then
					break
				end
			end
		end
	end
	local pick = picker(HOMES, 4)
	for _, st in City.locals() do
		if not SPECIALS[st.district] then
			continue
		end
		if st.bulb then
			local p = st.pts[#st.pts]
			local d = (p - st.pts[#st.pts - 1]).Unit
			for _, a in { 0, 62, -62 } do
				local n = CFrame.Angles(0, math.rad(a), 0) * d
				lot(pick(100), p + n * (st.bulb + st.s + 1), n, homes, { y = st.y - 0.5, spread = 3 })
			end
		end
		for _, side in { 1, -1 } do
			rowAlong(st.pts, side, st.w / 2 + st.s + 0.6, pick, homes, { y = st.y - 0.5, spread = 3, step = 10, gap = 0.5 })
		end
	end
	-- Mansions where a whole estate fits: by the golf course and on the bluff.
	local big = picker({ "HS_Mansion_A", "HS_Mansion_B", "HS_Mansion_C" }, 1)
	for name, samples in Island.roadSamples() do
		if name == "CapeRoad" or name == "SeaviewRoad" or name == "SunfieldRoad" then
			local pts = {}
			for i, s in samples do
				pts[i] = s.pos
			end
			for _, side in { 1, -1 } do
				rowAlong(pts, side, Island.ROAD_WIDTH / 2 + 8, big, homes, { high = 0.4, spread = 5, step = 40, gap = 30, tries = 2 })
			end
		end
	end
	scatter({ cf = CFrame.new(4830, 0, 50), w = 1300, d = 2240 }, 10, 0, yards, picker({ "LS_Pitch", "LS_Tennis", "LS_Court", "PK_Pond" }), 150, { spread = 1 })
end

-- Lots along every four-lane street and access road that has no block beside it.
local DRIVEWAYS = { { 1500, 1530, 22, 54 }, { 1640, 1670, 19, 54 }, { 1563, 1597, -52, -25 }, { -1613, -1587, -836, -815 }, { -1446, -1414, 23, 44 } }

local function onDriveway(p)
	for _, a in DRIVEWAYS do
		if p.X > a[1] - 7 and p.X < a[2] + 7 and p.Z > a[3] - 26 and p.Z < a[4] + 26 then
			return true
		end
	end
	return false
end

local function midtown()
	local blocks, yards = folderFor("Midtown", "Blocks"), folderFor("Midtown", "Yards")
	local ints, segs = City.network()
	local style = { mid = picker(LISTS.midtown), rail = picker(LISTS.rail), strip = picker(LISTS.strip), china = picker(LISTS.china), road = picker(LISTS.roadside), suburb = picker(HOMES, 4), harbor = picker(LISTS.harbor) }
	local function kind(x, z)
		if x < -1950 and z < 60 then
			return "harbor"
		elseif z < -1060 then
			return "rail"
		elseif x > 1188 and x < 2100 and z > -780 and z < 640 then
			return "strip"
		elseif x > 3500 then
			return "suburb"
		end
		return "mid"
	end
	-- Landmarks that need room come first.
	local grand = {
		{ "LS_Stadium", -22, -1802, 180, 0.965 }, { "LS_Coaster", 302, -1810, 90 }, { "LS_Ferris", -340, -1720, 180 }, { "LS_Carousel", -330, -1800, 180 },
		{ "AP_Terminal", -2170, 520, -90 }, { "AP_Hangar", -2100, 860, -90 }, { "AP_Hangar", -2100, 1020, -90 }, { "AP_Tower", -2060, 700, -90 },
		{ "LS_Amphi", 2490, 2160, 180 }, { "LS_WaterTower", 2230, -930, 0 }, { "LS_Cemetery", 2480, 1880, 180 }, { "LS_Skate", 1300, -500, 0 }, { "LS_WaterTower", -1700, -600, 0 }, { "AP_Jet", -2120, 700, -90 }, { "NB_School", 1420, -930, 0 },
	}
	for _, g in grand do
		local s = sizeOf(g[1])
		if s then
			local cf = CFrame.new(g[2], 0, g[3]) * CFrame.Angles(0, math.rad(g[4]), 0)
			local k = g[5] or 1
			local b = box(cf, s.w * k, s.d * k)
			local lo = groundUnder(cf, s.w * k, s.d * k)
			for ring = 1, 60 do -- no room: look around in a widening spiral
				if free(b) and lo then
					break
				end
				local t = ring * 0.9
				local c2 = cf + Vector3.new(math.cos(t), 0, math.sin(t)) * ring * 6
				b = box(c2, s.w * k, s.d * k)
				local l2, h2 = groundUnder(c2, s.w * k, s.d * k)
				lo = if l2 and h2 - l2 < 2 then l2 else nil
				if free(b) and lo then
					cf = c2
				end
			end
			if free(b) and lo then
				claim(b)
				put(g[1], cf + up * (lo + 0.6), blocks, Vector3.new(k, 1, k))
			else
				missing[g[1] .. " (no room)"] = 1
			end
		end
	end
	for _, s in segs do
		local total = City.length(s.pts)
		for _, side in { 1, -1 } do
			local p, d = City.along(s.pts, total / 2)
			local n = Vector3.new(-d.Z, 0, d.X) * side
			local probe = p + n * (HALF + 30)
			if free(box(CFrame.new(probe), 6, 6), "none") then
				-- Pavement on the outer side.
				if #s.pts == 2 then
					local mid = p + n * (HALF + 7)
					slab(yards, "Pavement", CFrame.lookAt(mid, mid + d) + up * (City.SIDEWALK_TOP - 0.8), Vector3.new(14, 1.6, total - D.streetWidth), Color3.fromRGB(184, 178, 168))
				end
				rowAlong(s.pts, side, HALF + 14, style[kind(probe.X, probe.Z)], blocks, { y = 0.1, spread = 1.6, from = HALF + 14, tail = HALF + 14, gap = 3 })
			end
		end
	end
	for _, st in City.locals() do
		if st.district == "Roads" and not st.dirt then
			local mid = City.along(st.pts, City.length(st.pts) / 2)
			local k = kind(mid.X, mid.Z)
			if st.name == "Works Road" or st.name == "Works Lane" then
				continue
			elseif st.name == "Ring Road" then
				k = "mid"
			elseif st.name == "Speedway Drive" or st.name == "Route 9 East" then
				k = "road"
			elseif st.name == "Freight Road" or st.name == "Depot Road" or st.name == "Quay Road" then
				k = "rail"
			elseif st.name == "Southline Boulevard" then
				k = "mid"
			end
			for _, side in { 1, -1 } do
				rowAlong(st.pts, side, st.w / 2 + st.s + 1, style[k], blocks, { y = st.y - 0.5, spread = 2.5, gap = 4 })
			end
		end
	end
	-- The driving school's practice block on the speedway grounds.
	local practice = { cf = CFrame.new(620, 0, -2350), w = 320, d = 320 }
	perimeter(practice, 2, 0.45, blocks, picker({ "NB_Corner_A", "NB_Corner_B" }, 1), picker(LISTS.uptown))
	scatter(practice, 60, 0.45, yards, picker({ "LS_Court", "LS_Playground", "PK_Pond" }), 60)
	-- Driveways of the heist sites, joined to the kerb. x0, x1, z0, z1.
	for _, a in DRIVEWAYS do
		slab(yards, "Driveway", CFrame.new((a[1] + a[2]) / 2, 0.16, (a[3] + a[4]) / 2), Vector3.new(a[2] - a[1], 1, a[4] - a[3]), Color3.fromRGB(74, 73, 76))
	end
	-- What is left between the streets of the city plain: yards, courts, car parks, small woods.
	-- Gardens and side streets' worth of buildings around the casino and the showroom.
	local garden = picker({ { "TR_ClusterPalm", 3 }, { "TR_ClusterOak", 2 }, "PK_Pond", { "LS_Pool", 1.5 }, "LS_Tennis", { "NB_Diner", 0.8 }, { "Mid_E", 1.5 }, { "Mid_B", 1.5 }, { "NB_ParkingLot", 1.2 }, "BE_Bar", "PK_Gazebo" }, 3)
	scatter({ cf = CFrame.new(1585, 0, 20), w = 700, d = 1240 }, 0, 0.1, yards, garden, 62, { jitter = 4, margin = 3 })
	scatter({ cf = CFrame.new(1585, 0, 20), w = 700, d = 1240 }, 0, 0.1, yards, picker({ { "TR_Palm_B", 3 }, { "TR_Oak_B", 2 }, "TR_Cherry", { "TR_Flowers", 2 }, { "TR_Bush_A", 2 }, "ST_Bench" }), 26, { jitter = 8, margin = 4 })
	local fill = picker({ { "NB_ParkingLot", 1.5 }, "LS_Court", "LS_Pitch", "LS_Tennis", "LS_Skate", "LS_Playground", "PK_Pond", { "TR_ClusterOak", 3 }, { "IN_Yard", 0.5 }, "NB_Apt_A", "NB_Apt_C", "NB_Apt_B" })
	for _, r in { { 1230, 2260, -1290, 800 }, { -2330, -1230, -1290, 1440 }, { 2200, 4180, -1290, 1400 }, { -570, 1120, -2080, -1480 }, { 840, 1120, -3000, -2080 }, { 2300, 2620, 1330, 2330 } } do
		local b = { cf = CFrame.new((r[1] + r[2]) / 2, 0, (r[3] + r[4]) / 2), w = r[2] - r[1], d = r[4] - r[3] }
		scatter(b, 0, 0, yards, fill, 74, { spread = 1.6, jitter = 6 })
	end
	return ints
end

local function field(name, x, z, w, d, y, parent)
	local s = name and sizeOf(name)
	if s then
		local b = box(CFrame.new(x, 0, z), w - 1, d - 1)
		if free(b) then
			claim(b)
			put(name, CFrame.new(x, y, z), parent, Vector3.new(w / s.w, 1, d / s.d))
		end
	end
end

-- The speedway and the driving school: stands, pits, paddock, skid pad.
local function speedway()
	local blocks, yards = folderFor("Midtown", "Speedway"), folderFor("Midtown", "Paddock")
	local ASPHALT, WHITE, RED = Color3.fromRGB(74, 73, 76), Color3.fromRGB(236, 236, 240), Color3.fromRGB(206, 58, 52)
	local seats = { Color3.fromRGB(40, 92, 170), Color3.fromRGB(232, 150, 46), Color3.fromRGB(236, 236, 240) }
	local function stand(x, z, yaw, w)
		local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, math.rad(yaw), 0) -- the front row faces -Z
		local at = box(cf, w, 40)
		if not free(at) then
			return
		end
		claim(at)
		local m = Instance.new("Model")
		m.Name = "Grandstand"
		for k = 0, 6 do
			local row = slab(m, "Row", cf * CFrame.new(0, (3 + k * 2.6) / 2, -17 + k * 5), Vector3.new(w, 3 + k * 2.6, 5), Color3.fromRGB(196, 198, 206))
			row.CastShadow = k == 6
			for s = 0, 3 do
				slab(m, "Seats", cf * CFrame.new(-w / 2 + w * (s + 0.5) / 4, 3.7 + k * 2.6, -16 + k * 5), Vector3.new(w / 4 - 3, 1.4, 2), seats[(s + k // 3) % 3 + 1])
			end
		end
		slab(m, "Back", cf * CFrame.new(0, 17, 17.5), Vector3.new(w, 34, 1), Color3.fromRGB(40, 48, 78)).CastShadow = true
		slab(m, "Roof", cf * CFrame.new(0, 35, 2) * CFrame.Angles(math.rad(-6), 0, 0), Vector3.new(w + 4, 1.2, 38), WHITE).CastShadow = true
		slab(m, "Trim", cf * CFrame.new(0, 33.4, -16.8), Vector3.new(w + 4, 2.4, 0.8), RED)
		for _, px in { -0.48, -0.16, 0.16, 0.48 } do
			slab(m, "Post", cf * CFrame.new(px * w, 24, 6), Vector3.new(1.2, 21, 1.2), Color3.fromRGB(60, 66, 84))
		end
		m.Parent = blocks
	end
	for _, x in { -204, 0, 204 } do
		stand(x, -2954, 180, 190)
	end
	stand(-240, -2546, 0, 180)
	stand(-44, -2546, 0, 180)
	-- Infield: pit garages, race control, paddock.
	slab(yards, "Paddock", CFrame.new(-60, 0.02, -2722), Vector3.new(480, 0.3, 190), ASPHALT)
	for k = 0, 3 do
		centred("NB_AutoShop", { cf = CFrame.new(-230 + k * 96, 0, -2668) }, 0, 0, 180, 0.17, blocks)
	end
	centred("AP_Tower", { cf = CFrame.new(134, 0, -2660) }, 0, 0, 180, 0.17, blocks)
	for k = 0, 9 do
		centred(if k % 3 == 0 then "ST_ParkedTruck" else "IN_Truck", { cf = CFrame.new(-250 + k * 24, 0, -2740) }, 0, 0, 0, 0.17, yards)
	end
	for k = 0, 13 do
		centred(({ "ST_ParkedCar_A", "ST_ParkedCar_B", "ST_ParkedCar_C", "ST_ParkedCar_D" })[k % 4 + 1], { cf = CFrame.new(18 + k * 11, 0, -2740) }, 0, 0, if k % 2 == 0 then 0 else 180, 0.17, yards)
	end
	for k = 0, 5 do
		centred("BE_Umbrellas", { cf = CFrame.new(-240 + k * 66, 0, -2794) }, 0, 0, k * 90, 0.17, yards)
	end
	centred("PK_Pond", { cf = CFrame.new(300, 0, -2750) }, 0, 0, 90, 0.05, yards)
	centred("PK_Pond", { cf = CFrame.new(-364, 0, -2750) }, 0, 0, 90, 0.05, yards)
	for _, p in { { 232, -2660, 200 }, { 232, -2840, -20 }, { -300, -2846, 20 } } do
		centred("ST_Billboard", { cf = CFrame.new(p[1], 0, p[2]) }, 0, 0, p[3], 0.05, yards)
	end
	-- Start line under its gantry.
	for i = 0, 9 do
		for j = 0, 1 do
			slab(yards, "StartLine", CFrame.new(-86 + j * 4, 0.1, -2618 + i * 4), Vector3.new(4, 0.1, 4), if (i + j) % 2 == 0 then WHITE else Color3.fromRGB(28, 28, 32))
		end
	end
	for _, z in { -2624, -2576 } do
		slab(yards, "Gantry", CFrame.new(-84, 12, z), Vector3.new(2, 24, 2), RED)
	end
	slab(yards, "Gantry", CFrame.new(-84, 25, -2600), Vector3.new(3, 5, 52), Color3.fromRGB(40, 48, 78))
	-- The driving school: office, car park and a skid pad.
	centred("NB_Office_B", { cf = CFrame.new(60, 0, -2160) }, 0, 0, 180, 0.1, blocks)
	centred("NB_ParkingLot", { cf = CFrame.new(-44, 0, -2300) }, 0, 0, 0, 0.1, blocks)
	centred("NB_ParkingLot", { cf = CFrame.new(-44, 0, -2410) }, 0, 0, 180, 0.1, blocks)
	centred("NB_Diner", { cf = CFrame.new(76, 0, -2420) }, 0, 0, -90, 0.1, blocks)
	local pad = box(CFrame.new(-232, 0, -2330), 176, 176)
	if free(pad) then
		claim(pad)
		for k, r in { 86, 80, 77, 44, 41 } do
			local disc = slab(yards, "SkidPad", CFrame.new(-232, 0.02 + k * 0.03, -2330) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.2, r * 2, r * 2), if k % 2 == 0 then WHITE else ASPHALT)
			disc.Shape = Enum.PartType.Cylinder
		end
	end
	local rest = picker({ { "TR_ClusterOak", 3 }, { "TR_ClusterPine", 1 }, "PK_Gazebo", "LS_Playground", "LS_Court" }, 1)
	scatter({ cf = CFrame.new(-40, 0, -2310), w = 730, d = 470 }, 0, 0.1, yards, rest, 74, { jitter = 6 })
end

local function countryside()
	local blocks, fields = folderFor("Countryside", "Blocks"), folderFor("Countryside", "Fields")
	local crop = picker({ "FM_Corn", "FM_Wheat", "FM_Cabbage", "FM_Lavender", "FM_Orchard", "FM_Pumpkin", "FM_Pasture" }, 3)
	-- The valley: sections of three by three fields, a farmyard in every other one.
	local f, pad = City.FARM, Island.pad("Valley")
	local y = pad.y + 0.4
	for i = 1, #f.xs - 1 do
		for j = 1, #f.zs - 1 do
			local x0, x1 = f.xs[i] + 17, f.xs[i + 1] - 17
			local z0, z1 = f.zs[j] + 17, f.zs[j + 1] - 17
			if i == 3 then
				x1 -= 14
			elseif i == 4 then
				x0 += 14
			end
			local yard = (i + j) % 2 == 0
			if yard and sizeOf("FM_Yard") then
				local cf = CFrame.new(x0 + 121, y, z0 + 121)
				claim(box(cf, 240, 240))
				put("FM_Yard", cf, blocks)
				centred("FM_Silos", { cf = CFrame.new(x0 + 270, 0, z0 + 40) }, 0, 0, 0, y, blocks)
				centred("FM_Greenhouses", { cf = CFrame.new(x0 + 320, 0, z0 + 180) }, 0, 0, 0, y, blocks)
				local w = (x1 - x0 - 392) / 1
				field(crop(), x1 - w / 2, z0 + 121, w - 4, 238, y, fields)
				local d = z1 - z0 - 246
				for k = 0, 2 do
					local fw = (x1 - x0) / 3
					field(crop(), x0 + fw * (k + 0.5), z0 + 246 + d / 2, fw - 5, d - 3, y, fields)
				end
			else
				for a = 0, 2 do
					for b = 0, 2 do
						local fw, fd = (x1 - x0) / 3, (z1 - z0) / 3
						field(crop(), x0 + fw * (a + 0.5), z0 + fd * (b + 0.5), fw - 5, fd - 5, y, fields)
					end
				end
			end
		end
	end
	-- Vineyards and orchards on the south coast.
	pad = Island.pad("Vineyards")
	y = pad.y + 0.4
	local south = picker({ { "FM_Vines", 3 }, { "FM_Orchard", 1.5 }, "FM_Lavender" }, 1)
	centred("FM_Yard", { cf = CFrame.new(400, 0, -3560) }, 0, 0, 180, y, blocks)
	centred("FM_Windmill", { cf = CFrame.new(1000, 0, -3480) }, 0, 0, 180, y, blocks)
	centred("FM_Barn", { cf = CFrame.new(1200, 0, -3490) }, 0, 0, 180, y, blocks)
	centred("HS_Mansion_B", { cf = CFrame.new(1900, 0, -3560) }, 0, 0, 180, y, blocks)
	local edges = { pad.x0 + 6, -180, 620, 1500, pad.x1 - 6 } -- the three lanes run between the fields
	for i = 1, #edges - 1 do
		local x0, x1 = edges[i] + (if i > 1 then 16 else 0), edges[i + 1] - (if i < #edges - 1 then 16 else 0)
		local n = math.max(1, math.round((x1 - x0) / 205))
		local w = (x1 - x0) / n
		for k = 1, n do
			for z = pad.z1 - 150, pad.z0 + 90, -207 do
				field(south(), x0 + w * (k - 0.5), z, w - 6, 200, y, fields)
			end
		end
	end
	-- The golf course.
	pad = Island.pad("Golf")
	for x = pad.x0 + 125, pad.x1 - 100, 246 do
		for z = pad.z0 + 125, pad.z1 - 100, 246 do
			field("LS_Golf", x, z, 240, 240, pad.y + 0.3, fields)
		end
	end
	-- Power station, tank farms and the solar field.
	pad = Island.pad("Works")
	y = pad.y + 0.55
	centred("IN_Power", { cf = CFrame.new(-3000, 0, -2870) }, 0, 0, 0, y, blocks)
	centred("IN_Factory", { cf = CFrame.new(-3560, 0, -2920) }, 0, 0, 0, y, blocks)
	for k = 0, 2 do
		centred("LS_Solar", { cf = CFrame.new(-3110 + k * 210, 0, -3400) }, 0, 0, 180, y, fields)
		centred("LS_Solar", { cf = CFrame.new(-3370 - k * 210, 0, -3400) }, 0, 0, 180, y, fields)
	end
	local works = picker(LISTS.works)
	for _, st in City.locals() do
		if st.name == "Works Road" or st.name == "Works Lane" then
			for _, side in { 1, -1 } do
				rowAlong(st.pts, side, st.w / 2 + 6, works, blocks, { y = y, spread = 3, gap = 8 })
			end
		end
	end
	-- High places.
	for _, g in { { "LS_Observatory", 1700, 3240, 180 }, { "LS_Mast", 1980, 3560, 0 }, { "LS_Mast", 6620, 460, 0 }, { "HB_Lighthouse", 7420, 1960, 0 }, { "HB_Lighthouse", -4060, -3420, 0 } } do
		local s = sizeOf(g[1])
		local cf = CFrame.new(g[2], 0, g[3]) * CFrame.Angles(0, math.rad(g[4]), 0)
		if s and free(box(cf, s.w, s.d)) then
			local _, hi = groundUnder(cf, s.w * 0.6, s.d * 0.6)
			if hi then
				claim(box(cf, s.w, s.d))
				put(g[1], cf + up * (hi - 1), blocks)
			end
		end
	end
	for k = 0, 5 do
		local x, z = 6050 + k * 170, 620 + (k % 2) * 190
		local _, hi = groundUnder(CFrame.new(x, 0, z), 20, 20)
		if hi and free(box(CFrame.new(x, 0, z), 24, 24)) then
			claim(box(CFrame.new(x, 0, z), 24, 24))
			put("LS_Turbine", CFrame.new(x, hi - 1, z), blocks)
		end
	end
	-- Lots along the highways.
	local rural = picker(LISTS.country, 3)
	local fuel = picker({ "NB_Fuel", "NB_Motel", "NB_Diner" }, 2)
	for _, road in Island.ROADS do
		local pts = {}
		for i, s in Island.roadSamples()[road.name] do
			pts[i] = s.pos
		end
		local total = City.length(pts)
		if total > 1200 then
			for _, side in { 1, -1 } do
				local used = 0
				rowAlong(pts, side, Island.ROAD_WIDTH / 2 + 10, function(w)
					used += 1
					return if used <= 6 then fuel(w) else nil
				end, blocks, { high = 0.4, spread = 3, from = total * (if side == 1 then 0.3 else 0.65), tail = total * 0.25, tries = 1, step = 30 })
			end
		end
		for _, side in { 1, -1 } do
			rowAlong(pts, side, Island.ROAD_WIDTH / 2 + 10, rural, blocks, { high = 0.4, spread = 7, step = 18, gap = 6 })
		end
	end
end

-- Second pass over the whole island: shop houses in the gaps along city streets, homes and small farms in the open land
-- beside the highways, gardens and street things in what is left of the city plain.
local function infill()
	local blocks, yards = folderFor("Midtown", "Infill"), folderFor("Midtown", "Gardens")
	local slims = picker(SLIM, 4)
	local _, segs = City.network()
	for _, s in segs do
		for _, side in { 1, -1 } do
			rowAlong(s.pts, side, HALF + 14, slims, blocks, { y = 0.1, spread = 1.6, from = HALF + 14, tail = HALF + 14, step = 5, tries = 5 })
		end
	end
	for _, st in City.locals() do
		if not st.dirt and not SPECIALS[st.district] and st.name ~= "Works Road" and st.name ~= "Works Lane" then
			for _, side in { 1, -1 } do
				rowAlong(st.pts, side, st.w / 2 + st.s + 1, slims, blocks, { y = st.y - 0.5, spread = 2.5, step = 6, tries = 5 })
			end
		end
	end
	task.wait()
	-- Homes in the open land, each facing the nearest highway or town.
	local homes, cabins = picker(with(HOMES, { { "HS_Hill_A", 1.5 }, { "HS_Hill_B", 1.5 } }), 5), picker(LISTS.country, 4)
	local samples = {}
	for _, list in Island.roadSamples() do
		for i = 1, #list, 3 do
			table.insert(samples, list[i].pos)
		end
	end
	local land, n = folderFor("Countryside", "Homes"), 0
	for gx = -4700, 7800, 96 do
		for gz = -4500, 4700, 96 do
			local x, z = gx + rng:NextNumber(-22, 22), gz + rng:NextNumber(-22, 22)
			if Island.shore(x, z) < 60 then
				continue
			end
			local best, at = math.huge, nil
			for _, p in samples do
				local d = (p.X - x) ^ 2 + (p.Z - z) ^ 2
				if d < best then
					best, at = d, p
				end
			end
			best = math.sqrt(best)
			local chance = if best < 260 then 0.7 elseif best < 520 then 0.42 else 0.16
			if at and rng:NextNumber() < chance then
				local name = if best < 420 and rng:NextNumber() < 0.6 then homes() else cabins()
				local dx, dz = at.X - x, at.Z - z
				local quarter = math.round(math.atan2(-dx, -dz) / (math.pi / 8)) * (math.pi / 8)
				local s = sizeOf(name)
				local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, quarter, 0)
				if s and free(box(cf, s.w + 4, s.d + 4)) then
					local lo, hi = groundUnder(cf, s.w, s.d)
					if lo and hi - lo <= (if string.find(name, "Hill") or string.find(name, "Cluster") then 14 else 3.4) then
						claim(box(cf, s.w + 2, s.d + 2))
						put(name, cf + up * (hi - 0.2), land)
						n += 1
						-- something in the garden
						for _, side in { -1, 1 } do
							local g = if side < 0 then "TR_Oak_B" else "TR_Bush_A"
							local c = cf * CFrame.new(side * (s.w / 2 + 9), 0, rng:NextNumber(-s.d / 3, s.d / 3))
							local b = box(c, 10, 10)
							if free(b) then
								claim(b)
								put(g, c + up * (Island.ground(c.X, c.Z) - 0.3), land)
							end
						end
					end
				end
			end
		end
		task.wait()
	end
	Build.homes = n
	-- The city plain: small gardens, cafes and street things on every bare spot.
	local bits = picker(with(with(GREEN, STREET), { { "SX_TreeLights", 1.5 }, { "ST_Bench", 1.5 }, "ST_Cafe", "FT_Kiosk", "FT_Coffee", "FT_Taco" }), 5)
	for _, r in { { 1230, 2260, -1290, 800 }, { -2330, -1230, -1290, 1440 }, { 2200, 4180, -1290, 1400 }, { -570, 1120, -2080, -1480 }, { 840, 1120, -3000, -2080 }, { 2300, 2620, 1330, 2330 } } do
		local b = { cf = CFrame.new((r[1] + r[2]) / 2, 0, (r[3] + r[4]) / 2), w = r[2] - r[1], d = r[4] - r[3] }
		scatter(b, 0, 0, yards, bits, 24, { spread = 1.6, jitter = 7, margin = 4 })
		task.wait()
	end
end

-- Goods in front of the shops must not stand on the pedestrians' path.
local function clearPaths()
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Include
	local holders = {}
	for _, name in Build.DISTRICTS do
		table.insert(holders, Workspace.Map:FindFirstChild(name))
	end
	table.insert(holders, Workspace.Map.OldTown)
	over.FilterDescendantsInstances = holders
	local gone = 0
	for i, node in game:GetService("CollectionService"):GetTagged("WalkNode") do
		if node:IsDescendantOf(Workspace) then
			for _, p in Workspace:GetPartBoundsInBox(CFrame.new(node.Position + up * 2.5), Vector3.new(3, 4, 3), over) do
				if p.Name == "PR" then
					p:Destroy()
					gone += 1
				end
			end
		end
		if i % 400 == 0 then
			task.wait()
		end
	end
	Build.cleared = gone
end

-- Everything still bare: woods, meadows, rocks, beaches, boats. One 74-stud tile at a time; the wood tiles are a single
-- mesh without collision, so near roads and streets the smaller clusters with solid trunks stand instead.
local function nature()
	local trees, beach, sea = folderFor("Nature", "Trees"), folderFor("Nature", "Beach"), folderFor("Nature", "Boats")
	local step = 74
	local wood = {
		pine = picker({ { "TR_WoodPine_A", 3 }, { "TR_WoodPine_B", 3 }, "TR_WoodMixed", { "TR_Rocky", 0.5 } }, 1),
		oak = picker({ { "TR_WoodOak_A", 3 }, { "TR_WoodOak_B", 3 }, { "TR_WoodMixed", 2 }, { "TR_Meadow_A", 0.8 }, { "TR_Meadow_B", 0.8 } }, 1),
		palm = picker({ { "TR_WoodPalm", 3 }, "TR_WoodOak_B", "TR_Meadow_A" }, 1),
	}
	local solid = {
		pine = picker({ { "TR_ClusterPine", 4 }, "TR_ClusterOak" }, 0),
		oak = picker({ { "TR_ClusterOak", 4 }, "TR_ClusterPine" }, 0),
		palm = picker({ { "TR_ClusterPalm", 2 }, "TR_ClusterOak" }, 0),
	}
	local single = {
		pine = picker({ { "TR_Pine_A", 2 }, { "TR_Pine_B", 2 }, { "TR_Pine_C", 2 }, "TR_Bush_A", "RK_A" }, 1),
		oak = picker({ { "TR_Oak_A", 2 }, { "TR_Oak_B", 2 }, { "TR_Oak_C", 2 }, "TR_Birch", "TR_Bush_A", "TR_Bush_B", { "RK_B", 0.4 } }, 1),
		palm = picker({ { "TR_Palm_A", 2 }, { "TR_Palm_B", 2 }, { "TR_Palm_C", 2 }, "TR_Bush_B", { "RK_A", 0.6 } }, 1),
	}
	local meadow = picker({ "TR_Meadow_A", "TR_Meadow_B" }, 0)
	local rocks = picker({ "RK_C", { "RK_Cliff", 1.4 } }, 0)
	local sand = picker({ { "BE_Umbrellas", 3 }, { "BE_Lifeguard", 0.6 }, { "BE_Bar", 0.4 }, { "BE_Cabins", 0.8 } }, 2)
	local boats = picker({ { "HB_Sail", 3 }, { "HB_Skiff", 3 }, "HB_Yacht" }, 1)
	local function one(name, x, z, y, square)
		local s = name and sizeOf(name)
		if not s then
			return false
		end
		local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, if square then rng:NextInteger(0, 3) * math.pi / 2 else rng:NextNumber(0, math.pi * 2), 0)
		local b = if square then box(cf, s.w - 2, s.d - 2) else box(cf, s.w * 0.7 + 1, s.d * 0.7 + 1)
		if not free(b) then
			return false
		end
		claim(b)
		put(name, cf + up * y, trees)
		return true
	end
	for gx = -4850, 7950, step do
		for gz = -4650, 4850, step do
			local x, z = gx, gz
			local shore, pad = Island.shore(x, z), Island.padDistance(x, z)
			if shore < 14 and pad > 0 then
				if shore < -70 and shore > -190 and pad > 90 and rng:NextNumber() < 0.1 then
					local name = boats()
					if name then
						put(name, CFrame.new(x, Island.WATER_TOP, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0), sea)
					end
				end
				continue
			end
			local y = Island.ground(x, z)
			local slope = 0
			for _, o in { { 30, 0 }, { -30, 0 }, { 0, 30 }, { 0, -30 } } do
				slope = math.max(slope, math.abs(Island.ground(x + o[1], z + o[2]) - y) / 30)
			end
			if y < 3.4 and pad > 330 and shore < 260 then
				-- Beach: a sunbathing spot now and then, palms behind it.
				local name = sand()
				local s = name and sizeOf(name)
				local cf = CFrame.new(x, 0, z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
				if s and slope < 0.09 and shore > 40 and rng:NextNumber() < 0.45 and free(box(cf, s.w, s.d)) then
					claim(box(cf, s.w, s.d))
					put(name, cf + up * (y - 0.1), beach)
				else
					one(single.palm(), x + rng:NextNumber(-25, 25), z + rng:NextNumber(-25, 25), y - 0.4)
				end
				continue
			end
			local kind = if y > 60 or math.noise(x / 900, z / 900, 5) > 0.15 then "pine" elseif shore < 380 and pad > 100 then "palm" else "oak"
			local road = Island.nearestRoad(x, z)
			local near = pad < 1 or road < 150
			local done = false
			if slope > 0.36 then
				-- Steep: cliffs and boulders between single pines.
				kind = "pine"
				if rng:NextNumber() < 0.3 then
					one(rocks(), x, z, y - 4)
				end
			elseif near and slope < 0.11 then
				-- Beside roads and in town: groves with solid trunks and open meadow between them.
				done = one(if math.noise(x / 210, z / 210, 9) > -0.38 then solid[kind]() else meadow(), x, z, y - 0.2, true)
			elseif not near then
				done = one(if slope < 0.24 and math.noise(x / 420, z / 420, 3) < -0.5 then meadow() else wood[kind](), x, z, y - 0.1, true)
			end
			if not done then
				for _ = 1, 4 do
					local px, pz = x + rng:NextNumber(-36, 36), z + rng:NextNumber(-36, 36)
					if Island.shore(px, pz) > 12 or Island.padDistance(px, pz) <= 0 then
						one(single[kind](), px, pz, Island.ground(px, pz) - 0.5)
					end
				end
			end
		end
	end
end

-- Lamps, trees, benches and parked cars along the streets.
local function furniture()
	local f = folderFor("Street furniture")
	local _, segs = City.network()
	local extras = with(STREET, { { "ST_Bench", 2 }, "ST_Bin", "ST_News", "ST_Mailbox", { "ST_Planter", 2 }, "Hydrant", "ST_Phone" })
	local extra = picker(extras, 5)
	local diagonal = {}
	for _, st in City.locals() do
		if st.name == "Meridian Avenue" then
			table.insert(diagonal, st)
		end
	end
	Build.diagonals = #diagonal
	for n, s in segs do
		local total = City.length(s.pts)
		local a = s.pts[1]
		local down = string.sub(s.a, 1, 1) == "I" and tonumber(string.match(s.a, "_(%d+)")) <= City.UPTOWN_ROW and string.sub(s.b, 1, 1) == "I"
		local palms = a.X > 1230 and a.X < 1980
		for _, side in { 1, -1 } do
			local from, to = 46, total - 46
			local slots = math.max(3, math.floor((to - from) / 19))
			for k = 0, slots do
				local p, d = City.along(s.pts, from + (to - from) * k / slots)
				local nrm = Vector3.new(-d.Z, 0, d.X) * side
				-- Keep the mouth of Meridian Avenue clear.
				local spot = p + nrm * (HALF + 4)
				local cut = false
				for _, g in diagonal do
					if g ~= s then
						local u, v = g.pts[1], g.pts[#g.pts]
						local t = math.clamp((spot - u):Dot(v - u) / (v - u):Dot(v - u), 0, 1)
						cut = cut or (spot - u:Lerp(v, t)).Magnitude < HALF + 9
					end
				end
				if cut or onDriveway(spot) then
					continue
				end
				local at = p + nrm * (HALF + 3.6) + up * City.SIDEWALK_TOP
				local cf = CFrame.lookAt(at, at - nrm)
				local slot = (k + (if side == 1 then 0 else 2)) % 4
				if slot == 0 then
					put(if down and (k // 4 + n) % 2 == 0 then "ST_LampNeon" else "ST_Lamp", CFrame.lookAt(p + nrm * (HALF + 1.8) + up * City.SIDEWALK_TOP, p + up * City.SIDEWALK_TOP), f)
				elseif slot == 2 then
					local e = if n % 5 == 0 and k == 2 then "ST_BusStop" else extra()
					local sz = sizeOf(e)
					if sz then
						put(e, CFrame.lookAt(p + nrm * (HALF + 1 + sz.d / 2) + up * City.SIDEWALK_TOP, p + up * City.SIDEWALK_TOP), f)
					end
				else
					put(if palms then "TR_Palm_A" else "ST_TreePit", cf, f)
				end
			end
		end
	end
	-- Nothing solid on the pedestrians' path.
	local walk = {}
	for _, node in game:GetService("CollectionService"):GetTagged("WalkNode") do
		if node:IsDescendantOf(workspace) then
			local key = `{node.Position.X // 16}_{node.Position.Z // 16}`
			walk[key] = walk[key] or {}
			table.insert(walk[key], node.Position)
		end
	end
	for _, item in f:GetChildren() do
		local cf, size = item:GetPivot(), if item:IsA("Model") then item:GetExtentsSize() else item.Size
		local gx, gz = cf.X // 16, cf.Z // 16
		local slim = (size.X < 6 and not string.find(item.Name, "^SX_")) or string.find(item.Name, "^ST_Lamp") or string.find(item.Name, "^TR_") or item.Name == "ST_TreePit"
		for i = gx - 1, gx + 1 do
			for j = gz - 1, gz + 1 do
				for _, p in walk[`{i}_{j}`] or {} do
					local l = cf:PointToObjectSpace(p)
					local reach = if slim then Vector2.new(2.4, 2.4) else Vector2.new(size.X / 2 + 1.4, size.Z / 2 + 1.4)
					local z = if string.find(item.Name, "^ST_Lamp") then l.Z - 3.2 else l.Z
					if item.Parent and math.abs(l.X) < reach.X and math.abs(z) < reach.Y then
						item:Destroy()
					end
				end
			end
		end
	end
	local cars = picker({ "ST_ParkedCar_A", "ST_ParkedCar_B", "ST_ParkedCar_C", "ST_ParkedCar_D", { "ST_ParkedTruck", 0.5 } }, 1)
	for _, st in City.locals() do
		if st.dirt then
			continue
		end
		local total = City.length(st.pts)
		local avenue = st.name == "Meridian Avenue"
		local town = st.grid ~= nil or avenue
		local s = 40
		local k = 0
		while s < total - 34 do
			k += 1
			local p, d = City.along(st.pts, s)
			local side = if k % 2 == 0 then 1 else -1
			local nrm = Vector3.new(-d.Z, 0, d.X) * side
			local edge = st.w / 2 + math.min(st.s, 3) * 0.6
			local spot = box(CFrame.new(p + nrm * edge), 3, 3)
			if free(spot, st) then
				local base = p + nrm * edge + up * (st.y - 0.1)
				put(if st.district == "Chinatown" then "ST_LampPark" elseif avenue then "ST_LampNeon" else "ST_Lamp", CFrame.lookAt(base, base - nrm), f)
			end
			if st.s >= 10 and town then
				for _, off in { 30, 60 } do
					local q, e = City.along(st.pts, s + off)
					local m = Vector3.new(-e.Z, 0, e.X) * side
					local at = q + m * (st.w / 2 + 4.5)
					if s + off < total - 34 and free(box(CFrame.new(at), 6, 6), st) then
						put(if st.district == "Palmera" then "TR_Palm_B" elseif st.district == "Chinatown" and off == 30 then "TR_Cherry" else "ST_TreePit", CFrame.new(at + up * (st.y - 0.1)), f, if st.district == "Chinatown" and off == 30 then Vector3.new(0.7, 0.8, 0.7) else nil)
					end
				end
			end
			-- A car at the kerb on the other side.
			if rng:NextNumber() < (if town then 0.75 else 0.3) and st.w >= 28 and st.w <= 36 then
				local c = cars()
				local q, e = City.along(st.pts, s + 20)
				local m = Vector3.new(-e.Z, 0, e.X) * -side
				local at = q + m * (st.w / 2 - 4.6)
				local cf = CFrame.lookAt(at, at + e * side)
				if c and free(box(cf, 9, 20), st) then
					put(c, cf + up * st.y, f)
				end
			end
			s += if town then 92 else 110
		end
	end
	-- Power lines and a few billboards beside the highways.
	for _, road in Island.ROADS do
		local samples = Island.roadSamples()[road.name]
		for i = 6, #samples - 6, 8 do
			local p, d = samples[i].pos, samples[i].dir
			local nrm = Vector3.new(-d.Z, 0, d.X)
			local at = p + nrm * (Island.ROAD_WIDTH / 2 + 7)
			local g = Island.ground(at.X, at.Z)
			if math.abs(g - p.Y) < 9 and free(box(CFrame.new(at), 3, 3), "highway") then
				put("ST_PowerPole", CFrame.lookAt(Vector3.new(at.X, g - 0.5, at.Z), Vector3.new(at.X + d.X, g - 0.5, at.Z + d.Z)), f)
			end
			if i % 48 == 6 then
				local bat = p - nrm * (Island.ROAD_WIDTH / 2 + 34)
				local bg = Island.ground(bat.X, bat.Z)
				local cf = CFrame.lookAt(Vector3.new(bat.X, bg - 0.5, bat.Z), Vector3.new(bat.X, bg - 0.5, bat.Z) - d + nrm * 0.5)
				if math.abs(bg - p.Y) < 8 and free(box(cf, 50, 10)) then
					claim(box(cf, 50, 10))
					put("ST_Billboard", cf, f)
				end
			end
		end
	end
end

-- Old Town keeps its terraces, quay and streets from BuildOldTown; its houses are swapped for kit houses. x, y, z, width, depth, wall height.
local OLD_TOWN_PLOTS = {
	{ 3400, 0.3, -2210, 48, 60, 52 },
	{ 3496, 0.3, -2210, 48, 60, 52 },
	{ 3624, 0.3, -2210, 64, 60, 39 },
	{ 3736, 0.3, -2210, 48, 60, 39 },
	{ 3940, 0.3, -2210, 72, 60, 39 },
	{ 3996, 0.3, -2210, 40, 60, 52 },
	{ 4052, 0.3, -2210, 40, 60, 39 },
	{ 4156, 0.3, -2210, 40, 60, 52 },
	{ 3564, 0.3, -2206, 56, 60, 39 },
	{ 3684, 0.3, -2206, 56, 60, 39 },
	{ 3876, 0.3, -2206, 56, 60, 52 },
	{ 3104, 0.3, -2202, 40, 60, 39 },
	{ 3244, 0.3, -2202, 72, 60, 39 },
	{ 3300, 0.3, -2202, 40, 60, 39 },
	{ 3340, 0.3, -2202, 40, 60, 39 },
	{ 3448, 0.3, -2202, 48, 60, 39 },
	{ 3812, 0.3, -2202, 72, 60, 39 },
	{ 4104, 0.3, -2202, 64, 60, 39 },
	{ 3346, 14, -2045, 64, 54, 26 },
	{ 3398, 14, -2045, 40, 54, 26 },
	{ 3506, 14, -2045, 48, 54, 39 },
	{ 3234, 14, -2041, 40, 54, 26 },
	{ 3458, 14, -2037, 48, 54, 39 },
	{ 3872, 14, -2037, 40, 54, 39 },
	{ 3990, 14, -2037, 72, 54, 39 },
	{ 4122, 14, -2037, 48, 54, 39 },
	{ 3566, 14, -2033, 72, 54, 26 },
	{ 3808, 14, -2033, 56, 54, 39 },
	{ 4054, 14, -2033, 56, 54, 39 },
	{ 2808, 0.3, -1913, 48, 54, 26 },
	{ 2856, 0.3, -1913, 48, 54, 39 },
	{ 2908, 0.3, -1913, 56, 54, 39 },
	{ 3052, 0.3, -1913, 40, 54, 39 },
	{ 3092, 0.3, -1913, 40, 54, 39 },
	{ 2972, 0.3, -1909, 40, 54, 26 },
	{ 3012, 0.3, -1905, 40, 54, 39 },
	{ 3518, 28, -1855, 40, 54, 26 },
	{ 3686, 28, -1855, 56, 54, 26 },
	{ 3890, 28, -1855, 48, 54, 26 },
	{ 4018, 28, -1855, 64, 54, 39 },
	{ 3466, 28, -1851, 64, 54, 26 },
	{ 3238, 28, -1847, 48, 54, 26 },
	{ 3294, 28, -1847, 64, 54, 39 },
	{ 3358, 28, -1847, 64, 54, 26 },
	{ 3738, 28, -1847, 48, 54, 39 },
	{ 3822, 28, -1847, 56, 54, 39 },
	{ 3950, 28, -1847, 72, 54, 26 },
	{ 3562, 28, -1843, 48, 54, 26 },
	{ 3614, 28, -1843, 56, 54, 26 },
	{ 4138, 28, -1843, 48, 54, 39 },
	{ 2808, 0.3, -1773, 48, 54, 39 },
	{ 2948, 0.3, -1773, 56, 54, 26 },
	{ 2852, 0.3, -1769, 40, 54, 39 },
	{ 2896, 0.3, -1769, 48, 54, 26 },
	{ 3020, 0.3, -1769, 56, 54, 26 },
	{ 3084, 0.3, -1769, 72, 54, 39 },
	{ 3578, 42, -1665, 72, 54, 26 },
	{ 3814, 42, -1665, 56, 54, 39 },
	{ 3694, 42, -1661, 40, 54, 26 },
	{ 3758, 42, -1661, 56, 54, 26 },
	{ 3870, 42, -1661, 56, 54, 39 },
	{ 4022, 42, -1661, 56, 54, 26 },
	{ 3234, 42, -1657, 40, 54, 26 },
	{ 3278, 42, -1657, 48, 54, 26 },
	{ 4070, 42, -1657, 40, 54, 26 },
	{ 3366, 42, -1653, 64, 54, 26 },
	{ 3442, 42, -1653, 56, 54, 26 },
	{ 3506, 42, -1653, 72, 54, 26 },
	{ 3918, 42, -1653, 40, 54, 26 },
	{ 4126, 42, -1653, 72, 54, 26 },
	{ 2820, 0.3, -1633, 72, 54, 39 },
	{ 2880, 0.3, -1625, 48, 54, 26 },
	{ 2932, 0.3, -1625, 56, 54, 39 },
	{ 3012, 0.3, -1625, 72, 54, 26 },
	{ 3084, 0.3, -1625, 72, 54, 39 },
}

local OLD_TOWN_TREES = {
	{ 3908, 42.0, -1614 }, { 4108, 42.0, -1614 }, { 3708, 42.0, -1614 }, { 4148, 42.0, -1614 }, { 3748, 42.0, -1614 },
	{ 3668, 42.0, -1614 }, { 3948, 42.0, -1614 }, { 3988, 42.0, -1614 }, { 3268, 42.0, -1614 }, { 4028, 42.0, -1614 },
	{ 3228, 42.0, -1614 }, { 4068, 42.0, -1614 }, { 3508, 42.0, -1614 }, { 3468, 42.0, -1614 }, { 3428, 42.0, -1614 },
	{ 3388, 42.0, -1614 }, { 3308, 42.0, -1614 }, { 3348, 42.0, -1614 }, { 3588, 42.0, -1614 }, { 3628, 42.0, -1614 },
	{ 3548, 42.0, -1614 }, { 3788, 42.0, -1614 }, { 3868, 42.0, -1614 }, { 3828, 42.0, -1614 }, { 3268, 28.0, -1804 },
	{ 4068, 28.0, -1804 }, { 4028, 28.0, -1804 }, { 3308, 28.0, -1804 }, { 3988, 28.0, -1804 }, { 3508, 28.0, -1804 },
	{ 3948, 28.0, -1804 }, { 3468, 28.0, -1804 }, { 3868, 28.0, -1804 }, { 3908, 28.0, -1804 }, { 3228, 28.0, -1804 },
	{ 3828, 28.0, -1804 }, { 3748, 28.0, -1804 }, { 3788, 28.0, -1804 }, { 3388, 28.0, -1804 }, { 4148, 28.0, -1804 },
	{ 4108, 28.0, -1804 }, { 3428, 28.0, -1804 }, { 3348, 28.0, -1804 }, { 3668, 28.0, -1804 }, { 3708, 28.0, -1804 },
	{ 3628, 28.0, -1804 }, { 3548, 28.0, -1804 }, { 3588, 28.0, -1804 }, { 3668, 14.0, -1994 }, { 3708, 14.0, -1994 },
	{ 3748, 14.0, -1994 }, { 3788, 14.0, -1994 }, { 3828, 14.0, -1994 }, { 3868, 14.0, -1994 }, { 3428, 14.0, -1994 },
	{ 3468, 14.0, -1994 }, { 3508, 14.0, -1994 }, { 3548, 14.0, -1994 }, { 3588, 14.0, -1994 }, { 3628, 14.0, -1994 },
	{ 3308, 14.0, -1994 }, { 3268, 14.0, -1994 }, { 3228, 14.0, -1994 }, { 4148, 14.0, -1994 }, { 4108, 14.0, -1994 },
	{ 4068, 14.0, -1994 }, { 4028, 14.0, -1994 }, { 3988, 14.0, -1994 }, { 3948, 14.0, -1994 }, { 3908, 14.0, -1994 },
	{ 3348, 14.0, -1994 }, { 3388, 14.0, -1994 }, { 2772, 0.3, -1690 }, { 2772, 0.3, -1590 }, { 2772, 0.3, -1540 },
	{ 2772, 0.3, -1940 }, { 2772, 0.3, -1890 }, { 2772, 0.3, -1740 }, { 2772, 0.3, -1640 }, { 2772, 0.3, -1790 },
	{ 2772, 0.3, -1840 },
}

-- Fills the terraces behind the first houses: a second row facing a lane, then squares, cafes, trees and lanterns.
-- Works from what really stands there (rays and part queries), so it never blocks a stair, a door or a lane.
local OLD_TOWN_ROWS = { -- z of the row's middle, ground height, first and last x
	{ -2125, 0.3, 3206, 4180 },
	{ -1936, 14, 3210, 4178 },
	{ -1744, 28, 3210, 4178 },
	{ -1552, 42, 3210, 4178 },
	{ -1528, 0.3, 2766, 3126 },
}
local OLD_TOWN_GROUND = { Terrace = true, Paving = true, Promenade = true }

local function fillOldTown(town)
	local stairs = {}
	for _, m in town.Art:GetChildren() do
		if string.find(m.Name, "^Stairs") then
			local cf = m:GetBoundingBox()
			table.insert(stairs, cf.Position)
		end
	end
	local function onStairs(x, z, hx, hz)
		for _, s in stairs do
			if math.abs(x - s.X) < hx + 14 and z + hz > s.Z - 95 and z - hz < s.Z + 60 then
				return true
			end
		end
		return false
	end
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = { Workspace.Terrain }
	over.MaxParts = 1
	-- Level, empty paving under the whole rectangle: its height, or nil.
	local function level(x, z, hx, hz)
		local y
		for _, k in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local hit = Workspace:Raycast(Vector3.new(x + k[1] * hx, 300, z + k[2] * hz), Vector3.new(0, -320, 0))
			if not hit or not OLD_TOWN_GROUND[hit.Instance.Name] or (y and math.abs(hit.Position.Y - y) > 0.3) then
				return nil
			end
			y = y or hit.Position.Y
		end
		if #Workspace:GetPartBoundsInBox(CFrame.new(x, y + 9, z), Vector3.new(hx * 2, 17, hz * 2), over) > 0 then
			return nil
		end
		return y
	end
	local names = picker({ "OT_72_2", "OT_72_3", "OT_64_2", "OT_64_3", "OT_56_2", "OT_56_3", { "OT_56_4", 0.6 }, "OT_48_2", "OT_48_3", "OT_40_2", "OT_40_3" }, 4)
	for _, row in OLD_TOWN_ROWS do
		local x, run = row[3], 0
		while x < row[4] - 40 do
			local name = names()
			local s = sizeOf(name)
			local cx = x + s.w / 2
			if cx + s.w / 2 <= row[4] and not onStairs(cx, row[1], s.w / 2, 27) and level(cx, row[1], s.w / 2 - 1, 27) then
				put(name, CFrame.new(cx, row[2], row[1]), town.Blocks)
				x += s.w
				run += 1
				if run >= rng:NextInteger(3, 4) then
					x += 16
					run = 0
				end
			else
				x += 6
				run = 0
			end
		end
		task.wait()
	end
	-- Centre pieces first, then small things. Nothing within 5 studs of anything else, so every lane stays open.
	local function spread(pick, step, gap, chance, turn)
		for gz = -2288, -1492, step do
			for gx = 2772, 4184, step do
				if rng:NextNumber() > chance then
					continue
				end
				local x, z = gx + rng:NextNumber(-3, 3), gz + rng:NextNumber(-2, 2)
				local name = pick()
				local s = sizeOf(name)
				if s then
					local hx, hz = s.w / 2 + gap, s.d / 2 + gap
					if not onStairs(x, z, hx, hz) then
						local y = level(x, z, hx, hz)
						if y then
							put(name, CFrame.new(x, y, z) * CFrame.Angles(0, if turn then rng:NextInteger(0, 1) * math.pi else 0, 0), town.Art)
						end
					end
				end
			end
			task.wait()
		end
	end
	spread(picker({ "PK_Fountain", "PK_Gazebo", "OT_Fountain", "OT_Fountain", "BE_Umbrellas" }, 2), 30, 5, 0.6, false)
	spread(picker({ { "ST_Cafe", 3 }, { "ST_TreePit", 3 }, "TR_Cherry", { "ST_Planter", 2 }, "OT_Fountain" }, 2), 17, 4.5, 0.75, true)
	spread(picker({ { "ST_Planter", 2 }, { "ST_Bench", 2 }, "OT_Cypress", "OT_FlowerBox" }, 1), 13, 3.5, 0.5, true)
	-- The box lamps stay as invisible marks; a lantern stands on each. The street through town gets lanterns and trees.
	for _, p in town.Art:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "LampPost" or p.Name == "LampHead") then
			p.Transparency = 1
			p.CanCollide = false
			p.CastShadow = false
			if p.Name == "LampPost" then
				put("OT_Lamp", CFrame.new(p.Position.X, p.Position.Y - p.Size.Y / 2, p.Position.Z), town.Art)
			end
			for _, light in p:GetChildren() do
				if light:IsA("Light") then
					light.Enabled = false
				end
			end
		end
	end
	for k = 0, 14 do
		for _, sx in { -1, 1 } do
			local x, z = 3168 + sx * 26, -2220 + k * 50
			local hit = Workspace:Raycast(Vector3.new(x, 300, z), Vector3.new(0, -320, 0))
			if hit and hit.Instance.Name == "Sidewalk" then
				put(if k % 2 == 0 then "OT_Lamp" else "ST_Planter", CFrame.new(x, hit.Position.Y, z) * CFrame.Angles(0, math.pi / 2, 0), town.Art)
			end
		end
	end
end

local function oldTown()
	local town = Workspace.Map.OldTown
	if not Kit:FindFirstChild("OT_40_2") then
		missing["OT houses"] = 1
		return
	end
	-- What stood here before: box houses and their stuck-on windows.
	for _, group in { town.Blocks, town.Art } do
		for _, m in group:GetChildren() do
			if m.Name == "House" or m:GetAttribute("Kit") or string.find(m.Name, "^OT_") or (string.find(m.Name, "^Cypress") and Kit:FindFirstChild("OT_Cypress")) then
				m:Destroy()
			end
		end
		task.wait()
	end
	for i, p in OLD_TOWN_PLOTS do
		local storeys = if p[6] > 45 then 4 elseif p[6] > 30 then 3 else 2
		local name = `OT_{p[4]}_{storeys}`
		if not Kit:FindFirstChild(name) then
			name = if storeys == 4 then "OT_56_4" else `OT_{p[4]}_3`
		end
		local s = sizeOf(name)
		if s then
			put(name, CFrame.new(p[1], p[2], p[3]), town.Blocks, Vector3.new(p[4] / s.w, 1, p[5] / s.d))
		end
		if i % 20 == 0 then
			task.wait()
		end
	end
	local swap = { Hotel = "OT_Hotel", Tower = "OT_Church" }
	for old, name in swap do
		local s = Kit:FindFirstChild(name)
		for _, group in { town.Blocks, town.Art } do
			for _, m in (if s then group:GetChildren() else {}) do
				if m.Name == old then
					m:Destroy()
				end
			end
		end
	end
	put("OT_Hotel", CFrame.new(2940, 0.3, -2140), town.Blocks)
	put("OT_Church", CFrame.new(4052, 42, -1600), town.Blocks)
	for _, p in OLD_TOWN_TREES do
		put("OT_Cypress", CFrame.new(p[1], p[2], p[3]) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), town.Art)
	end
	fillOldTown(town)
end

-- Running -----------------------------------------------------------------------------------------------------------

local function clear()
	local map = Workspace.Map
	for _, name in Build.DISTRICTS do
		local f = map:FindFirstChild(name)
		if f then
			for _, sub in f:GetChildren() do
				for i, c in sub:GetChildren() do
					c:Destroy()
					if i % 200 == 0 then
						task.wait()
					end
				end
				sub:Destroy()
			end
			f:Destroy()
			task.wait()
		end
	end
end

-- The square between Harbor Avenue and the freight station: paving, a ramp down to the track bed, trees and trucks.
-- Nothing stands south of z -1304, where bikes run up beside the train.
local function station()
	local g = folderFor("Midtown", "Yards")
	local paving = Color3.fromRGB(196, 200, 212)
	slab(g, "StationSquare", CFrame.new(-1510, LOT_TOP - 1, -1256), Vector3.new(140, 2, 68), paving)
	slab(g, "StationPath", CFrame.new(-1510, -1.9, -1326), Vector3.new(44, 2, 44), paving)
	local ramp = Instance.new("WedgePart")
	ramp.Name = "StationRamp"
	ramp.Anchored = true
	ramp.CanTouch = false
	ramp.Material = Enum.Material.SmoothPlastic
	ramp.Color = paving
	ramp.Size = Vector3.new(140, LOT_TOP + 0.9, 14)
	ramp.CFrame = CFrame.new(-1510, (LOT_TOP - 0.9) / 2, -1297)
	ramp.Parent = g
	local function at(name, x, z, yaw)
		put(name, CFrame.new(-1510 + x, LOT_TOP, z) * CFrame.Angles(0, math.rad(yaw or 0), 0), g)
	end
	for _, sx in { -1, 1 } do
		for k = 0, 2 do
			at("ST_TreePit", sx * 26, -1234 - k * 22)
			at(if k == 1 then "ST_Planter" else "ST_Bench", sx * 26, -1245 - k * 22, sx * -90)
		end
		at("ST_LampPark", sx * 16, -1282)
		at("ST_LampPark", sx * 16, -1232)
	end
	at("IN_Truck", -52, -1256)
	at("ST_ParkedCar_A", 44, -1262)
	at("ST_ParkedCar_D", 58, -1262)
end

-- Ground the shops of Eastside stand on, block by block.
local function eastSites()
	local found = {}
	for _, b in City.blocks() do
		if b.prefix == "E" then
			local list = {}
			for _, holder in { Workspace.Map.Landmarks, Workspace.Map.Landmarks.Blocks } do
				for _, m in holder:GetChildren() do
					if m:IsA("Model") then
						local cf, size = m:GetBoundingBox()
						local p = b.cf:PointToObjectSpace(cf.Position)
						if math.abs(p.X) < b.w / 2 and math.abs(p.Z) < b.d / 2 then
							local _, yaw = b.cf:ToOrientation()
							table.insert(list, box(CFrame.new(cf.X, 0, cf.Z) * CFrame.Angles(0, yaw, 0), size.X + 8, size.Z + 26))
							local spawn = nil
							local _ = spawn
						end
					end
				end
			end
			if #list > 0 then
				found[`{b.i}_{b.j}`] = list
			end
		end
	end
	return found
end

function Build.build(only)
	local started = os.clock()
	clear()
	claimAll()
	local out = {}
	local function run(name, fn, ...)
		if only and not only[name] then
			return
		end
		local before, t = placed, os.clock()
		fn(...)
		table.insert(out, `{name} {placed - before} in {math.round(os.clock() - t)}s`)
		task.wait()
	end
	run("Downtown", downtown)
	run("Uptown", uptown)
	run("Eastside", eastside, eastSites())
	run("Harborside", harborside)
	run("Chinatown", chinatown)
	run("Southport", southport)
	run("Palmera", palmera)
	run("Suburbs", suburbs)
	run("Midtown", midtown)
	run("Station", station)
	run("Speedway", speedway)
	run("OldTown", oldTown)
	run("Countryside", countryside)
	run("Infill", infill)
	run("Nature", nature)
	run("Street furniture", furniture)
	task.wait(0.3)
	clearPaths()
	require(script.Parent.DressShops).ground()
	local gaps = {}
	for name, n in missing do
		table.insert(gaps, `{name} x{n}`)
	end
	table.sort(gaps)
	return table.concat(out, "; ") .. ` | total {placed} in {math.round(os.clock() - started)}s | missing: ` .. table.concat(gaps, ", ")
end

return Build
