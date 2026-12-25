--!strict
-- Client: the picture of an item. Weapons and worn gear are drawn from their real models (Assets.Weapons, Assets.Gear),
-- everything else from its icon in Config/Art.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Items = require(ReplicatedStorage.Shared.Config.Items)

local ItemPicture = {}

local FOV = 8
-- Where each part of worn gear sits on an R6 body, seen from its middle.
local AT: { [string]: Vector3 } = {
	head = Vector3.new(0, 1.6, 0),
	torso = Vector3.zero,
	arms = Vector3.new(1.5, 0, 0),
	legs = Vector3.new(0.5, -2, 0),
}

-- The item as a model of its own, standing at the origin; nil when it has none.
function ItemPicture.model(id: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local gun = assets and assets:FindFirstChild("Weapons") and (assets :: any).Weapons:FindFirstChild(id)
	local gear = assets and assets:FindFirstChild("Gear") and (assets :: any).Gear:FindFirstChild(id)
	if gun == nil and gear == nil then
		return nil
	end
	local model = Instance.new("Model")
	local groups = if gun then { gun } else gear:GetChildren()
	for _, group in groups do
		local at = if gun then Vector3.zero else AT[group.Name]
		local pair = gun == nil and (group.Name == "legs" or (group.Name == "arms" and #groups > 1))
		for _, side in if pair then { 1, -1 } else { 1 } do
			for _, part in group:GetChildren() do
				if part:IsA("BasePart") then
					local copy = part:Clone()
					copy.Anchored = true
					copy.CFrame = CFrame.new(at.X * side, at.Y, 0) * group.WorldPivot:ToObjectSpace(part.CFrame)
					copy.Parent = model
				end
			end
		end
	end
	return model
end

-- From where an item looks best.
local function angle(id: string): CFrame
	local def = Items.list[id]
	if def ~= nil and def.kind == "gear" then
		local turn = if def.slot == "arms" then 385 elseif def.slot == "hands" then 210 else 206
		return CFrame.Angles(0, math.rad(turn), 0) * CFrame.Angles(math.rad(-10), 0, 0)
	end
	return CFrame.Angles(0, math.rad(if id == "FRAG" then -60 else -72), 0) * CFrame.Angles(math.rad(-9), 0, 0)
end

-- How far the camera must stand to see all of a box, looking along `dir`.
local function fit(cf: CFrame, size: Vector3, dir: CFrame, aspect: number): number
	local w, h = 0, 0
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				local corner = dir:VectorToObjectSpace(cf:VectorToWorldSpace(size * Vector3.new(x, y, z) / 2))
				w, h = math.max(w, math.abs(corner.X)), math.max(h, math.abs(corner.Y))
			end
		end
	end
	return math.max(w / aspect, h) * 1.04 / math.tan(math.rad(FOV / 2))
end

-- A ViewportFrame of an item's model. `turn` (degrees) swings the camera around it.
function ItemPicture.view(id: string, aspect: number?): (ViewportFrame?, ((turn: number) -> ())?)
	local model = ItemPicture.model(id)
	if model == nil then
		return nil, nil
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "Picture3D"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(158, 160, 170)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	model.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = FOV
	local cf, size = model:GetBoundingBox()
	local best = angle(id)
	local base = fit(cf, size, best, aspect or 1)
	local wide = fit(cf, Vector3.new(math.max(size.X, size.Z), size.Y, math.max(size.X, size.Z)), best, aspect or 1)
	local function turn(degrees: number)
		local dir = CFrame.Angles(0, math.rad(degrees), 0) * best
		camera.CFrame = CFrame.new(cf.Position) * dir * CFrame.new(0, 0, if degrees == 0 then base else wide)
		view.LightDirection = dir:VectorToWorldSpace(Vector3.new(0.45, -0.8, -0.6))
	end
	turn(0)
	camera.Parent = view
	view.CurrentCamera = camera
	return view, turn
end

-- Fills an ImageLabel or ImageButton with an item's picture; nil empties it.
function ItemPicture.set(label: any, id: string?)
	if label:GetAttribute("Item") == id then
		return
	end
	label:SetAttribute("Item", id)
	local old = label:FindFirstChild("Picture3D")
	if old then
		old:Destroy()
	end
	Art.set(label, nil)
	if id == nil then
		return
	end
	local view = ItemPicture.view(id)
	if view then
		view.ZIndex = label.ZIndex
		view.Parent = label
	else
		local def = Items.list[id]
		Art.set(label, Art.items[if def then def.icon else id])
	end
end

return ItemPicture
