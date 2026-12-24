--!strict
-- LootController: prompts meant for one player only (tag PrivatePrompt, attribute OnlyFor = their UserId): their own
-- gun on the ground, and the bodies of the ambient crowd, which only their client can see. Everybody else's client
-- switches the prompt off. The server checks again who triggered it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Ragdoll = require(game:GetService("ReplicatedStorage").Shared.Util.Ragdoll)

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

function LootController:Start()
	CollectionService:GetInstanceAddedSignal("PrivatePrompt"):Connect(onPrompt)
	for _, prompt in CollectionService:GetTagged("PrivatePrompt") do
		onPrompt(prompt)
	end
end

return LootController
