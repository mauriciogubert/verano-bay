--!strict
-- BankService: the bank app and the cash machines. A machine (tag Atm) takes up to Config/Phone.bank.atmMost out of the bag
-- at a time. Savings are out of reach of every fee and earn interest while the player is in the game. Fees that could not
-- be paid are a bill (data.owed, attribute Owed): half of what comes in goes to it (EconomyService), or the player pays it.
-- Attributes: Savings, Owed. PhoneSync "bank": { n, why } for every movement.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Phone)
local Logic = require(ReplicatedStorage.Shared.Logic.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local BagService = require(script.Parent.BagService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local HeatService = require(script.Parent.HeatService)
local ProgressionService = require(script.Parent.ProgressionService)
local Notify = require(script.Parent.Parent.Util.Notify)

local BankService = {}
local usedAt: { [Player]: number } = {}

local function publish(player: Player)
	local data = DataService:GetData(player)
	if data then
		player:SetAttribute("Savings", data.savings)
		player:SetAttribute("Owed", data.owed)
	end
end

-- Cash out of the bag into the account.
function BankService:Deposit(player: Player): boolean
	local bag = BagService:Peek(player)
	if player:GetAttribute("Jailed") == true or player:GetAttribute("Downed") == true then
		return false
	end
	if bag <= 0 then
		Notify.send(player, "Nothing in your bag to pay in", "info")
		return false
	end
	if HeatService:GetHeat(player) > 0 then
		Notify.send(player, "The machine won't take it with the police around", "bad")
		return false
	end
	local wait = Config.bank.atmWait - (os.clock() - (usedAt[player] or -math.huge))
	if wait > 0 then
		Notify.send(player, `The machine is still counting. {math.ceil(wait)} s`, "bad")
		return false
	end
	local n = BagService:PayIn(player, Config.bank.atmMost)
	if n <= 0 then
		return false
	end
	usedAt[player] = os.clock()
	local left = BagService:Peek(player)
	Notify.send(player, `Paid in ${n}` .. (if left > 0 then `. ${left} still in the bag` else ""), "good")
	return true
end

local function save(player: Player, n: number)
	local data = DataService:GetData(player)
	if data == nil or n == 0 then
		return
	end
	if ProgressionService:GetRank(player) < Config.bank.savingsRank then
		Notify.send(player, `Savings open at rank {Config.bank.savingsRank}`, "bad")
		return
	end
	if n > 0 then
		if EconomyService:Spend(player, n, "savings") then
			data.savings += n
		else
			Notify.send(player, "There isn't that much in the account", "bad")
		end
	else
		local out = math.min(-n, data.savings)
		if out > 0 and EconomyService:Grant(player, out, "savings") then
			data.savings -= out
		end
	end
	publish(player)
end

local function payBill(player: Player)
	local data = DataService:GetData(player)
	if data == nil or data.owed <= 0 then
		return
	end
	local n = math.min(data.owed, data.cash)
	if n > 0 and EconomyService:Spend(player, n, "bill") then
		data.owed -= n
		publish(player)
		Notify.send(player, if data.owed > 0 then `Paid ${n}. ${data.owed} to go` else "Bill paid", "good")
	else
		Notify.send(player, "There's nothing in the account", "bad")
	end
end

local function setup(machine: Instance)
	if not machine:IsA("BasePart") or machine:FindFirstChild("AtmPrompt") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by InteractController
	prompt.Name = "AtmPrompt"
	prompt.ActionText = "Pay in cash"
	prompt.ObjectText = "Cash machine"
	prompt.HoldDuration = 0.8
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = machine
	prompt.Triggered:Connect(function(player: Player)
		BankService:Deposit(player)
	end)
end

function BankService:Init()
	Net.onServerEvent("BankSave", save)
	Net.onServerEvent("BankPayBill", payBill)
	DataService.Loaded:Connect(publish)
	EconomyService.Moved:Connect(function(player: Player, n: number, why: string)
		Net.fireClient("PhoneSync", player, "bank", { n = n, why = why })
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		usedAt[player] = nil
	end)
end

function BankService:Start()
	for _, machine in CollectionService:GetTagged("Atm") do
		setup(machine)
	end
	CollectionService:GetInstanceAddedSignal("Atm"):Connect(setup)
	task.spawn(function()
		while task.wait(Config.bank.savingsEvery) do
			for _, player in Players:GetPlayers() do
				local data = DataService:GetData(player)
				local n = if data then Logic.interest(data.savings) else 0
				if data and n > 0 then
					data.savings += n
					publish(player)
					Net.fireClient("PhoneSync", player, "bank", { n = n, why = "interest" })
				end
			end
		end
	end)
end

return BankService
