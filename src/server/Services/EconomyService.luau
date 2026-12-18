--!strict
-- The only code that changes banked cash. Clients see cash only as the "Cash" player attribute.

local AnalyticsService = game:GetService("AnalyticsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Money = require(ReplicatedStorage.Shared.Logic.Money)
local Types = require(ReplicatedStorage.Shared.Types)

local EconomyService = {}

function EconomyService:Init()
	DataService.Loaded:Connect(function(player: Player, data: Types.SaveData)
		player:SetAttribute("Cash", data.cash)
	end)
end

-- Adds amount to the player's banked cash. False if the amount is invalid or the save isn't loaded.
function EconomyService:Grant(player: Player, amount: number, reason: string): boolean
	if not Money.isValidAmount(amount, Economy.maxGrant) then
		return false
	end
	local data = DataService:GetData(player)
	if data == nil then
		return false
	end

	data.cash += amount
	player:SetAttribute("Cash", data.cash)
	print(`[Economy] +${amount} to {player.Name} ({reason})`)

	AnalyticsService:LogEconomyEvent(
		player,
		Enum.AnalyticsEconomyFlowType.Source,
		"Cash",
		amount,
		data.cash,
		Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
		reason
	)
	return true
end

return EconomyService
