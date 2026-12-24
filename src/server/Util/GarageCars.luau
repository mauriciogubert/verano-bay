--!strict
-- What the garages need to know about a car in the world: whose it is, what color, how worn, in which bay it stands.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Garage = require(ReplicatedStorage.Shared.Logic.Garage)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)

local GarageCars = {}

function GarageCars.spec(model: Model): Vehicles.VehicleSpec?
	local id = model:GetAttribute("VehicleId")
	return if type(id) == "string" then Vehicles[id] else nil
end

function GarageCars.read(model: Model, spec: Vehicles.VehicleSpec): Garage.Car
	local owner = model:GetAttribute("OwnerUserId")
	return {
		class = spec.class,
		bike = spec.bike == true,
		ai = model:GetAttribute("AI") == true or model:GetAttribute("RideFor") ~= nil,
		wreck = model:GetAttribute("Wreck") == true or ((model:GetAttribute("Health") :: number?) or 1) <= 0,
		law = model:GetAttribute("PoliceUnit") ~= nil
			or model:GetAttribute("PoliceCruiser") ~= nil
			or model:GetAttribute("Army") ~= nil,
		story = model:GetAttribute("HeistCar") ~= nil,
		personal = model:GetAttribute("PersonalCar") == true,
		owner = if type(owner) == "number" then owner else nil,
	}
end

function GarageCars.condition(model: Model): number
	local most = (model:GetAttribute("MaxHealth") :: number?) or 1
	return ((model:GetAttribute("Health") :: number?) or most) / math.max(1, most)
end

-- What its paint is called now, whoever sprayed it.
function GarageCars.color(model: Model, spec: Vehicles.VehicleSpec): string
	local skin = model:FindFirstChild("Skin")
	for _, part in if skin then skin:GetDescendants() else {} do
		if part:IsA("BasePart") and part:GetAttribute("Paint") == true then
			return Garage.colorName(part.Color)
		end
	end
	local paint = (skin and skin:FindFirstChild("Paint")) or model:FindFirstChild("Hull")
	return Garage.colorName(if paint and paint:IsA("BasePart") then paint.Color else spec.color)
end

-- How fast it goes along the ground. Up and down do not count: a car standing on its springs is never quite still.
function GarageCars.speed(root: BasePart): number
	local v = root.AssemblyLinearVelocity
	return Vector2.new(v.X, v.Z).Magnitude
end

-- The bay with this tag that a car at pos stands in.
function GarageCars.bayAt(tag: string, pos: Vector3): BasePart?
	for _, bay in CollectionService:GetTagged(tag) do
		if bay:IsA("BasePart") and Garage.inBay(bay.CFrame:PointToObjectSpace(pos), bay.Size) then
			return bay
		end
	end
	return nil
end

function GarageCars.sameCrew(a: Player, b: Player): boolean
	local crew = a:GetAttribute("Crew")
	return type(crew) == "string" and crew ~= "" and b:GetAttribute("Crew") == crew
end

-- A prompt on the car itself, on a key of its own: the doors have E. Only the player it is for sees it, and with crew
-- their crew too (GarageController hides it from the rest); what is behind it has to check who pressed it.
function GarageCars.prompt(model: Model, action: string, object: string, userId: number, crew: boolean): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "GaragePrompt"
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.ActionText = action
	prompt.ObjectText = object
	prompt.HoldDuration = 0.9
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("For", userId)
	prompt:SetAttribute("ForCrew", crew)
	CollectionService:AddTag(prompt, "GaragePrompt")
	prompt.Parent = model.PrimaryPart
	return prompt
end

-- May this player use such a prompt right now? Near the car, on their feet, and not one of the police.
function GarageCars.mayUse(player: Player, model: Model): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local car = model.PrimaryPart
	if car == nil or root == nil or not root:IsA("BasePart") or humanoid == nil or humanoid.Health <= 0 then
		return false
	end
	return (root.Position - car.Position).Magnitude < 20
		and player:GetAttribute("Downed") ~= true
		and player:GetAttribute("Jailed") ~= true
		and player:GetAttribute("Police") ~= true
end

return GarageCars
