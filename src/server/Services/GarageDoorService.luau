--!strict
-- GarageDoorService: the shutters you drive through (tag "AutoShutter", built by tools/studio/GarageKit). One goes up
-- when a car somebody drives comes near, or a person where it is meant for them (attribute Foot), and comes down once
-- nobody needs it and nothing stands under it. Here it is only an attribute, Open, and the solid part "Block"; every
-- client rolls the slats itself (GarageController). A bay that is taken (attribute Busy, ModShopService) stays shut
-- from outside.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Garages)
local Garage = require(ReplicatedStorage.Shared.Logic.Garage)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local STEP = 0.15
local UNDER = 1.1 -- studs through the opening that have to be free; a long car's nose is right behind it

type Door = {
	model: Model,
	block: BasePart,
	base: CFrame, -- the middle of the opening, on the floor; outside is -Z
	deep: number,
	foot: boolean,
	bay: Instance?,
	state: string, -- "shut" | "open" | "closing"
	neededAt: number,
	closesAt: number,
}
type Visitor = { pos: Vector3, speed: number, driving: boolean, working: boolean }

local GarageDoorService = {}

local doors: { [Instance]: Door } = {}
local over = OverlapParams.new()
over.FilterType = Enum.RaycastFilterType.Exclude

local function solid(door: Door, on: boolean)
	door.block.CanCollide = on
	door.block.CanQuery = on
end

local function add(inst: Instance)
	local block = inst:FindFirstChild("Block")
	if doors[inst] or not inst:IsA("Model") or block == nil or not block:IsA("BasePart") then
		return
	end
	if not inst:IsDescendantOf(Workspace) then
		return
	end
	local door: Door = {
		model = inst,
		block = block,
		base = block.CFrame * CFrame.new(0, -block.Size.Y / 2, 0),
		deep = (inst:GetAttribute("Deep") :: number?) or 24,
		foot = inst:GetAttribute("Foot") == true,
		bay = (inst.Parent :: Instance):FindFirstChild("Bay"),
		state = "shut",
		neededAt = 0,
		closesAt = 0,
	}
	doors[inst] = door
	inst:SetAttribute("Open", false)
	solid(door, true)
end

-- The car somebody sits in, at the wheel or beside it.
local function carOf(player: Player): Model?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local model = seat and seat:FindFirstAncestorOfClass("Model")
	return if model and model:GetAttribute("VehicleId") ~= nil then model else nil
end

local function visitors(): { Visitor }
	local list = {}
	for _, player in Players:GetPlayers() do
		local pos, vel = PlayerPositions.of(player)
		if pos and vel then
			local car = carOf(player)
			table.insert(list, {
				pos = pos,
				speed = vel.Magnitude,
				driving = car ~= nil,
				working = car ~= nil and car:GetAttribute("InShop") ~= nil,
			})
		end
	end
	return list
end

local function needed(door: Door, list: { Visitor }): boolean
	local busy = door.bay ~= nil and door.bay:GetAttribute("Busy") == true
	for _, v in list do
		if v.working or (v.pos - door.base.Position).Magnitude > Config.shutter.most + 40 then
			continue
		end
		local p = door.base:PointToObjectSpace(v.pos)
		if busy and p.Z < 0 then
			continue -- wait until the bay is free
		end
		if Garage.opens(p, door.block.Size.X, door.deep, v.driving, v.speed, door.foot) then
			return true
		end
	end
	return false
end

-- Nothing and nobody under it. Whatever is not the city itself counts: cars, people, dogs, crates.
local function clear(door: Door): boolean
	local size = door.block.Size
	local box = Vector3.new(size.X, size.Y - 0.6, UNDER)
	for _, part in Workspace:GetPartBoundsInBox(door.base * CFrame.new(0, size.Y / 2 + 0.3, 0), box, over) do
		local model = part:FindFirstAncestorOfClass("Model")
		if part.CanCollide or (model and model:FindFirstChildOfClass("Humanoid")) then
			return false
		end
	end
	return true
end

local function step(door: Door, list: { Visitor }, now: number)
	if needed(door, list) then
		door.neededAt = now
		if door.state ~= "open" then
			door.state = "open"
			solid(door, false)
			door.model:SetAttribute("Open", true)
		end
		return
	end
	if door.state == "open" then
		if now - door.neededAt > Config.shutter.linger and clear(door) then
			door.state = "closing"
			door.closesAt = now + Config.shutter.seconds
			door.model:SetAttribute("Open", false)
		end
	elseif door.state == "closing" then
		if not clear(door) then
			door.state = "open" -- somebody ran in under it: up again
			door.neededAt = now
			door.model:SetAttribute("Open", true)
		elseif now >= door.closesAt then
			door.state = "shut"
			solid(door, true)
		end
	end
end

function GarageDoorService:Start()
	local map = Workspace:FindFirstChild("Map")
	over.FilterDescendantsInstances = if map then { map, Workspace.Terrain } else { Workspace.Terrain }
	over.MaxParts = 60
	for _, inst in CollectionService:GetTagged("AutoShutter") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("AutoShutter"):Connect(function(inst)
		task.defer(add, inst)
	end)
	CollectionService:GetInstanceRemovedSignal("AutoShutter"):Connect(function(inst)
		doors[inst] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(STEP)
			local list = visitors()
			local now = os.clock()
			for _, door in doors do
				step(door, list, now)
			end
		end
	end)
end

return GarageDoorService
