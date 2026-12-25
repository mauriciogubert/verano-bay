--!strict
-- Wheel meshes for cars (ReplicatedStorage.Assets.Wheels, made by Tools.Kit_Cars), scaled to a car's wheel radius and
-- lying along X. Falls back to a plain cylinder when the meshes are missing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarMods = require("../Logic/CarMods")
local Vehicles = require("../Config/Vehicles")

local Wheels = {}

local WIDTH = 0.95 -- studs, at a wheel radius of 1.2

-- mods: other rims from a garage.
function Wheels.make(spec: Vehicles.VehicleSpec, mods: CarMods.Mods?): BasePart
	local kind = if spec.bike
		then "WheelBike"
		elseif mods and mods.wheels ~= "Stock" then mods.wheels
		elseif spec.wheel then spec.wheel
		elseif spec.size.Y > 6 then "WheelTruck"
		else "WheelSport"
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Wheels")
	local template = folder and folder:FindFirstChild(kind)
	local wheel: BasePart
	if template and template:IsA("MeshPart") then
		wheel = template:Clone()
		local width = if spec.bike then template.Size.X else WIDTH * math.max(1, spec.wheelRadius / 1.2)
		-- The mesh is a polygon a little inside its circle: size it so that its corners reach the wheel radius.
		wheel.Size = Vector3.new(width, spec.wheelRadius * 2, spec.wheelRadius * 2)
		if mods and mods.rims ~= "Stock" then
			wheel.Color = CarMods.find("rims", mods.rims).color
		end
	else
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(0.9, spec.wheelRadius * 2, spec.wheelRadius * 2)
		part.Color = Color3.fromRGB(25, 25, 28)
		part.Material = Enum.Material.SmoothPlastic
		wheel = part
	end
	wheel.CanCollide = false
	wheel.CanQuery = false
	wheel.CanTouch = false
	wheel.Massless = true
	return wheel
end

return Wheels
