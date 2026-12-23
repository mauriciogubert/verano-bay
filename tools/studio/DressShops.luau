-- Studio tool: gives the buildings of the city kit their materials and turns every shop sign into a real shopfront:
-- an icon on the sign, a hanging icon sign, an awning, a mascot over the sign and the trade's own things on the pavement.
--   local D = require(game.ServerStorage.Tools.DressShops:Clone())
--   D.materials()           materials on the kit's painted walls and roofs
--   D.shops()               dresses every kit building (safe to run again: it replaces its own work)
--   D.roofs(MK) / D.walls(MK)   publish sloped roofs / hero walls as parts of their own, so that they can carry a material
-- Then run BuildDistricts.build() and Kit_Heroes.install(MK) so that the city uses the new models.
-- Needs Kit_Shops (SF_* models in ServerStorage.Kit) and Shared.Config.Art.

local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")
local Kit = ServerStorage.Kit
local Art = require(game.ReplicatedStorage.Shared.Config.Art)
local M = Enum.Material

local Dress = {}

-- Trades ---------------------------------------------------------------------------------------------------------------
-- icon, ms = mascot, aw = awning, pr = props left / right of the door, c = the shop's colour, font

local TRADE = {
	coffee = { icon = "coffee", ms = "coffee", aw = "green", pr = { "cafe", "board" }, c = "#ffb45e", font = "FredokaOne" },
	donut = { icon = "donut", ms = "donut", aw = "pink", pr = { "cafe", "planters" }, c = "#ff7fb0", font = "FredokaOne" },
	pizza = { icon = "pizza", ms = "pizza", aw = "red", pr = { "cafe", "board" }, c = "#ff5b45", font = "LuckiestGuy" },
	burger = { icon = "burger", ms = "burger", aw = "red", pr = { "cafe", "board" }, c = "#ffb03b", font = "LuckiestGuy" },
	noodles = { icon = "noodles", ms = "noodles", aw = "red", pr = { "noodlebar", "board" }, c = "#ff6a45", font = "Bangers" },
	sushi = { icon = "sushi", ms = "sushi", aw = "black", pr = { "sushi", "board" }, c = "#ff8748", font = "Bangers" },
	boba = { icon = "tea", ms = "boba", aw = "pink", pr = { "gelato", "planters" }, c = "#ff8fd0", font = "FredokaOne" },
	tea = { icon = "tea", ms = "lantern", aw = "teal", pr = { "tea", "lions" }, c = "#5fd6b0", font = "Fondamento" },
	icecream = { icon = "icecream", ms = "icecream", aw = "pink", pr = { "gelato", "board" }, c = "#ff9ec2", font = "FredokaOne" },
	bread = { icon = "bread", ms = "bread", aw = "orange", pr = { "bread", "cafe" }, c = "#ffc070", font = "FredokaOne" },
	fish = { icon = "fish", ms = "fish", aw = "blue", pr = { "fish", "board" }, c = "#5cc4f0", font = "Bangers" },
	bar = { icon = "cocktail", ms = "cocktail", aw = "purple", pr = { "ropes", "speakers" }, c = "#ff4f9d", font = "Sarpanch" },
	wine = { icon = "wine", ms = "cocktail", aw = "purple", pr = { "cafe", "planters" }, c = "#c4508a", font = "Fondamento" },
	mart = { icon = "apple", ms = "apple", aw = "green", pr = { "fruit", "mart" }, c = "#7cff9a", font = "FredokaOne" },
	flowers = { icon = "flower", ms = "flower", aw = "teal", pr = { "flowers", "planters" }, c = "#ff9ec2", font = "Fondamento" },
	lotus = { icon = "lotus", ms = "lotus", aw = "pink", pr = { "flowers", "tea" }, c = "#ff9ec2", font = "Fondamento" },
	books = { icon = "book", ms = "book", aw = "blue", pr = { "books", "board" }, c = "#7fb4ff", font = "Bodoni" },
	records = { icon = "record", ms = "record", aw = "black", pr = { "records", "guitar" }, c = "#ffe14d", font = "Bangers" },
	audio = { icon = "note", ms = "note", aw = "purple", pr = { "speakers", "guitar" }, c = "#b48bff", font = "Michroma" },
	tailor = { icon = "shirt", ms = "shirt", aw = "blue", pr = { "mannequins", "planters" }, c = "#7fd0ff", font = "Bodoni" },
	fashion = { icon = "dress", ms = "dress", aw = "black", pr = { "mannequins", "ropes" }, c = "#ff5fc0", font = "Bodoni" },
	hair = { icon = "scissors", ms = "scissors", aw = "red", pr = { "barber", "board" }, c = "#ff6a88", font = "Bangers" },
	jewels = { icon = "gem", ms = "gem", aw = "black", pr = { "ropes", "planters" }, c = "#6fe8ff", font = "Bodoni" },
	pawn = { icon = "gem", ms = "gem", aw = "orange", pr = { "pawn", "guitar" }, c = "#ffd23e", font = "Bangers" },
	tools = { icon = "hammer", ms = "hammer", aw = "orange", pr = { "tools", "board" }, c = "#ffb03b", font = "LuckiestGuy" },
	auto = { icon = "tire", ms = "tire", aw = "black", pr = { "tires", "tires" }, c = "#ffb03b", font = "LuckiestGuy" },
	arcade = { icon = "game", ms = "game", aw = "purple", pr = { "arcade", "arcade" }, c = "#5cf0ff", font = "Arcade" },
	film = { icon = "film", ms = "film", aw = "red", pr = { "ropes", "arcade" }, c = "#ffe14d", font = "LuckiestGuy" },
	gym = { icon = "dumbbell", ms = "dumbbell", aw = "black", pr = { "weights", "board" }, c = "#ff5b45", font = "LuckiestGuy" },
	nails = { icon = "nails", ms = "nails", aw = "pink", pr = { "planters", "board" }, c = "#ff7fc0", font = "FredokaOne" },
	pets = { icon = "paw", ms = "paw", aw = "orange", pr = { "pets", "planters" }, c = "#ffb35c", font = "FredokaOne" },
	laundry = { icon = "washer", ms = "washer", aw = "blue", pr = { "laundry", "laundry" }, c = "#8fdcff", font = "FredokaOne" },
	robots = { icon = "robot", ms = "robot", aw = "teal", pr = { "screens", "board" }, c = "#5cf0ff", font = "Michroma" },
	optics = { icon = "eye", ms = "eye", aw = "teal", pr = { "planters", "board" }, c = "#5cf0ff", font = "Michroma" },
	travel = { icon = "plane", ms = "plane", aw = "blue", pr = { "luggage", "board" }, c = "#7fc4ff", font = "Michroma" },
	pharmacy = { icon = "cross", ms = "cross", aw = "green", pr = { "pharmacy", "planters" }, c = "#4dffa0", font = "GothamBlack" },
	karaoke = { icon = "mic", ms = "mic", aw = "purple", pr = { "speakers", "ropes" }, c = "#ff5fe0", font = "Bangers" },
	lanterns = { icon = "lantern", ms = "lantern", aw = "red", pr = { "lions", "tea" }, c = "#ffb03b", font = "Fondamento" },
	kites = { icon = "kite", ms = "kite", aw = "blue", pr = { "flowers", "board" }, c = "#ffe14d", font = "FredokaOne" },
	herbs = { icon = "herb", ms = "herb", aw = "green", pr = { "herbs", "tea" }, c = "#9be07a", font = "Fondamento" },
	print = { icon = "print", ms = "print", aw = "teal", pr = { "print", "planters" }, c = "#ffe14d", font = "Bangers" },
	hotel = { icon = "bed", ms = "bed", aw = "teal", pr = { "planters", "luggage" }, c = "#ffd98a", font = "Bodoni" },
	dealer = { icon = "car", c = "#ffd98a", font = "Michroma" },
	guns = { icon = "gun", c = "#ffb45e", font = "GothamBlack" },
	fuel = { icon = "fuel", c = "#7cff9a", font = "GothamBlack" },
	police = { icon = "badge", c = "#8fc4ff", font = "GothamBlack" },
	fire = { icon = "fire", c = "#ffb03b", font = "GothamBlack" },
	casino = { icon = "dice", c = "#ffd76a", font = "Bodoni" },
	drink = { icon = "beer", c = "#ffb03b", font = "LuckiestGuy" },
	palm = { icon = "palm", c = "#ffe0a0", font = "FredokaOne" },
	mail = { icon = "mail", c = "#ffffff", font = "GothamBlack" },
	sail = { icon = "anchor", c = "#ffffff", font = "GothamBlack" },
}

-- First match wins (plain text, upper case).
local BRANDS = {
	{ "DR. BOBA", "boba" }, { "MOCHI ORBIT", "icecream" }, { "ICE CREAM", "icecream" }, { "DONUT", "donut" }, { "COMET DINER", "donut" }, { "LUMO", "coffee" }, { "COFFEE", "coffee" }, { "CAFFE", "coffee" },
	{ "NOODLE", "noodles" }, { "DIM SUM", "noodles" }, { "WOK", "noodles" }, { "ROAST DUCK", "noodles" }, { "SUSHI", "sushi" }, { "PIZZA", "pizza" }, { "PASTA HOUSE", "pizza" }, { "BURGER", "burger" },
	{ "BAKERY", "bread" }, { "CAKES", "bread" }, { "BAKERY", "bread" }, { "SYNTH BAR", "bar" }, { "SALTY PALM", "bar" }, { "VERANO NIGHTS", "bar" }, { "WINE BAR", "wine" }, { "GOLDEN CARP", "fish" }, { "FISH", "fish" }, { "FISH SHOP", "fish" },
	{ "MARKET", "mart" }, { "MART", "mart" }, { "CORNER STORE", "mart" }, { "GROCERIES", "mart" }, { "MERCADO", "mart" }, { "FRUIT", "mart" }, { "FERN", "flowers" }, { "BLOOM", "flowers" }, { "FLOWERS", "flowers" }, { "LOTUS", "lotus" },
	{ "BOOKS", "books" }, { "BOOKSTORE", "books" }, { "LIBRARY", "books" }, { "RECORDS", "records" }, { "RED CRANE", "records" }, { "PURRWAVE", "audio" }, { "TAILOR", "tailor" }, { "DRY CLEANERS", "tailor" }, { "GIFT SHOP", "tailor" },
	{ "VELA", "fashion" }, { "SILK", "fashion" }, { "SABLE", "hair" }, { "PAWN", "pawn" }, { "JEWEL", "jewels" }, { "PEARL ARCADE", "jewels" }, { "HAMMER", "tools" }, { "TORQUE", "auto" }, { "TYRES", "auto" }, { "GARAGE", "auto" }, { "SERVICE CENTER", "auto" }, { "CORSO MARINA", "dealer" },
	{ "PIXEL PIT", "arcade" }, { "PIXEL VIDEO", "film" }, { "NOW SHOWING", "film" }, { "VOLT", "gym" }, { "GLOSS", "nails" }, { "PAWS", "pets" }, { "LAUNDRY", "laundry" }, { "HEXA", "robots" }, { "IRISA", "optics" }, { "ORBITA", "travel" },
	{ "PHARMACY", "pharmacy" }, { "CLINIC", "pharmacy" }, { "MEDICAL", "pharmacy" }, { "KARAOKE", "karaoke" }, { "FANS", "lanterns" }, { "LANTERNS", "lanterns" }, { "KITE", "kites" }, { "HERBS", "herbs" }, { "SPICE", "herbs" }, { "INKWELL", "print" },
	{ "OFFICE", "hotel" }, { "MOTEL", "hotel" }, { "GOLDEN DRAGON", "hotel" }, { "HOTEL LOBBY", "hotel" }, { "JADE MOON", "tea" }, { "JADE BUDDHA", "tea" }, { "JADE", "jewels" }, { "TEA", "tea" }, { "AMMO", "guns" }, { "NEW CARS", "dealer" }, { "GAS  -", "fuel" }, { "KOLIBRI", "fuel" },
	{ "PROTECTING", "police" }, { "FIRE STATION", "fire" }, { "CASINO", "casino" }, { "GOLDEN GULL", "drink" }, { "LIDO", "palm" }, { "POST", "mail" }, { "VERANO PORT", "sail" }, { "MARISOL", "palm" },
}
local function tradeOf(text)
	local t = string.upper(text)
	for _, b in BRANDS do
		if string.find(t, b[1], 1, true) then
			return TRADE[b[2]]
		end
	end
	return nil
end
Dress.tradeOf = tradeOf

-- Signs ----------------------------------------------------------------------------------------------------------------

local function restyle(sign, trade)
	local gui = sign:FindFirstChildOfClass("SurfaceGui")
	local text = gui and gui:FindFirstChildWhichIsA("TextLabel")
	if not text then
		return
	end
	local old = gui:FindFirstChild("Icon")
	if old then
		old:Destroy()
	end
	local w, h = math.max(sign.Size.X, sign.Size.Z), sign.Size.Y
	if h > w then -- upright signs: the picture on top
		return
	end
	local wide = math.min(h * 1.15 / w, 0.4)
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromScale(0, 0.5)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Size = UDim2.fromScale(wide, 1.12)
	icon.ScaleType = Enum.ScaleType.Fit
	Art.set(icon, Art.icons[trade.icon])
	icon.Parent = gui
	text.Position = UDim2.fromScale(wide + 0.02, 0)
	text.Size = UDim2.fromScale(1 - wide - 0.02, 1)
	text.Font = Enum.Font[trade.font]
end

-- A square plate hanging out from the wall with the trade's icon on both sides.
local function hanging(parent, cf, size, trade)
	local p = Instance.new("Part")
	p.Name = "IconSign"
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Material = M.SmoothPlastic
	p.Color = Color3.fromHex(trade.c)
	p.Size = Vector3.new(0.35, size, size)
	p.CFrame = cf
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0
		gui.Brightness = 1.4
		gui.MaxDistance = 220
		local icon = Instance.new("ImageLabel")
		icon.BackgroundColor3 = Color3.fromHex(trade.c):Lerp(Color3.new(), 0.72)
		icon.BorderSizePixel = 0
		icon.Size = UDim2.fromScale(0.88, 0.88)
		icon.Position = UDim2.fromScale(0.06, 0.06)
		Art.set(icon, Art.icons[trade.icon])
		icon.Parent = gui
		gui.Parent = p
	end
	p.Parent = parent
	return p
end

-- A copy of an SF_* mesh model's parts, its origin at cf, stretched by k = {x, y, z}.
local function mesh(parent, name, cf, k, solid)
	local kit = Kit:FindFirstChild("SF_" .. name)
	if not kit then
		return nil
	end
	local made = {}
	for _, src in kit:GetChildren() do
		if src:IsA("MeshPart") then
			local p = src:Clone()
			p.Name = if src.Name == "neon" then "neon" else string.sub(name, 1, 2)
			p.Size = src.Size * k
			p.CFrame = cf * CFrame.new(src.Position * k)
			p.CanCollide, p.CanQuery = solid == true, solid == true
			p.Parent = parent
			table.insert(made, p)
		end
	end
	return made
end

-- Which buildings get what ------------------------------------------------------------------------------------------------

local NEON = { "^Tower_", "^Mega_", "^Mid_", "^Flat_", "^HR_Halcyon" }
local FULL = { "^CT_Shop", "^CT_Corner", "^NB_", "^OT_%d" }
local PLAIN = { "^NB_Fuel", "^NB_School", "^NB_Fire", "^NB_Library", "^NB_Clinic", "^NB_Cinema" } -- icon and mascot only
local HAS_AWNING = { "^CT_", "^NB_Corner_A" }
local function any(list, name)
	for _, p in list do
		if string.find(name, p) then
			return true
		end
	end
	return false
end

-- model: a building standing in the workspace (for the raycasts); target: the kit model the results go to (same space).
local function dressOne(stand, target, report)
	local name = target.Name
	local old = target:FindFirstChild("Dress")
	if old then
		old:Destroy()
	end
	local neon, full = any(NEON, name), any(FULL, name)
	local hero = string.find(name, "^HR_") ~= nil
	local home = stand:GetPivot()
	local W, D = target:GetAttribute("W") or 100, target:GetAttribute("D") or 100
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { stand }
	local signs = {}
	for _, d in target:GetDescendants() do
		if d.Name == "Sign" and d:IsA("BasePart") then
			local text = d:FindFirstChildWhichIsA("TextLabel", true)
			local trade = text and tradeOf(text.Text)
			if trade then
				table.insert(signs, { part = d, trade = trade, w = math.max(d.Size.X, d.Size.Z), h = d.Size.Y })
			end
		end
	end
	if #signs == 0 then
		return 0
	end
	local dress = Instance.new("Model")
	dress.Name = "Dress"
	local n = 0
	for _, s in signs do
		restyle(s.part, s.trade)
		local p = s.part.Position
		local street = p.Y > 8 and p.Y < 31 and s.w >= 8 and s.w > s.h * 1.4 and s.trade.ms
		if not (street and (neon or full or (hero and s.w < 30))) then
			continue
		end
		n += 1
		local face = CFrame.lookAt(p, p + s.part.CFrame.LookVector) -- -Z points to the street
		local low, high = p.Y - s.h / 2, p.Y + s.h / 2
		-- How far the building stands out in front of the sign plane at (u along the wall, height y): nil = nothing near.
		local function wall(u, y)
			local from = home * (face * CFrame.new(u, y - p.Y, -10)).Position
			local hit = Workspace:Raycast(from, home:VectorToWorldSpace(face.LookVector) * -14, params)
			return hit and 10 - hit.Distance or nil
		end
		local function front(us, ys, default)
			local most = nil
			for _, u in us do
				for _, y in ys do
					local o = wall(u, y)
					if o then
						most = math.max(most or -99, o)
					end
				end
			end
			return most or default
		end
		local edge = (if math.abs(face.LookVector.Z) > 0.7 then D / 2 - math.abs(p.Z) else W / 2 - math.abs(p.X)) + 3.5
		-- Awning or canopy
		local k = s.trade
		local reach = 0
		if not hero and not any(HAS_AWNING, name) and not any(PLAIN, name) and low > 9 then
			local top = math.min(low - 0.15, 12.6)
			local o = front({ -s.w * 0.3, 0, s.w * 0.3 }, { top - 0.4 }, 0)
			if o < 1.5 then
				local width = math.clamp(s.w * 1.04, 10, 40)
				local at = face * CFrame.new(0, top - p.Y, -math.max(o, -1.5) + 0.1)
				local made = mesh(dress, "AW_" .. (if neon then "neon" else k.aw), at, Vector3.new(width / 12, 1, 1))
				for _, part in made or {} do
					if part.Name == "neon" then
						part.Color = Color3.fromHex(k.c)
					end
				end
				reach = 4
			end
		end
		-- Mascot over the sign, on a shelf; not where another sign or the end of the wall is.
		local clear = true
		for _, d in target:GetDescendants() do
			if d.Name == "Sign" and d ~= s.part and d:IsA("BasePart") then
				local q = face:PointToObjectSpace(d.Position)
				if math.abs(q.X) < math.max(d.Size.X, d.Size.Z) / 2 + 3 and q.Y > 0 and q.Y - d.Size.Y / 2 < s.h / 2 + 6 and math.abs(q.Z) < 6 then
					clear = false
				end
			end
		end
		if clear then
			local size = if string.find(name, "^OT_") then 0.72 elseif s.w < 15 then 0.8 else 1
			local o = front({ -2, 0, 2 }, { high + 0.8, high + 2.4, high + 4.4 }, nil)
			if not o or o < 3 then
				local out = math.max(o or -0.6, -0.8)
				local at = face * CFrame.new(0, s.h / 2 + 0.3, -out)
				mesh(dress, "MS_" .. k.ms, at, Vector3.one * size)
				local shelf = Instance.new("Part")
				shelf.Name = "Shelf"
				shelf.Anchored = true
				shelf.CanCollide, shelf.CanTouch, shelf.CanQuery, shelf.CastShadow = false, false, false, false
				shelf.Material = M.SmoothPlastic
				shelf.Color = Color3.fromRGB(34, 37, 50)
				shelf.Size = Vector3.new(5.4 * size, 0.3, 4.2 * size)
				shelf.CFrame = at * CFrame.new(0, -0.15, -2.1 * size)
				shelf.Parent = dress
			end
		end
		-- Hanging sign at the right end
		do
			local u = -(s.w / 2 + 0.6)
			local o = front({ u }, { p.Y, p.Y + 1.2 }, nil)
			if o and o > -2.5 and o < 1.5 then
				local size = if string.find(name, "^OT_") then 2.8 else 3.4
				hanging(dress, face * CFrame.new(u, 0.4, -o - size / 2 - 0.25), size, k)
			end
		end
		-- Things on the pavement
		if not hero and not any(PLAIN, name) then
			for i, side in { 1, -1 } do
				local u = side * math.max(s.w * 0.29, 3.4)
				if s.w < 13 and i == 2 then
					break
				end
				local o = front({ u - 2.3, u, u + 2.3 }, { 1, 2.6, 4.2, 5.8 }, -0.6)
				if o < 2 and o + 4 < edge + 1 then
					local at = face * CFrame.new(u, -p.Y, -math.max(o, -1.6) - 0.1)
					local from = home * (at * CFrame.new(0, 5, -1.6)).Position
					local down = Workspace:Raycast(from, Vector3.new(0, -7, 0), params)
					local y = if down then math.clamp(5 - down.Distance, 0, 1.4) else 0.4
					if not down or down.Distance > 3.5 then
						mesh(dress, "PR_" .. k.pr[i], at * CFrame.new(0, y, 0), Vector3.one, true)
					end
				end
			end
		end
	end
	if #dress:GetChildren() > 0 then
		dress.Parent = target
	end
	if n > 0 then
		table.insert(report, `{name}:{n}/{#dress:GetChildren()}`)
	end
	return n
end

function Dress.shops(only)
	local folder = Instance.new("Folder")
	folder.Name = "__DressStand"
	folder.Parent = Workspace
	local report, shops, list = {}, 0, {}
	for _, m in Kit:GetChildren() do
		if not string.find(m.Name, "^SF_") and (not only or table.find(only, m.Name)) and m:FindFirstChild("Sign", true) then
			table.insert(list, m)
		end
	end
	for i = 1, #list, 12 do
		local batch = {}
		for j = i, math.min(i + 11, #list) do
			local stand = list[j]:Clone()
			local old = stand:FindFirstChild("Dress")
			if old then
				old:Destroy()
			end
			stand:PivotTo(CFrame.new((j - i) * 700 - 3800, 6000, 0))
			stand.Parent = folder
			batch[j] = stand
		end
		task.wait(0.4)
		for j, stand in batch do
			shops += dressOne(stand, list[j], report)
			stand:Destroy()
		end
	end
	folder:Destroy()
	return shops .. " shopfronts; " .. table.concat(report, " ")
end

-- Materials ------------------------------------------------------------------------------------------------------------

local BASE = { Brick = M.Brick, Stucco = M.Plaster, Siding = M.WoodPlanks, Panel = M.Concrete, Tile = M.CeramicTiles, Ribbed = M.Metal, Planks = M.Wood, Paver = M.Pavement, RoofTile = M.ClayRoofTiles, Tarmac = M.Asphalt }
function Dress.set(part, look)
	part.Material = BASE[look]
	part.MaterialVariant = "Verano" .. look
end
-- Walls ("paint" layers) by building; first match wins.
local WALLS = {
	{ "^HS_[ADEHI]$", "Siding" }, { "^HS_[BGK]$", "Brick" }, { "^HS_Duplex", "Siding" }, { "^HS_Cabin", "Planks" }, { "^HS_Trailer", "Ribbed" }, { "^HS_", "Stucco" },
	{ "^NB_Slim_[ADEH]", "Brick" }, { "^NB_Slim_[BG]", "Tile" }, { "^NB_Row_[ACE]", "Brick" }, { "^NB_Row_", "Stucco" }, { "^NB_Apt_A", "Brick" }, { "^NB_Apt_D", "Panel" }, { "^NB_Apt", "Stucco" }, { "^NB_Corner", "Brick" }, { "^NB_Office_A", "Panel" }, { "^NB_Office_B", "Brick" }, { "^NB_Diner", "Ribbed" }, { "^NB_AutoShop", "Ribbed" },
	{ "^NB_Burger", "Tile" }, { "^NB_Laundry", "Tile" }, { "^NB_Gym", "Brick" }, { "^NB_School", "Brick" }, { "^NB_Fire", "Brick" }, { "^NB_Clinic", "Panel" }, { "^NB_Library", "Panel" }, { "^NB_Fuel", "Panel" }, { "^NB_", "Stucco" },
	{ "^CT_Shop_[BE]", "Tile" }, { "^CT_Shop_[ACF]", "Stucco" }, { "^CT_", "Brick" }, { "^OT_", "Stucco" }, { "^IN_Brewery", "Brick" }, { "^IN_Factory", "Brick" }, { "^IN_Truck", nil }, { "^IN_", "Ribbed" }, { "^FM_Barn", "Planks" }, { "^FM_Stable", "Planks" }, { "^FM_", "Ribbed" }, { "^HB_FishMarket", "Planks" }, { "^HB_Crane", "Ribbed" },
	{ "^AP_Hangar", "Ribbed" }, { "^AP_T", "Panel" }, { "^Tower_[ADGJ]", "Tile" }, { "^Tower", "Panel" }, { "^Mega", "Panel" }, { "^Mid_[BE]", "Tile" }, { "^Mid", "Panel" }, { "^Flat", "Tile" }, { "^Hospital", "Panel" }, { "^ParkingDeck", "Panel" }, { "^HR_Mart", "Stucco" }, { "^HR_Safehouse", "Brick" }, { "^LS_Stadium", "Panel" }, { "^LS_Amphi", "Panel" }, { "^LS_Observatory", "Panel" }, { "^LS_Cemetery", "Stucco" }, { "^LS_WaterTower", "Ribbed" },
}
local HERO = { HR_Bank = "Panel", HR_Dealer = "Panel", HR_Police = "Brick", HR_Heron = "Ribbed", HR_Casino = "Stucco", HR_Hangar = "Ribbed", HR_Prison = "Panel", HR_Freight = "Brick", HR_Jewelers = "Stucco", HR_Halcyon = "Tile", HR_Guns = "Brick", HR_Gas = "Panel", HR_Bus = "Panel" }

function Dress.materials()
	local n = 0
	for _, m in Kit:GetChildren() do
		local look = nil
		for _, w in WALLS do
			if string.find(m.Name, w[1]) then
				look = w[2]
				break
			end
		end
		for _, p in m:GetChildren() do
			if p:IsA("MeshPart") then
				if p.Name == "paint" and look then
					Dress.set(p, look)
					n += 1
				elseif p.Name == "roof" then
					Dress.set(p, if string.find(m.Name, "^FM_") or string.find(m.Name, "Trailer") then "Ribbed" elseif string.find(m.Name, "Cabin") then "Siding" else "RoofTile")
					n += 1
				elseif p.Name == "wall" then
					Dress.set(p, HERO[m.Name] or "Panel")
					n += 1
				end
			end
		end
	end
	return n .. " kit parts got a material"
end

-- Streets, pavements, lawns: by part name, everywhere on the map. Run after BuildStreets or BuildDistricts.
local GROUND = {
	Road = "Tarmac", Street = "Tarmac", Shoulder = "Tarmac", Lane = "Tarmac", Lot = "Tarmac", Driveway = "Tarmac", Paddock = "Tarmac", Runway = "Tarmac", Taxiway = "Tarmac",
	Pavement = "Paver", Paving = "Paver", Sidewalk = "Paver", Terrace = "Paver", StationSquare = "Paver", StationPath = "Paver", Promenade = "Paver", Quay = "Panel", Apron = "Panel",
}
function Dress.ground()
	local n = 0
	for _, f in Workspace.Map:GetChildren() do
		for i, p in f:GetDescendants() do
			if p:IsA("BasePart") and not p:IsA("MeshPart") then
				if GROUND[p.Name] and p.Material ~= M.Neon then
					Dress.set(p, GROUND[p.Name])
					n += 1
				elseif p.Name == "Lawn" then
					p.Material = M.Grass
					n += 1
				end
			end
			if i % 8000 == 0 then
				task.wait()
			end
		end
	end
	return n .. " ground parts"
end

-- Splitting baked layers ------------------------------------------------------------------------------------------------

-- Rebuilds a kit model's trim layer in two parts: faces for which take(face centre, normal, area, colour) holds go to `layer`.
local function split(builder, name, MK, layer, choose)
	local K = builder.build(name, MK)
	local trim = K.layers.trim
	local info = {}
	for i, f in trim.faces do
		local a, b, c = trim.verts[f[1]], trim.verts[f[2]], trim.verts[f[3]]
		local cross = (b - a):Cross(c - a)
		local area = cross.Magnitude / 2
		info[i] = { mid = (a + b + c) / 3, normal = if area > 1e-6 then cross.Unit else Vector3.yAxis, area = area, color = f[4]:ToHex() }
	end
	local take = choose(info)
	local out = MK.new(name .. "__part")
	out.collide = { trim = K.collide and K.collide.trim, [layer] = K.collide and K.collide.trim }
	out:layer("trim")
	out:layer(layer)
	local moved = 0
	for i, f in trim.faces do
		local l = if take(info[i]) then out.layers[layer] else out.layers.trim
		moved += if l == out.layers[layer] then 1 else 0
		local ids = {}
		for k = 1, 3 do
			table.insert(l.verts, trim.verts[f[k]])
			ids[k] = #l.verts
		end
		table.insert(l.faces, { ids[1], ids[2], ids[3], f[4] })
	end
	if moved == 0 then
		return nil
	end
	local made = out:finish()
	local target = Kit[name]
	for _, l in { "trim", layer } do
		local old, new = target:FindFirstChild(l), made:FindFirstChild(l)
		if old then
			old:Destroy()
		end
		if new then
			new.Parent = target
		end
	end
	made:Destroy()
	return moved
end

local function pool(jobs)
	local done, bad, busy = {}, {}, 4
	for _ = 1, 4 do
		task.spawn(function()
			while #jobs > 0 do
				local job = table.remove(jobs)
				local ok, r = pcall(job[2])
				table.insert(if ok then done else bad, `{job[1]} {r}`)
			end
			busy -= 1
		end)
	end
	while busy > 0 do
		task.wait(0.3)
	end
	return `{#done} done ({table.concat(done, ", ")}); failed: {table.concat(bad, " | ")}`
end

-- Sloped roof faces of the houses, the old town, the church and the barns become a layer of their own.
function Dress.roofs(MK, builders)
	local jobs = {}
	for _, b in builders do
		for _, name in b.List do
			local kit = Kit:FindFirstChild(name)
			if kit and not kit:FindFirstChild("roof") and (string.find(name, "^HS_") or string.find(name, "^OT_%d") or name == "OT_Church" or name == "OT_Hotel" or name == "OT_Tower" or name == "FM_Barn" or name == "FM_Stable" or name == "FM_Yard" or name == "NB_Church") then
				table.insert(jobs, { name, function()
					return split(b, name, MK, "roof", function()
						return function(f)
							return f.normal.Y > 0.25 and f.normal.Y < 0.985 and f.area > 7 and f.mid.Y > 6
						end
					end)
				end })
			end
		end
	end
	return pool(jobs)
end

-- The two colours that cover most of a landmark's upright faces become its `wall` layer.
function Dress.walls(MK, heroes)
	local jobs = {}
	for name in HERO do
		local kit = Kit:FindFirstChild(name)
		if kit and not kit:FindFirstChild("wall") then
			table.insert(jobs, { name, function()
				return split(heroes, name, MK, "wall", function(info)
					local sum = {}
					for _, f in info do
						if math.abs(f.normal.Y) < 0.2 and f.area > 12 then
							sum[f.color] = (sum[f.color] or 0) + f.area
						end
					end
					local list = {}
					for c, a in sum do
						table.insert(list, { c, a })
					end
					table.sort(list, function(a, b)
						return a[2] > b[2]
					end)
					local pick = {}
					for i = 1, math.min(2, #list) do
						pick[list[i][1]] = true
					end
					return function(f)
						return pick[f.color] and math.abs(f.normal.Y) < 0.2 and f.area > 12
					end
				end)
			end })
		end
	end
	return pool(jobs)
end

return Dress
