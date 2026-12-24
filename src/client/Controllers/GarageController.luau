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
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local NEAR = 500 -- studs from the camera: beyond, it just jumps to where it should be

type Shutter = {
	model: Model,
	up: number,
	dirty: boolean,
	link: RBXScriptConnection?,
	noise: Sfx.Handle?, -- the rolling, while it moves
}

local GarageController = {}

local player = Players.LocalPlayer
local shutters: { [Instance]: Shutter } = {}
local cars: { [Instance]: boolean } = {} -- the cars with a price on them that are listened to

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

local function quiet(shutter: Shutter)
	if shutter.noise then
		shutter.noise:stop(0.1)
		shutter.noise = nil
	end
end

-- Rolling while it moves, and a clunk where it stops.
local function hear(shutter: Shutter, was: number, target: number)
	local block = shutter.model:FindFirstChild("Block")
	if block == nil or not block:IsA("BasePart") then
		return
	end
	if shutter.up ~= target then
		shutter.noise = shutter.noise or Sfx.loop(Interface.shutter, block)
	elseif was ~= target then
		quiet(shutter)
		Sfx.play(if target == 0 then Interface.shutterShut else Interface.shutterOpen, block.Position)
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
			quiet(shutter)
		else
			local by = dt / Config.shutter.seconds
			local was = shutter.up
			shutter.up = if target > was then math.min(1, was + by) else math.max(0, was - by)
			hear(shutter, was, target)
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
		noise = nil,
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
	if shutter then
		quiet(shutter)
		if shutter.link then
			shutter.link:Disconnect()
		end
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

-- A car that got a price on it: heard when it is claimed or sold.
local function listen(car: Model)
	if cars[car] then
		return
	end
	cars[car] = true
	local function heard(profile: any)
		local root = car.PrimaryPart
		if root and car:GetAttribute("InShop") == nil then
			Sfx.play(profile, root.Position)
		end
	end
	local owner = car:GetAttribute("OwnerUserId")
	car:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		local was = owner
		owner = car:GetAttribute("OwnerUserId")
		if was == nil and owner ~= nil then
			heard(Interface.claimed)
		end
	end)
	car:GetAttributeChangedSignal("Sold"):Connect(function()
		if car:GetAttribute("Sold") == true then
			heard(Interface.sold)
		end
	end)
	car.Destroying:Once(function()
		cars[car] = nil
	end)
end

local function priced(prompt: Instance, new: boolean)
	local root = prompt.Parent
	local car = prompt:FindFirstAncestorOfClass("Model")
	if car then
		listen(car)
	end
	if new and meant(prompt) and root and root:IsA("BasePart") then
		Sfx.play(Interface.priceTag, root.Position)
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
		priced(prompt, false)
	end
	CollectionService:GetInstanceAddedSignal("GaragePrompt"):Connect(function(prompt)
		sort(prompt)
		priced(prompt, true)
	end)
	player:GetAttributeChangedSignal("Crew"):Connect(function()
		for _, prompt in CollectionService:GetTagged("GaragePrompt") do
			sort(prompt)
		end
	end)
	RunService.RenderStepped:Connect(step)
end

return GarageController
