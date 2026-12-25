--!strict
-- Puts a car's looks on it: paint, finish, glass, neon under the sills, a spoiler. (Wheels are drawn by each client:
-- VehicleFxController reads the same attribute.) The server does it for everybody; a garage's preview does it on one
-- screen with its own holder name.

local CarMods = require("../Logic/CarMods")
local Graybox = require("./Graybox")
local Vehicles = require("../Config/Vehicles")

local Mods = {}

local CARBON = Color3.fromRGB(28, 29, 33)

local function stock(part: BasePart)
	if part:GetAttribute("StockColor") == nil then
		part:SetAttribute("StockColor", part.Color)
		part:SetAttribute("StockSee", part.Transparency)
	end
end

local function piece(
	holder: Model,
	root: BasePart,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	part.CastShadow = material ~= Enum.Material.Neon
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.CFrame = root.CFrame * cf
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = root, part, cf
	weld.Parent = part
	part.Parent = holder
	return part
end

local function neon(holder: Model, root: BasePart, spec: Vehicles.VehicleSpec, ground: number, color: Color3)
	local w, l = spec.size.X - 1, spec.wheelbase - spec.wheelRadius * 2 - 0.3
	local y = ground + 0.62
	for _, side in { -1, 1 } do
		piece(holder, root, Vector3.new(0.14, 0.14, l), CFrame.new(side * w / 2, y, 0), color, Enum.Material.Neon)
	end
	for _, side in { -1, 1 } do
		piece(
			holder,
			root,
			Vector3.new(w * 0.7, 0.14, 0.14),
			CFrame.new(0, y, side * (spec.size.Z / 2 - 1.3)),
			color,
			Enum.Material.Neon
		)
	end
	local middle = piece(holder, root, Vector3.new(w * 0.6, 0.05, l), CFrame.new(0, y, 0), color)
	middle.Transparency = 1
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 170
	light.Range = 11
	light.Brightness = 6
	light.Color = color
	light.Parent = middle
	local spill = Instance.new("PointLight")
	spill.Range = 10
	spill.Brightness = 1.6
	spill.Color = color
	spill.Parent = middle
end

local function spoiler(
	holder: Model,
	root: BasePart,
	skin: Model,
	spec: Vehicles.VehicleSpec,
	ground: number,
	kind: string,
	paint: Color3
)
	local deckY, deckZ = skin:GetAttribute("DeckY"), skin:GetAttribute("DeckZ")
	if type(deckY) ~= "number" or type(deckZ) ~= "number" then
		deckY, deckZ = spec.size.Y * 0.62, spec.size.Z / 2 - 0.9
	end
	local w = spec.size.X
	local at = CFrame.new(0, ground + (deckY :: number), deckZ :: number)
	if kind == "Lip" then
		piece(
			holder,
			root,
			Vector3.new(w * 0.76, 0.12, 0.6),
			at * CFrame.new(0, 0.12, 0.1) * CFrame.Angles(math.rad(14), 0, 0),
			paint
		)
	elseif kind == "Duck" then
		piece(
			holder,
			root,
			Vector3.new(w * 0.78, 0.16, 1),
			at * CFrame.new(0, 0.22, 0.12) * CFrame.Angles(math.rad(27), 0, 0),
			paint
		)
		piece(holder, root, Vector3.new(w * 0.78, 0.36, 0.16), at * CFrame.new(0, 0.2, 0.52), CARBON)
	elseif kind == "Street" then
		for _, side in { -1, 1 } do
			piece(holder, root, Vector3.new(0.18, 0.72, 0.55), at * CFrame.new(side * w * 0.27, 0.34, 0.05), paint)
		end
		piece(
			holder,
			root,
			Vector3.new(w * 0.8, 0.14, 0.95),
			at * CFrame.new(0, 0.74, 0.18) * CFrame.Angles(math.rad(7), 0, 0),
			paint
		)
	elseif kind == "GT" then
		for _, side in { -1, 1 } do
			piece(
				holder,
				root,
				Vector3.new(0.12, 1.45, 0.4),
				at * CFrame.new(side * w * 0.2, 0.68, 0.05) * CFrame.Angles(math.rad(-9), 0, 0),
				CARBON
			)
			piece(holder, root, Vector3.new(0.12, 0.62, 1.25), at * CFrame.new(side * w * 0.46, 1.36, 0.25), CARBON)
		end
		piece(
			holder,
			root,
			Vector3.new(w * 0.92, 0.14, 1.05),
			at * CFrame.new(0, 1.42, 0.22) * CFrame.Angles(math.rad(9), 0, 0),
			CARBON
		)
		piece(
			holder,
			root,
			Vector3.new(w * 0.92, 0.1, 0.34),
			at * CFrame.new(0, 1.68, 0.74) * CFrame.Angles(math.rad(24), 0, 0),
			paint
		)
	end
end

-- Only the spoiler, for a picture of it. The root stands still; the deck is at its origin.
function Mods.wing(holder: Model, spec: Vehicles.VehicleSpec, kind: string, paint: Color3)
	local root = Instance.new("Part")
	root.Transparency = 1
	root.Parent = holder
	local bare = Instance.new("Model")
	bare:SetAttribute("DeckY", 0)
	bare:SetAttribute("DeckZ", 0)
	spoiler(holder, root, bare, spec, 0, kind, paint)
end

function Mods.apply(model: Model, mods: CarMods.Mods, holderName: string?)
	local id = model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	local root = model.PrimaryPart
	local skin = model:FindFirstChild("Skin")
	if spec == nil or root == nil or skin == nil or not skin:IsA("Model") then
		return
	end
	local paint = CarMods.find("paint", mods.paint)
	local finish = CarMods.find("finish", mods.finish)
	local tint = CarMods.find("tint", mods.tint)
	local body = spec.color
	for _, part in skin:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		if part:GetAttribute("Paint") == true then
			stock(part)
			local color = if mods.paint == "Stock" then part:GetAttribute("StockColor") :: Color3 else paint.color
			part.Color, part.Material, part.Reflectance = color, finish.material, finish.shine
			body = color
		elseif part.Name == "Glass" then
			stock(part)
			if mods.tint == "Stock" then
				part.Color = part:GetAttribute("StockColor") :: Color3
				part.Transparency = part:GetAttribute("StockSee") :: number
			else
				part.Color, part.Transparency = tint.color, tint.see
			end
		end
	end
	local name = holderName or "ModParts"
	local old = model:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	if spec.bike or (mods.neon == "Stock" and mods.spoiler == "Stock") then
		return
	end
	local holder = Instance.new("Model")
	holder.Name = name
	local ground = -Graybox.rideHeight(spec)
	if mods.neon ~= "Stock" then
		neon(holder, root, spec, ground, CarMods.find("neon", mods.neon).color)
	end
	if mods.spoiler ~= "Stock" then
		spoiler(holder, root, skin, spec, ground, mods.spoiler, body)
	end
	holder.Parent = model
end

return Mods
