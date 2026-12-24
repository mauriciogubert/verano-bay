--!strict
-- The safehouse front doors, heard where they stand: opening, shutting onto the latch, locking and unlocking. The
-- server only says Open and Locked on the model; the sounds are made here.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)

local DoorSoundController = {}

local watched: { [Instance]: { RBXScriptConnection } } = {}

-- Where the door is, or nil while none of it has arrived.
local function place(door: Instance): Vector3?
	local post = door:FindFirstChild("DoorPost")
	if post and post:IsA("BasePart") then
		return post.Position
	end
	local frame = door:GetAttribute("Frame")
	return if typeof(frame) == "CFrame" then (frame * CFrame.new(0, 3, -20.45)).Position else nil
end

local function play(door: Instance, profile: any)
	local at = place(door)
	if at then
		Sfx.play(profile, at)
	end
end

local function add(door: Instance)
	if watched[door] then
		return
	end
	local open = door:GetAttribute("Open") == true
	local locked = door:GetAttribute("Locked") == true
	watched[door] = {
		door:GetAttributeChangedSignal("Open"):Connect(function()
			local now = door:GetAttribute("Open") == true
			if now ~= open then
				open = now
				-- The shutting profile holds the latch back until the door has swung home.
				play(door, if now then Interface.doorOpen else Interface.doorClose)
			end
		end),
		door:GetAttributeChangedSignal("Locked"):Connect(function()
			local now = door:GetAttribute("Locked") == true
			if now ~= locked then
				locked = now
				play(door, if now then Interface.lock else Interface.unlock)
			end
		end),
	}
end

local function remove(door: Instance)
	for _, link in watched[door] or {} do
		link:Disconnect()
	end
	watched[door] = nil
end

function DoorSoundController:Start()
	for _, door in CollectionService:GetTagged("SafeDoor") do
		add(door)
	end
	CollectionService:GetInstanceAddedSignal("SafeDoor"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("SafeDoor"):Connect(remove)
end

return DoorSoundController
