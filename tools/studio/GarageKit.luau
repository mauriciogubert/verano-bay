-- Studio tool: a garage to drive into, used by BuildGarages and BuildSafeGarages. Built from plain parts, because its
-- walls have to go one by one when the mod shop's camera looks in.
--   M.room(parent, name, at, o) -> the Model.   at: the middle of the opening, on the floor; outside is -Z.
--   o = { wide, high, deep (outside measures along Z), wall, door = { w, h }, foot, tag, label, shutter, body, trim,
--         left, right (false: the neighbour's wall does), sign = { text, ink }, board (a big character over the door) }
-- Inside the Model, by name: Front, Left, Right, Back, Roof, Floor (each a Model of parts), Shutter (tag AutoShutter,
-- attributes Deep and Foot: Block is solid, the Slats are drawn; GarageDoorService and GarageController) and the part
-- Bay (tag o.tag, attribute Label): the floor a car has to stand on.
local CollectionService = game:GetService("CollectionService")
local V, CF = Vector3.new, CFrame.new
local M = {}

local FRONT = 0.5 -- how thick the front wall is
local PLATE = 3 -- how far the floor reaches down, over low ground

local function group(parent, name)
	local g = Instance.new("Model")
	g.Name = name
	g.Parent = parent
	return g
end
M.group = group

function M.part(parent, name, size, cf, color, material)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, cf
	p.Color = Color3.fromHex(color)
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored, p.CanTouch = true, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Drawn only: nothing bumps into it.
function M.thin(p)
	p.CanCollide, p.CanQuery, p.CastShadow = false, false, false
	return p
end

-- Lit writing on one side of a part.
function M.text(part, face, text, ink, stretch)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 28
	gui.LightInfluence = 0
	gui.Brightness = 2.2
	gui.MaxDistance = 900
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.Size = UDim2.fromScale(stretch or 0.92, stretch or 0.8)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.GothamBlack
	t.Text = text
	t.TextScaled = true
	t.TextColor3 = Color3.fromHex(ink)
	t.Parent = gui
	gui.Parent = part
end

local function shutter(room, at, o)
	local w, h = o.door[1], o.door[2]
	local door = Instance.new("Model")
	door.Name = "Shutter"
	door:SetAttribute("Deep", o.deep)
	door:SetAttribute("Foot", o.foot == true)
	local z = FRONT + 0.3
	local block = M.part(door, "Block", V(w + 0.6, h, 0.5), at * CF(0, h / 2, z), "#000000")
	block.Transparency = 1
	block.CastShadow = false
	local rows = math.ceil(h / 0.95)
	local each = h / rows
	for row = 1, rows do
		local color = if row == 1 then o.trim else o.shutter
		local where = at * CF(0, (row - 0.5) * each, z)
		local slat = M.thin(M.part(door, "Slat", V(w + 0.6, each - 0.06, 0.24), where, color, Enum.Material.Metal))
		slat.CastShadow = true
		slat.Reflectance = 0.06
		slat:SetAttribute("Row", row)
	end
	door.PrimaryPart = block
	CollectionService:AddTag(door, "AutoShutter")
	door.Parent = room
end

function M.room(parent, name, at, o)
	local room = Instance.new("Model")
	room.Name = name
	room.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local W, H, D, T = o.wide, o.high, o.deep, o.wall
	local w, h = o.door[1], o.door[2]
	local inX0 = -W / 2 + T
	local inX1 = W / 2 - T
	local concrete, neon = Enum.Material.Concrete, Enum.Material.Neon

	local front = group(room, "Front")
	-- Where a wall is the neighbour's, this room ends at its inside.
	local x0 = if o.left == false then inX0 else -W / 2
	local x1 = if o.right == false then inX1 else W / 2
	for _, s in { -1, 1 } do
		local jamb = (if s < 0 then -x0 else x1) - w / 2
		M.part(front, "Jamb", V(jamb, H, FRONT), at * CF(s * (w + jamb) / 2, H / 2, FRONT / 2), o.body, concrete)
		M.thin(M.part(front, "Trim", V(0.3, h, 0.12), at * CF(s * (w / 2 + 0.15), h / 2, -0.05), o.trim, neon))
	end
	M.part(front, "Header", V(w, H - h, FRONT), at * CF(0, (H + h) / 2, FRONT / 2), o.body, concrete)
	M.thin(M.part(front, "Trim", V(w + 0.6, 0.3, 0.12), at * CF(0, h + 0.15, -0.05), o.trim, neon))
	if o.sign then
		local board = M.thin(M.part(front, "Sign", V(w, 1.7, 0.3), at * CF(0, H + 0.75, 0.1), "#15171b"))
		M.text(board, Enum.NormalId.Front, o.sign[1], o.sign[2])
	end
	if o.board then
		local board = M.thin(M.part(front, "Board", V(4.4, 4.4, 0.5), at * CF(0, H + 2.1, 0.1), "#15171b"))
		M.text(board, Enum.NormalId.Front, o.board, o.trim, 1)
		M.text(board, Enum.NormalId.Back, o.board, o.trim, 1)
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness = Color3.fromHex(o.trim), 22, 1.6
		lamp.Parent = board
	end

	for _, side in { { "Left", -1, o.left }, { "Right", 1, o.right } } do
		if side[3] ~= false then
			local g = group(room, side[1])
			local x = side[2] * (W - T) / 2
			M.part(g, "Wall", V(T, H, D - FRONT), at * CF(x, H / 2, (D + FRONT) / 2), o.body, concrete)
			local inner = x - side[2] * (T / 2 + 0.03)
			M.thin(M.part(g, "Skirt", V(0.08, 1.2, D - 1), at * CF(inner, 0.6, D / 2 + 0.3), o.trim))
		end
	end
	local back = group(room, "Back")
	M.part(back, "Wall", V(W - 2 * T, H, T), at * CF(0, H / 2, D - T / 2), o.body, concrete)
	M.thin(M.part(back, "Skirt", V(W - 2 * T, 1.2, 0.08), at * CF(0, 0.6, D - T - 0.03), o.trim))

	local roof = group(room, "Roof")
	M.part(roof, "Roof", V(x1 - x0, 0.5, D), at * CF((x0 + x1) / 2, H + 0.25, D / 2), "#3a3d42", concrete)
	for z = 6, D - 4, 11 do
		local tube = M.thin(M.part(roof, "Lamp", V(w * 0.7, 0.16, 0.6), at * CF(0, H - 0.1, z), "#fff4dc", neon))
		local lamp = Instance.new("PointLight")
		lamp.Color, lamp.Range, lamp.Brightness = Color3.fromRGB(255, 240, 214), 20, 0.9
		lamp.Parent = tube
	end

	local floor = group(room, "Floor")
	M.part(floor, "Floor", V(x1 - x0, PLATE, D), at * CF((x0 + x1) / 2, -PLATE / 2, D / 2), "#6c6f74", concrete)
	for _, x in { inX0 + 1, inX1 - 1 } do
		M.thin(M.part(floor, "Line", V(0.24, 0.04, D - 4), at * CF(x, 0.02, D / 2 + 0.6), o.trim))
	end

	shutter(room, at, o)

	-- From behind the shutter to the back wall.
	local z0, z1 = FRONT + 0.7, D - T
	local bay = M.thin(M.part(room, "Bay", V(W - 2 * T, 8, z1 - z0), at * CF(0, 4, (z0 + z1) / 2), "#ffffff"))
	bay.Transparency = 1
	bay:SetAttribute("Label", o.label)
	CollectionService:AddTag(bay, o.tag)
	room.PrimaryPart = bay
	room.Parent = parent
	return room
end

-- What stands in a box: { [the outermost Model or the part itself]: true }. skip: instances that don't count; ignore:
-- the name of a model that doesn't either. Road markings (RD_*) never do, their boxes are bigger than they are.
function M.standing(cf, size, skip, ignore)
	local over = OverlapParams.new()
	over.FilterDescendantsInstances = skip
	local found = {}
	for _, part in workspace:GetPartBoundsInBox(cf, size, over) do
		local thing = part
		local up = part.Parent
		if up and (string.sub(up.Name, 1, 3) == "RD_" or up.Name == ignore) then
			continue
		end
		while up and up:IsA("Model") and up ~= workspace do
			-- A whole block, a row of houses: the thing in it counts, not all of it.
			if up:GetExtentsSize().Magnitude > 60 then
				break
			end
			thing, up = up, up.Parent
		end
		found[thing] = true
	end
	return found
end

-- "car" (a ParkedCar copy) and "prop" (a bench, a bin, a bike rack) may be cleared out of a driveway; a "fixed" thing
-- (a tree, a lamp, a hydrant, a building) stays.
local FIXED = { "tree", "palm", "oak", "pine", "lamp", "light", "signal", "hydrant", "pole", "stop", "atm", "sign" }
function M.kindOf(thing)
	if CollectionService:HasTag(thing, "ParkedCar") then
		return "car"
	end
	local name = string.lower(thing.Name)
	for _, word in FIXED do
		if string.find(name, word, 1, true) then
			return "fixed"
		end
	end
	local size = if thing:IsA("Model") then thing:GetExtentsSize() else thing.Size
	if #CollectionService:GetTags(thing) > 0 or size.Magnitude > 14 then
		return "fixed"
	end
	return "prop"
end

-- Trees and bushes that stand in this box. They cannot be bumped into or found by M.standing, so they go by position.
function M.plants(cf, size)
	local out = {}
	for _, thing in game:GetService("Workspace").Map:GetDescendants() do
		if not string.match(thing.Name, "^TR_") or not (thing:IsA("Model") or thing:IsA("BasePart")) then
			continue
		end
		local p = cf:PointToObjectSpace(thing:GetPivot().Position)
		if math.abs(p.X) < size.X / 2 and math.abs(p.Y) < size.Y / 2 and math.abs(p.Z) < size.Z / 2 then
			table.insert(out, thing)
		end
	end
	return out
end

-- What has to make room is kept in ServerStorage.SetAside (attribute From: where it stood), not thrown away.
function M.setAside(thing: Instance)
	local store = game:GetService("ServerStorage")
	local aside = store:FindFirstChild("SetAside")
	if aside == nil then
		aside = Instance.new("Folder")
		aside.Name = "SetAside"
		aside.Parent = store
	end
	thing:SetAttribute("From", (thing.Parent :: Instance):GetFullName())
	thing.Parent = aside
end

return M
