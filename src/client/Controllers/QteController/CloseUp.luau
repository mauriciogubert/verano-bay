--!strict
-- The close-up of a quick-time event: the camera moves in between the player's head and what they work on, the world
-- loses its colour, and two blocky arms reach for the thing on every hit.
-- The gameplay camera is only borrowed: its CFrame and field of view are put back before the default camera script gets
-- it again, so the player looks where they looked before. In the air, on a rope or ladder, and on anything that moves,
-- the camera stays as it is and only the colour changes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Heist = require(ReplicatedStorage.Shared.Logic.Heist)
local Skin = require(ReplicatedStorage.Shared.Util.Skin)

local FOV = 50
local IN_SECONDS = 0.28
local OUT_SECONDS = 0.2
local REACH_SECONDS = 0.3
local STEP = "QteCloseUp"
local SLEEVE = Color3.fromRGB(38, 40, 48)

type Shot = {
	home: CFrame, -- the gameplay camera
	homeFov: number,
	eye: CFrame,
	from: CFrame,
	fromFov: number,
	since: number,
	closing: boolean,
	depth: number, -- from the eye to the target
	arms: { { hand: Part, sleeve: Part } }, -- left, right
	reachAt: number,
	reachArm: number,
}

local CloseUp = {}

local shot: Shot? = nil
local tint: ColorCorrectionEffect? = nil

local function character(): Model?
	return Players.LocalPlayer.Character
end

local function setHidden(hidden: boolean)
	local model = character()
	if model then
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = if hidden then 1 else 0
			end
		end
	end
end

local function block(size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = "QteArm"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = size
	p.Color = color
	p.Parent = parent
	return p
end

-- Standing on something that stays put, with the usual camera, next to something that stays put.
local function steady(part: BasePart): boolean
	local model = character()
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	local root = model and model:FindFirstChild("HumanoidRootPart") :: BasePart?
	local player = Players.LocalPlayer
	return humanoid ~= nil
		and root ~= nil
		and not root.Anchored
		and humanoid.FloorMaterial ~= Enum.Material.Air
		and root.AssemblyLinearVelocity.Magnitude < 30
		and part.AssemblyLinearVelocity.Magnitude < 1
		and player:GetAttribute("Rappelling") ~= true
		and player:GetAttribute("Extracting") ~= true
		and (Workspace.CurrentCamera.CameraType == Enum.CameraType.Custom or shot ~= nil)
end

local function restore()
	local s = shot
	if s == nil then
		return
	end
	shot = nil
	RunService:UnbindFromRenderStep(STEP)
	for _, arm in s.arms do
		arm.hand:Destroy()
		arm.sleeve:Destroy()
	end
	setHidden(false)
	local camera = Workspace.CurrentCamera
	if camera.CameraType == Enum.CameraType.Scriptable then
		camera.CFrame = s.home
		camera.FieldOfView = s.homeFov
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function step()
	local s = shot
	if s == nil then
		return
	end
	local camera = Workspace.CurrentCamera
	local t = os.clock()
	local k = math.clamp((t - s.since) / (if s.closing then OUT_SECONDS else IN_SECONDS), 0, 1)
	local ease = TweenService:GetValue(k, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local to = if s.closing then s.home else s.eye
	camera.CFrame = s.from:Lerp(to, ease)
	camera.FieldOfView = s.fromFov + ((if s.closing then s.homeFov else FOV) - s.fromFov) * ease
	setHidden(true)
	-- Arms: low in the picture, one of them out to the target for a moment after each hit.
	local up = if s.closing then 1 - ease else ease
	local reach = math.sin(math.clamp((t - s.reachAt) / REACH_SECONDS, 0, 1) * math.pi)
	for i, arm in s.arms do
		local side = if i == 1 then -1 else 1
		local out = if i == s.reachArm then reach else 0
		local rest = Vector3.new(side * 0.78, -0.92 - (1 - up) * 1.2 + math.sin(t * 2 + i) * 0.02, -1.75)
		local target = Vector3.new(side * 0.12, -0.1, -math.max(s.depth - 0.35, 1.9))
		local at = rest:Lerp(target, out)
		local shoulder = Vector3.new(side * 1.25, -1.9, 0.4)
		local hand = CFrame.lookAt(at, at + (at - shoulder))
		arm.hand.CFrame = camera.CFrame * hand
		arm.sleeve.CFrame = camera.CFrame * hand * CFrame.new(0, 0, 1.2)
	end
end

function CloseUp.open(part: BasePart?)
	if tint == nil then
		local effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "QteTint"
		effect.Parent = Workspace.CurrentCamera
		tint = effect
		TweenService:Create(effect, TweenInfo.new(0.2), { Saturation = -0.45, Contrast = 0.08 }):Play()
	end
	if part == nil or not steady(part) then
		return
	end
	local model = character() :: Model
	local head = (model:FindFirstChild("Head") or model:FindFirstChild("HumanoidRootPart")) :: BasePart
	local eye, aim = Heist.closeUp(head.Position, part.CFrame, part.Size)
	local flat = aim - eye
	local up = if math.abs(flat.Unit.Y) > 0.98 then head.CFrame.LookVector else Vector3.yAxis
	local camera = Workspace.CurrentCamera
	local old = shot
	local arms = if old then old.arms else {}
	if old == nil then
		local skin = Skin.color(model)
		for i = 1, 2 do
			arms[i] = {
				hand = block(Vector3.new(0.34, 0.34, 0.5), skin, camera),
				sleeve = block(Vector3.new(0.42, 0.42, 1.9), SLEEVE, camera),
			}
		end
	end
	shot = {
		home = if old then old.home else camera.CFrame,
		homeFov = if old then old.homeFov else camera.FieldOfView,
		eye = CFrame.lookAt(eye, aim, up),
		from = camera.CFrame,
		fromFov = camera.FieldOfView,
		since = os.clock(),
		closing = false,
		depth = flat.Magnitude,
		arms = arms,
		reachAt = 0,
		reachArm = 1,
	}
	camera.CameraType = Enum.CameraType.Scriptable
	if old == nil then
		RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 5, step)
	end
end

function CloseUp.reach()
	local s = shot
	if s then
		s.reachAt = os.clock()
		s.reachArm = 3 - s.reachArm
	end
end

function CloseUp.close()
	local effect = tint
	if effect then
		tint = nil
		TweenService:Create(effect, TweenInfo.new(0.2), { Saturation = 0, Contrast = 0 }):Play()
		task.delay(0.2, effect.Destroy, effect)
	end
	local s = shot
	if s and not s.closing then
		s.closing = true
		s.since = os.clock()
		s.from = Workspace.CurrentCamera.CFrame
		s.fromFov = Workspace.CurrentCamera.FieldOfView
		task.delay(OUT_SECONDS, function()
			if shot == s then
				restore()
			end
		end)
	end
end

return CloseUp
