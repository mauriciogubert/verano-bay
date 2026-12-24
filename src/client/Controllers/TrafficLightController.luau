--!strict
-- Colors the traffic-light lamps and walk signals (GAME_PROMPT 7.2). Each
-- intersection's phase is computed from the shared server clock and its Offset
-- attribute with the same function the server uses, so lamps match the cars'
-- behavior without any network traffic. Works with streaming: only intersections
-- that are streamed in are touched.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)

local LAMP_ON = {
	Red = Color3.fromRGB(255, 45, 35),
	Yellow = Color3.fromRGB(255, 190, 30),
	Green = Color3.fromRGB(40, 230, 90),
}
local LAMP_OFF = Color3.fromRGB(35, 35, 38)
local WALK_ON = Color3.fromRGB(235, 245, 255)
local DONT_WALK = Color3.fromRGB(255, 120, 30)
local SIGNAL_TO_LAMP = { G = "Green", Y = "Yellow", R = "Red" }

local TrafficLightController = {}

local lastKey: { [Instance]: string } = {}

local function paint(intersection: Instance, phase: string, walkLeft: number)
	for _, signal in intersection:GetDescendants() do
		if CollectionService:HasTag(signal, "TrafficSignal") then
			local axis = signal:GetAttribute("Axis")
			local lit = SIGNAL_TO_LAMP[TrafficLogic.signalFor(phase, if type(axis) == "string" then axis else "EW")]
			for name, color in LAMP_ON do
				local lamp = signal:FindFirstChild(name)
				if lamp and lamp:IsA("BasePart") then
					local on = name == lit
					lamp.Color = if on then color else LAMP_OFF
					lamp.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				end
			end
		elseif signal:IsA("BasePart") and CollectionService:HasTag(signal, "WalkSignal") then
			local crosses = signal:GetAttribute("Crosses")
			local walk = TrafficLogic.walkAllowed(phase, if type(crosses) == "string" then crosses else "EW", walkLeft)
			signal.Color = if walk then WALK_ON else DONT_WALK
		end
	end
end

local function update()
	local t = Workspace:GetServerTimeNow()
	for _, intersection in CollectionService:GetTagged("Intersection") do
		if not intersection:IsDescendantOf(Workspace) then
			continue
		end
		local offset = intersection:GetAttribute("Offset")
		local phase, left = TrafficLogic.phaseAt(t, if type(offset) == "number" then offset else 0)
		-- Repaint when the phase changes, or the walk light runs out mid-green.
		local walking = TrafficLogic.walkAllowed(phase, "EW", left) or TrafficLogic.walkAllowed(phase, "NS", left)
		local key = phase .. (if walking then "w" else "")
		if lastKey[intersection] ~= key then
			lastKey[intersection] = key
			paint(intersection, phase, left)
		end
	end
end

function TrafficLightController:Start()
	for _, tag in { "TrafficSignal", "WalkSignal" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst: Instance)
			task.defer(function()
				if inst.Parent then
					lastKey[inst.Parent] = nil -- streamed in after its junction was painted
				end
			end)
		end)
	end
	CollectionService:GetInstanceRemovedSignal("Intersection"):Connect(function(inst: Instance)
		lastKey[inst] = nil -- repaint when it streams back in
	end)
	task.spawn(function()
		while true do
			update()
			task.wait(0.2)
		end
	end)
end

return TrafficLightController
