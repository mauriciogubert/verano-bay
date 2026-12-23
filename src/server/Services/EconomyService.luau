--!strict
-- EconomyService: the only code that changes cash or xp. Banked cash reaches
-- clients only as the "Cash" player attribute, set on load and after every change.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Money = require(ReplicatedStorage.Shared.Logic.Money)
local Phone = require(ReplicatedStorage.Shared.Logic.Phone)
local PhoneConfig = require(ReplicatedStorage.Shared.Config.Phone)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local DataService = require(script.Parent.DataService)
local Analytics = require(script.Parent.Parent.Util.Analytics)

local CURRENCY = "Cash"

local EconomyService = {}

-- (player, amount: + in, - out, reason): the bank app's statement.
EconomyService.Moved = Signal.new()

function EconomyService:Grant(player: Player, amount: number, reason: string): boolean
	if not Money.isValidAmount(amount, Economy.maxGrant) then
		return false
	end
	local data = DataService:GetData(player)
	if data == nil then
		return false
	end

	if data.owed > 0 and reason ~= "savings" then
		-- An open bill is paid off out of whatever comes in.
		local take, left = Phone.garnish(amount, data.owed)
		data.owed -= take
		player:SetAttribute("Owed", data.owed)
		if take > 0 then
			EconomyService.Moved:Fire(player, -take, "bill")
		end
		data.cash += left
	else
		data.cash += amount
	end
	player:SetAttribute(CURRENCY, data.cash)
	EconomyService.Moved:Fire(player, amount, reason)
	print(`[Economy] +${amount} to {player.Name} ({reason})`)

	-- reason is the item SKU, a small fixed set (Config/Economy.transactionTypes).
	Analytics.economy(player, true, amount, data.cash, reason)
	return true
end

-- Takes `amount` from banked cash if the player has it all. Returns whether it did.
function EconomyService:Spend(player: Player, amount: number, reason: string): boolean
	if not Money.isValidAmount(amount, Economy.maxGrant) then
		return false
	end
	local data = DataService:GetData(player)
	if data == nil or data.cash < amount then
		return false
	end
	data.cash -= amount
	player:SetAttribute(CURRENCY, data.cash)
	EconomyService.Moved:Fire(player, -amount, reason)
	print(`[Economy] -${amount} from {player.Name} ({reason})`)
	Analytics.economy(player, false, amount, data.cash, reason)
	return true
end

-- A fee that can't take the player below $0 (hospital): takes min(amount, cash), the rest becomes a bill.
-- Returns what it took.
function EconomyService:SpendUpTo(player: Player, amount: number, reason: string): number
	local data = DataService:GetData(player)
	if data == nil then
		return 0
	end
	local take = math.min(math.floor(amount), data.cash)
	if take < amount then -- the rest goes on the bill (BankService)
		data.owed = math.min(data.owed + math.floor(amount) - take, PhoneConfig.bank.billMost)
		player:SetAttribute("Owed", data.owed)
	end
	if take <= 0 then
		return 0
	end
	return if EconomyService:Spend(player, take, reason) then take else 0
end

function EconomyService:Init()
	DataService.Loaded:Connect(function(player: Player, data)
		player:SetAttribute(CURRENCY, data.cash)
	end)
end

return EconomyService
