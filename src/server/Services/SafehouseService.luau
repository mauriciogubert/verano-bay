--!strict
-- SafehouseService: the beds in the safehouses (tag SafehouseBed, attribute Safehouse). A night's sleep heals everything,
-- and that is where the player starts the next time they join (data.home). The rest of a safehouse is other services':
-- the bag is banked by walking in (BagService), the closet, armory and planning board are ShopService's prompts, and the
-- whole house is a Hideout (HeatService). Its front door and windows are SafeDoorService's.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local DataService = require(script.Parent.DataService)
local HealthService = require(script.Parent.HealthService)
local HeatService = require(script.Parent.HeatService)
local Notify = require(script.Parent.Parent.Util.Notify)
local R6Character = require(script.Parent.Parent.Util.R6Character)

local BESIDE = CFrame.new(-9, 1, 0) -- from the bed marker to where somebody stands next to it
local LATE = 40 -- a save that loads after the first spawn still moves the player home within this many seconds

local SafehouseService = {}

local joined: { [Player]: number } = {}
local started: { [Player]: boolean } = {}

local function homeOf(player: Player): CFrame?
	local data = DataService:GetData(player)
	if data == nil or data.home == "" then
		return nil
	end
	for _, bed in CollectionService:GetTagged("SafehouseBed") do
		if bed:IsA("BasePart") and bed:GetAttribute("Safehouse") == data.home then
			return bed.CFrame * BESIDE
		end
	end
	return nil
end

local function sleep(player: Player, bed: BasePart)
	local data = DataService:GetData(player)
	if data == nil or HealthService:IsDowned(player) or player:GetAttribute("Jailed") == true then
		return
	end
	if HeatService:GetHeat(player) > 0 then
		Notify.send(player, "Not with the police outside. Lose them first", "bad")
		return
	end
	local name = bed:GetAttribute("Safehouse") :: string
	local moved = data.home ~= name
	data.home = name
	HealthService:Heal(player, 1000)
	Notify.send(
		player,
		if moved then `The {name} safehouse is home now. You start here` else "You feel like new",
		"good"
	)
end

local function setup(bed: Instance)
	if not bed:IsA("BasePart") or bed:FindFirstChild("SleepPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.Name = "SleepPrompt"
	prompt.ActionText = "Sleep"
	prompt.ObjectText = "Bed"
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = bed
	prompt.Triggered:Connect(function(player: Player)
		sleep(player, bed)
	end)
end

function SafehouseService:Init()
	R6Character.home = function(player: Player): CFrame?
		if started[player] then
			return nil
		end
		local home = homeOf(player)
		if DataService:GetData(player) then
			started[player] = true
		end
		return home
	end
	local function join(player: Player)
		joined[player] = os.clock()
	end
	Players.PlayerAdded:Connect(join)
	for _, player in Players:GetPlayers() do
		join(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		joined[player], started[player] = nil, nil
	end)
	DataService.Loaded:Connect(function(player: Player)
		if started[player] or player.Character == nil or os.clock() - (joined[player] or 0) > LATE then
			return
		end
		started[player] = true
		local home = homeOf(player)
		local character = player.Character
		if home and character then
			character:PivotTo(home)
		end
	end)
end

function SafehouseService:Start()
	for _, bed in CollectionService:GetTagged("SafehouseBed") do
		setup(bed)
	end
	CollectionService:GetInstanceAddedSignal("SafehouseBed"):Connect(setup)
end

return SafehouseService
