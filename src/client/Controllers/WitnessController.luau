--!strict
-- WitnessController: whoever is about to tell the police is outlined in red while they run for cover; once the phone is
-- at their ear the red fills them from the feet up and reaches the top of the head when the call gets through. Rigs are
-- tagged "Witness" by WitnessService (or, for this client's own crowd, by AmbientCrowdController); CallStart and
-- CallEnds are server times.
-- The fill is six red boxes over the limbs, cut off at a rising height, inside a second highlight.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Caption = require(ReplicatedStorage.Shared.Util.Caption)
local Outfit = require(ReplicatedStorage.Shared.Util.Outfit)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local People = require(ReplicatedStorage.Shared.Config.Sounds.People)

local TAG = "Witness"
local RED = Color3.fromRGB(255, 30, 24)
local LIMBS = { "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
local HEAD = Vector3.new(1.3, 1.3, 1.3) -- the face mesh, not the wide part around it
local GROW = Vector3.new(0.08, 0.08, 0.08)
local AXES = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }

type Box = { limb: BasePart, part: Part, size: Vector3 }
type Glow = { outline: Highlight, fill: Highlight, model: Model, boxes: { Box }, phone: boolean }

local WitnessController = {}

local player = Players.LocalPlayer
local glows: { [Model]: Glow } = {}

local function highlight(adornee: Instance, parent: Instance): Highlight
	local h = Instance.new("Highlight")
	h.Name = "WitnessGlow"
	h.FillColor = RED
	h.OutlineColor = RED
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Adornee = adornee
	h.Parent = parent
	return h
end

local function add(rig: Instance)
	if not rig:IsA("Model") or glows[rig] or not rig:IsDescendantOf(Workspace) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "WitnessFill"
	local boxes: { Box } = {}
	for _, name in LIMBS do
		local limb = rig:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local part = Instance.new("Part")
			part.Name = name
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
			part.Color = RED
			part.Material = Enum.Material.Neon
			part.Transparency = 0.35
			table.insert(
				boxes,
				{ limb = limb, part = part, size = (if name == "Head" then HEAD else limb.Size) + GROW }
			)
		end
	end
	local outline = highlight(rig, rig)
	outline.FillTransparency = 1
	local fill = highlight(model, model)
	fill.FillTransparency = 0.35
	fill.OutlineTransparency = 1
	fill.Enabled = false
	model.Parent = Workspace.CurrentCamera
	glows[rig] = { outline = outline, fill = fill, model = model, boxes = boxes, phone = false }
end

local function remove(rig: Instance)
	local glow = glows[rig :: Model]
	if glow then
		glows[rig :: Model] = nil
		glow.outline:Destroy()
		glow.model:Destroy()
		if glow.phone and rig.Parent then
			Outfit.hold(rig :: Model, nil)
		end
	end
end

-- The limb's most upright axis, pointing up, and how high the limb reaches above and below its middle.
local function upright(box: Box): (Vector3, Vector3, number)
	local best, bestY = AXES[2], 0
	for _, axis in AXES do
		local y = box.limb.CFrame:VectorToWorldSpace(axis).Y
		if math.abs(y) > math.abs(bestY) then
			best, bestY = axis, y
		end
	end
	local length = box.size:Dot(best)
	return best * math.sign(bestY), best, length * math.abs(bestY) / 2
end

local function fillUp(glow: Glow, level: number)
	local low, high = math.huge, -math.huge
	local shapes = {}
	for i, box in glow.boxes do
		local up, axis, half = upright(box)
		local y = box.limb.Position.Y
		low, high = math.min(low, y - half), math.max(high, y + half)
		shapes[i] = { up = up, axis = axis, half = half }
	end
	local cut = low + (high - low) * level
	for i, box in glow.boxes do
		local shape = shapes[i]
		local bottom = box.limb.Position.Y - shape.half
		local part = math.clamp((cut - bottom) / math.max(0.01, shape.half * 2), 0, 1)
		if part <= 0.01 then
			box.part.Parent = nil
			continue
		end
		local length = box.size:Dot(shape.axis)
		box.part.Size = box.size - shape.axis * length * (1 - part)
		box.part.CFrame = box.limb.CFrame * CFrame.new(shape.up * (-length * (1 - part) / 2))
		box.part.Parent = glow.model
	end
end

function WitnessController:Start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, rig in CollectionService:GetTagged(TAG) do
		add(rig)
	end
	RunService.PreRender:Connect(function()
		if next(glows) == nil then
			return
		end
		local now = Workspace:GetServerTimeNow()
		for rig, glow in glows do
			local starts, ends = rig:GetAttribute("CallStart"), rig:GetAttribute("CallEnds")
			if type(starts) ~= "number" or type(ends) ~= "number" then
				glow.outline.OutlineTransparency = 0.25 + 0.25 * math.sin(now * 9)
				continue
			end
			if not glow.phone then
				glow.phone = true
				Outfit.hold(rig, "Phone")
				Sfx.play(People.call, rig:GetPivot().Position)
			end
			local level = math.clamp((now - starts) / math.max(0.1, ends - starts), 0, 1)
			local late = level > 0.7
			glow.outline.OutlineTransparency = if late then 0.25 + 0.25 * math.sin(now * 22) else 0
			glow.fill.Enabled = true
			glow.fill.FillTransparency = if late then 0.25 + 0.15 * math.sin(now * 22) else 0.35
			fillUp(glow, level)
		end
	end)
	local before = 0
	player:GetAttributeChangedSignal("WitnessCalls"):Connect(function()
		local calls = (player:GetAttribute("WitnessCalls") :: number?) or 0
		if calls > 0 and before == 0 then
			Caption.say("Someone is calling the police.", 4, true)
		end
		before = calls
	end)
end

return WitnessController
