--!strict
-- GarageController: the shutters of the garages (tag "AutoShutter"), rolled up and down on this screen. The server only
-- says Open and takes the solid part away (GarageDoorService). Also hides a garage's prompts from people they are not
-- for: "Claim" is for whoever brought the car and their crew, "Sell" for its owner (GarageCars.prompt).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Garages)

local NEAR = 500 -- studs from the camera: beyond, it just jumps to where it should be

type Shutter = { model: Model, up: number, dirty: boolean, link: RBXScriptConnection? }

local GarageController = {}

local player = Players.LocalPlayer
local shutters: { [Instance]: Shutter } = {}

-- Every slat to its place. The ones above the opening have gone around the drum.
local function pose(shutter: Shutter)
	local block = shutter.model:FindFirstChild("Block")
	if block == nil or not block:IsA("BasePart") then
		return
	end
	local high = block.Size.Y
	local ease = shutter.up * shutter.up * (3 - 2 * shutter.up)
	for _, slat in shutter.model:GetChildren() do
		local row = slat:GetAttribute("Row")
		if slat:IsA("BasePart") and type(row) == "number" then
			local each = slat.Size.Y + 0.06
			local y = (row - 0.5) * each + ease * high
			slat.CFrame = block.CFrame * CFrame.new(0, y - high / 2, 0)
			slat.Transparency = if y + each / 2 > high + 0.2 then 1 else 0
		end
	end
end

local function step(dt: number)
	local eye = (Workspace.CurrentCamera :: Camera).CFrame.Position
	for _, shutter in shutters do
		local target = if shutter.model:GetAttribute("Open") == true then 1 else 0
		if shutter.up == target and not shutter.dirty then
			continue
		end
		shutter.dirty = false
		if (shutter.model:GetPivot().Position - eye).Magnitude > NEAR then
			shutter.up = target
		else
			local by = dt / Config.shutter.seconds
			shutter.up = if target > shutter.up then math.min(1, shutter.up + by) else math.max(0, shutter.up - by)
		end
		pose(shutter)
	end
end

local function add(inst: Instance)
	if shutters[inst] or not inst:IsA("Model") then
		return
	end
	local shutter: Shutter = {
		model = inst,
		up = if inst:GetAttribute("Open") == true then 1 else 0,
		dirty = true,
		link = nil,
	}
	shutters[inst] = shutter
	-- Parts that stream in later stand where the builder left them.
	shutter.link = inst.ChildAdded:Connect(function()
		shutter.dirty = true
	end)
end

local function remove(inst: Instance)
	local shutter = shutters[inst]
	shutters[inst] = nil
	if shutter and shutter.link then
		shutter.link:Disconnect()
	end
end

local function meant(prompt: Instance): boolean
	local id = prompt:GetAttribute("For")
	if id == player.UserId then
		return true
	end
	local other = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local crew = player:GetAttribute("Crew")
	return prompt:GetAttribute("ForCrew") == true
		and other ~= nil
		and type(crew) == "string"
		and crew ~= ""
		and other:GetAttribute("Crew") == crew
end

local function sort(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Enabled = meant(prompt)
	end
end

function GarageController:Start()
	for _, inst in CollectionService:GetTagged("AutoShutter") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("AutoShutter"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("AutoShutter"):Connect(remove)
	for _, prompt in CollectionService:GetTagged("GaragePrompt") do
		sort(prompt)
	end
	CollectionService:GetInstanceAddedSignal("GaragePrompt"):Connect(sort)
	player:GetAttributeChangedSignal("Crew"):Connect(function()
		for _, prompt in CollectionService:GetTagged("GaragePrompt") do
			sort(prompt)
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return GarageController
