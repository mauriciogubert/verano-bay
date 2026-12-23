--!strict
-- The robbery bag (GAME_PROMPT 7.8). It lives only in the server session: robbery
-- cash goes in, capped by bag tier, and only moves to banked cash at a safehouse
-- with Heat <= 1. Robbery XP waits in the bag too and is paid when the bag is banked
-- (ASSUMPTION, phase-3-plan 3b), so a bust loses it.
--
-- Player attributes: Bag (cash in the bag), BagCap.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BagConfig = require(ReplicatedStorage.Shared.Config.Bag)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local HeatService = require(script.Parent.HeatService)
local ProgressionService = require(script.Parent.ProgressionService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local Zones = require(script.Parent.Parent.Util.Zones)

type Bag = { cash: number, xp: number, robberies: number }

local BagService = {}

local bags: { [Player]: Bag } = {}
local warnedAt: { [Player]: number } = {}

local function capOf(player: Player): number
	local data = DataService:GetData(player)
	local tier = if data then math.clamp(data.bagTier, 1, #BagConfig.caps) else 1
	return BagConfig.caps[tier]
end

local function bagOf(player: Player): Bag
	local b = bags[player]
	if b == nil then
		b = { cash = 0, xp = 0, robberies = 0 }
		bags[player] = b
	end
	return b
end

-- A graybox duffel on the character's back while the bag holds cash.
local function updateDuffel(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil then
		return
	end
	local existing = character:FindFirstChild("Duffel")
	local b = bags[player]
	local want = b ~= nil and b.cash > 0
	if want and existing == nil then
		local duffel = Instance.new("Part")
		duffel.Name = "Duffel"
		duffel.Size = Vector3.new(2.2, 1.4, 1.2)
		duffel.Color = Color3.fromRGB(40, 45, 40)
		duffel.Material = Enum.Material.Fabric
		duffel.CanCollide = false
		duffel.CanQuery = false
		duffel.CanTouch = false
		duffel.Massless = true
		duffel.CFrame = root.CFrame * CFrame.new(0, 0, 1.2)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = duffel
		weld.Parent = duffel
		duffel.Parent = character
	elseif not want and existing then
		existing:Destroy()
	end
end

local function publish(player: Player)
	local b = bagOf(player)
	player:SetAttribute("Bag", b.cash)
	player:SetAttribute("BagCap", capOf(player))
	updateDuffel(player)
end

-- Adds robbery cash (clamped to the cap; the rest is lost) and pending XP. Returns
-- the cash actually added.
function BagService:Add(player: Player, cash: number, xp: number?, robbery: boolean?): number
	local b = bagOf(player)
	local cap = capOf(player)
	cash = math.max(0, math.floor(cash))
	local added = math.min(cash, cap - b.cash)
	b.cash += added
	b.xp += math.max(0, math.floor(xp or 0))
	if robbery then
		b.robberies += 1
	end
	if added < cash then
		Notify.send(player, if added == 0 then "Your bag is full" else `Bag full: ${cash - added} left behind`, "bad")
	end
	publish(player)
	return added
end

function BagService:Peek(player: Player): number
	local b = bags[player]
	return if b then b.cash else 0
end

-- Up to `most` of it goes to the account (cash machines). The XP stays in the bag until it is empty: a safehouse, or the
-- last bills. Returns how much.
function BagService:PayIn(player: Player, most: number): number
	local b = bagOf(player)
	local n = math.min(b.cash, most)
	if n <= 0 or not EconomyService:Grant(player, n, "bank") then
		return 0
	end
	b.cash -= n
	if b.cash <= 0 and b.xp > 0 then
		local data = DataService:GetData(player)
		ProgressionService:AddXP(player, b.xp, "robbery")
		if data then
			data.stats.robberies += b.robberies
		end
		bags[player] = { cash = 0, xp = 0, robberies = 0 }
	end
	publish(player)
	return n
end

-- Empties the bag (busted: confiscated). Returns the cash it held.
function BagService:Take(player: Player): number
	local b = bagOf(player)
	local cash = b.cash
	bags[player] = { cash = 0, xp = 0, robberies = 0 }
	publish(player)
	return cash
end

-- Downed by a non-cop: the bag drops as a pickup for 60 s. Any criminal can grab it, up
-- to their own cap (what doesn't fit stays on the ground); a cop who grabs it recovers
-- it all and gets 25% as a bonus.
function BagService:Drop(player: Player, pos: Vector3)
	local cash = BagService:Take(player)
	if cash <= 0 then
		return
	end
	local pickup = Instance.new("Part")
	pickup.Name = "DroppedBag"
	pickup.Size = Vector3.new(2.2, 1.4, 1.2)
	pickup.Color = Color3.fromRGB(40, 45, 40)
	pickup.Material = Enum.Material.Fabric
	pickup.Anchored = true
	pickup.CanCollide = false
	pickup.CFrame = CFrame.new(pos + Vector3.new(0, -1.5, 0))
	pickup:SetAttribute("Cash", cash)
	CollectionService:AddTag(pickup, "DroppedBag")
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.ActionText = "Grab bag"
	prompt.ObjectText = `${cash}`
	prompt.HoldDuration = 1
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = pickup
	local taken = false
	prompt.Triggered:Connect(function(who: Player)
		if taken then
			return
		end
		if who:GetAttribute("Downed") == true or who:GetAttribute("Jailed") == true then
			return
		end
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or (root.Position - pickup.Position).Magnitude > 12 then
			return
		end
		taken = true
		local left = pickup:GetAttribute("Cash") :: number
		if who:GetAttribute("Police") == true then
			local bonus = math.floor(left * Economy.police.recoveryShare)
			if bonus > 0 then
				EconomyService:Grant(who, bonus, "recovery")
			end
			Notify.send(who, `Recovered a bag: +${bonus}`, "good")
			print(`[Bag] {who.Name} recovered ${left} (bonus ${bonus})`)
			pickup:Destroy()
			return
		end
		if BagService:Peek(who) >= capOf(who) then
			taken = false
			Notify.send(who, "Your bag is full", "bad")
			return
		end
		local got = math.min(left, capOf(who) - BagService:Peek(who))
		BagService:Add(who, got)
		print(`[Bag] {who.Name} grabbed ${got} from a dropped bag`)
		if got < left then
			pickup:SetAttribute("Cash", left - got)
			prompt.ObjectText = `${left - got}`
			taken = false
			return
		end
		pickup:Destroy()
	end)
	pickup.Parent = Workspace
	task.delay(BagConfig.dropSeconds, function()
		if pickup.Parent then
			pickup:Destroy()
		end
	end)
end

local function tryBank(player: Player, now: number)
	local b = bags[player]
	if b == nil or (b.cash <= 0 and b.xp <= 0) then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil or player:GetAttribute("Jailed") == true then
		return
	end
	if Zones.find("SafehouseZone", root.Position) == nil then
		return
	end
	if HeatService:GetHeat(player) > BagConfig.bankMaxHeat then
		if now - (warnedAt[player] or 0) > 5 then
			warnedAt[player] = now
			Notify.send(player, "Lose the cops before you bank", "bad")
		end
		return
	end
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	local cash, xp, robberies = b.cash, b.xp, b.robberies
	bags[player] = { cash = 0, xp = 0, robberies = 0 }
	if cash > 0 then
		EconomyService:Grant(player, cash, "bank")
		Analytics.robbery(player, 4, nil)
		Analytics.onboarding(player, 3)
	end
	if xp > 0 then
		ProgressionService:AddXP(player, xp, "robbery")
	end
	data.stats.robberies += robberies
	publish(player)
	print(`[Bag] {player.Name} banked ${cash} and {xp} XP`)
	Notify.send(player, `Banked ${cash}` .. (if xp > 0 then ` (+{xp} XP)` else ""), "good")
end

function BagService:Init()
	local function setup(player: Player)
		publish(player)
		player.CharacterAdded:Connect(function()
			task.defer(updateDuffel, player)
		end)
	end
	Players.PlayerAdded:Connect(setup)
	for _, player in Players:GetPlayers() do
		setup(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		bags[player] = nil -- leaving the server loses the bag
		warnedAt[player] = nil
	end)
	DataService.Loaded:Connect(function(player: Player)
		publish(player)
	end)
end

function BagService:Start()
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.25 then
			return
		end
		acc = 0
		local now = os.clock()
		for player in bags do
			tryBank(player, now)
		end
	end)
end

return BagService
