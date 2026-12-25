--!strict
-- Turns the rotors and propellers of aircraft on this screen, and opens the glow of a jet's engine. The parts are in the
-- skins (Tools.BuildAircraft) with an attribute Spin: "rotor" (about the mast), "tail" (about the axle across), "blur" (a
-- propeller's disc, seen only while it turns) or "burner" (a jet's flame).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local VehicleController = require(script.Parent.VehicleController)

local NEAR = 900 -- studs
local ROTOR, TAIL = 27, 38 -- radians/s at full speed

type Piece = { weld: Weld, part: BasePart, rest: CFrame, spin: string }
type Craft = { root: BasePart, pieces: { Piece }, turn: number, angle: number, plane: boolean }

local AircraftController = {}
local crafts: { [Model]: Craft } = {}

local function add(model: Model)
	local id = model:GetAttribute("VehicleId")
	local spec = if type(id) == "string" then Vehicles[id] else nil
	local air = if spec then spec.air else nil
	if air == nil then
		return
	end
	local skin, root = model:WaitForChild("Skin", 10), model.PrimaryPart
	if skin == nil or root == nil then
		return
	end
	local craft: Craft = { root = root, pieces = {}, turn = 0, angle = 0, plane = air.kind == "plane" }
	local function take(part: Instance)
		local spin = part:GetAttribute("Spin")
		local weld = part:WaitForChild("SkinWeld", 5)
		if type(spin) == "string" and part:IsA("BasePart") and weld and weld:IsA("Weld") then
			table.insert(craft.pieces, { weld = weld, part = part, rest = weld.C0, spin = spin })
		end
	end
	for _, part in skin:GetDescendants() do
		if part:GetAttribute("Spin") ~= nil then
			take(part)
		end
	end
	if model.Parent then
		crafts[model] = craft
	end
end

local function draw(model: Model, craft: Craft, dt: number)
	local health = model:GetAttribute("Health")
	local works = model:GetAttribute("Wreck") ~= true and not (type(health) == "number" and health <= 0)
	local on = works and type(model:GetAttribute("DriverUserId")) == "number"
	local mine, chassis = VehicleController:GetActive()
	if mine == model and chassis then
		-- A plane's propeller turns with the throttle shut, too.
		craft.turn = math.max(chassis.power, if works and craft.plane then 0.35 else 0)
	else
		craft.turn = math.clamp(craft.turn + (if on then 0.4 else -0.3) * dt, 0, 1)
	end
	craft.angle += dt * craft.turn
	for _, piece in craft.pieces do
		local rest = piece.rest
		if piece.spin == "rotor" then
			piece.weld.C0 = CFrame.new(rest.Position) * CFrame.Angles(0, craft.angle * ROTOR, 0) * rest.Rotation
		elseif piece.spin == "tail" then
			piece.weld.C0 = CFrame.new(rest.Position) * CFrame.Angles(craft.angle * TAIL, 0, 0) * rest.Rotation
		elseif piece.spin == "blur" then
			piece.part.LocalTransparencyModifier = if craft.turn > 0.05 then 0 else 1
		else
			piece.part.LocalTransparencyModifier = 1 - math.clamp((craft.turn - 0.4) * 1.6, 0, 1)
		end
	end
end

function AircraftController:Init() end

function AircraftController:Start()
	local folder = Workspace:WaitForChild("Vehicles")
	local function came(inst: Instance)
		if inst:IsA("Model") then
			task.spawn(add, inst)
		end
	end
	folder.ChildAdded:Connect(came)
	folder.ChildRemoved:Connect(function(inst)
		crafts[inst :: Model] = nil
	end)
	for _, inst in folder:GetChildren() do
		came(inst)
	end
	RunService.PreRender:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		for model, craft in crafts do
			if craft.root.Parent == nil then
				crafts[model] = nil
			elseif (craft.root.Position - camera.CFrame.Position).Magnitude < NEAR then
				draw(model, craft, dt)
			end
		end
	end)
end

return AircraftController
