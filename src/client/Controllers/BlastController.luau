--!strict
-- Explosions the server tells of (cars, helicopters, tank shells): the picture, the sound, and this client's own crowd.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Explosion = require(ReplicatedStorage.Shared.Fx.Explosion)
local Guns = require(ReplicatedStorage.Shared.Config.Sounds.Guns)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Voxel = require(ReplicatedStorage.Shared.Fx.Voxel)
local AmbientCrowd = require(script.Parent.AmbientCrowdController)

local BlastController = {}

local PUFF_EVERY = 5 -- studs between the puffs of a rocket's trail

local function rocket(from: Vector3, to: Vector3, seconds: number)
	local body = Instance.new("Part")
	body.Name = "Rocket"
	body.Size = Vector3.new(0.45, 0.45, 2.2)
	body.Color = Color3.fromRGB(92, 102, 66)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch, body.CastShadow = true, false, false, false, false
	local flame = Instance.new("PointLight")
	flame.Color, flame.Range, flame.Brightness = Color3.fromRGB(255, 170, 80), 18, 4
	flame.Parent = body
	body.CFrame = CFrame.lookAt(from, to)
	body.Parent = Workspace.CurrentCamera
	Voxel.puff(from, 3, 6)
	local hiss = Sfx.loop(Guns.rocket, body)
	local started, puffed = os.clock(), 0
	local length = (to - from).Magnitude
	while true do
		local k = (os.clock() - started) / math.max(seconds, 0.01)
		if k >= 1 then
			break
		end
		local at = from:Lerp(to, k)
		body.CFrame = CFrame.lookAt(at, to)
		if k * length - puffed > PUFF_EVERY then
			puffed = k * length
			Voxel.puff(at - (to - from).Unit * 1.6, 1.6, 3)
		end
		RunService.PreRender:Wait()
	end
	hiss:stop()
	body:Destroy()
end

function BlastController:Start()
	Net.onClientEvent("BlastFx", function(pos: any, radius: any, mine: any)
		if typeof(pos) ~= "Vector3" or type(radius) ~= "number" then
			return
		end
		Explosion.play(pos, radius)
		AmbientCrowd:Blast(pos, radius, mine ~= true)
	end)
	Net.onClientEvent("RocketFx", function(from: any, to: any, seconds: any)
		if typeof(from) == "Vector3" and typeof(to) == "Vector3" and type(seconds) == "number" and from ~= to then
			task.spawn(rocket, from, to, seconds)
		end
	end)
	-- A blast next to the car this player drives.
	Net.onClientEvent("CarThrown", function(car: any, velocity: any, spin: any)
		local root = typeof(car) == "Instance" and car:IsA("Model") and car.PrimaryPart
		if root and typeof(velocity) == "Vector3" and type(spin) == "number" then
			Sfx.play(Guns.carThrown, root.Position)
			root.AssemblyLinearVelocity += velocity
			root.AssemblyAngularVelocity += Vector3.new(
				math.random() * 2 - 1,
				math.random() - 0.5,
				math.random() * 2 - 1
			) * spin
		end
	end)
end

return BlastController
