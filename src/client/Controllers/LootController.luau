--!strict
-- LootController: prompts meant for one player only (tag PrivatePrompt, attribute OnlyFor = their UserId): their own
-- gun on the ground, and the bodies of the ambient crowd, which only their client can see. Everybody else's client
-- switches the prompt off. The server checks again who triggered it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Ragdoll = require(ReplicatedStorage.Shared.Util.Ragdoll)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local People = require(ReplicatedStorage.Shared.Config.Sounds.People)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local BODY_REACH = 9 -- studs from a marker to the body it stands for

local LootController = {}

local player = Players.LocalPlayer

-- A citizen's body is only on this client: tell InteractController what the server's marker is about, and stop offering
-- it when the body goes early (too many of them).
local function findBody(marker: BasePart, prompt: ProximityPrompt)
	local crowd = Workspace:FindFirstChild("AmbientCrowd")
	if crowd == nil or marker:FindFirstChild("Subject") ~= nil then
		return
	end
	local best: Model?, reach = nil, BODY_REACH
	for _, rig in crowd:GetChildren() do
		if rig:IsA("Model") and Ragdoll.isLimp(rig) then
			local distance = (rig:GetPivot().Position - marker.Position).Magnitude
			if distance < reach then
				best, reach = rig, distance
			end
		end
	end
	if best == nil then
		return
	end
	local subject = Instance.new("ObjectValue")
	subject.Name = "Subject"
	subject.Value = best
	subject.Parent = marker
	best.Destroying:Once(function()
		prompt.Enabled = false
	end)
end

local function onPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	if prompt:GetAttribute("OnlyFor") ~= player.UserId then
		prompt.Enabled = false
		return
	end
	local host = prompt.Parent
	if host and host:IsA("BasePart") and host.Name == "CitizenBody" then
		findBody(host, prompt)
	end
end

-- The rummaging while a body is searched.
local rummage: Sfx.Handle? = nil

local function stopRummage()
	if rummage then
		rummage:stop(0.15)
		rummage = nil
	end
end

local function isGun(host: Instance): boolean
	local id = host:GetAttribute("Item")
	return type(id) == "string" and Weapons.list[id] ~= nil
end

local function onHold(prompt: ProximityPrompt)
	if prompt.Name ~= "LootPrompt" then
		return
	end
	stopRummage()
	local mine = Sfx.loop(People.search)
	rummage = mine
	-- The prompt can go before the hold is let go of: somebody else was first.
	task.delay(prompt.HoldDuration + 0.3, function()
		if rummage == mine then
			stopRummage()
		end
	end)
end

local function onTriggered(prompt: ProximityPrompt)
	local host = prompt.Parent
	if prompt.Name == "LootPrompt" then
		stopRummage()
		Sfx.flat(People.searched)
	elseif host and host.Name == "Pickup" then
		Sfx.flat(if isGun(host) then People.pickUpGun else People.pickUp)
	elseif host and host.Name == "DroppedBag" then
		Sfx.flat(People.pickUp, 1.2, 0.85)
	elseif prompt.ActionText == "Take keycard" then
		Sfx.flat(People.pickpocket)
	end
end

local function onDropped(host: Instance)
	if host:IsA("BasePart") and host.Name == "Pickup" then
		Sfx.play(if isGun(host) then People.dropGun else People.drop, host.Position)
	end
end

local function watchPickups(folder: Instance)
	if folder.Name == "Pickups" then
		folder.ChildAdded:Connect(onDropped)
	end
end

function LootController:Start()
	ProximityPromptService.PromptButtonHoldBegan:Connect(onHold)
	ProximityPromptService.PromptButtonHoldEnded:Connect(stopRummage)
	ProximityPromptService.PromptTriggered:Connect(onTriggered)
	Workspace.ChildAdded:Connect(watchPickups)
	local pickups = Workspace:FindFirstChild("Pickups")
	if pickups then
		watchPickups(pickups)
	end
	CollectionService:GetInstanceAddedSignal("DroppedBag"):Connect(function(bag)
		if bag:IsA("BasePart") then
			Sfx.play(People.dropBag, bag.Position)
		end
	end)
	CollectionService:GetInstanceAddedSignal("PrivatePrompt"):Connect(onPrompt)
	for _, prompt in CollectionService:GetTagged("PrivatePrompt") do
		onPrompt(prompt)
	end
end

return LootController
