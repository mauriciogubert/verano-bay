--!strict
-- Explosion.play(pos, radius?, quiet?): a blast. The picture is Fx.Voxel (little cubes); this adds the sound (not when
-- quiet: the caller has its own) and the shake of the camera for whoever stands near. Client only. The shake moves
-- only the camera, after the camera scripts (the default camera rebuilds its position every frame, so nothing is left
-- behind).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Voxel = require(script.Parent.Voxel)
local Guns = require(script.Parent.Parent.Config.Sounds.Guns)
local Sfx = require(script.Parent.Parent.Util.Sfx)

local GRENADE = 12 -- studs: the radius a blast has unless told otherwise
local BIG = 20 -- studs: a wider blast than this sounds like a car going up, not a grenade
local FAR = 220 -- studs from the camera: beyond this only the dull boom arrives
local SHAKE_STEP = "ExplosionShake"

local Explosion = {}

local rng = Random.new()
local shakeUntil, shakeSpan, shakeAmp = 0, 0.3, 0
local shakeBound = false

local function shakeStep(_dt: number)
	local camera = Workspace.CurrentCamera
	local left = shakeUntil - os.clock()
	if left <= 0 or camera == nil then
		RunService:UnbindFromRenderStep(SHAKE_STEP)
		shakeBound = false
		return
	end
	local a = shakeAmp * left / shakeSpan
	camera.CFrame = camera.CFrame
		* CFrame.new((rng:NextNumber() * 2 - 1) * a, (rng:NextNumber() * 2 - 1) * a, 0)
		* CFrame.Angles(0, 0, (rng:NextNumber() * 2 - 1) * a * 0.02)
end

local function shake(pos: Vector3, radius: number)
	local character = Players.LocalPlayer and Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local reach = radius * 5
	local distance = (root.Position - pos).Magnitude
	if distance > reach then
		return
	end
	local span = math.clamp(radius / 32, 0.3, 0.9)
	local amp = math.min(1.2, radius * 0.035) * (1 - distance / reach)
	local left = math.max(0, shakeUntil - os.clock())
	if amp < shakeAmp * left / shakeSpan then
		return -- a stronger shake is still running
	end
	shakeAmp, shakeSpan, shakeUntil = amp, span, os.clock() + span
	if not shakeBound then
		shakeBound = true
		RunService:BindToRenderStep(SHAKE_STEP, Enum.RenderPriority.Camera.Value + 3, shakeStep)
	end
end

local function bang(pos: Vector3, radius: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local far = (camera.CFrame.Position - pos).Magnitude > FAR
	local profile = if far then Guns.blastFar elseif radius > BIG then Guns.blastBig else Guns.blast
	Sfx.play(profile, pos, math.clamp(radius / 16, 0.6, 1.3), math.clamp(1.25 - radius * 0.018, 0.65, 1.1))
end

function Explosion.play(pos: Vector3, radius: number?, quiet: boolean?)
	if not RunService:IsClient() then
		return
	end
	local r = radius or GRENADE
	Voxel.explosion(pos, r)
	if not quiet then
		bang(pos, r)
	end
	shake(pos, r)
end

return Explosion
