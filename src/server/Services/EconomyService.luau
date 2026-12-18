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
-- reason is also the analytics item SKU, so keep reasons to a small fixed set (Roblox caps unique SKUs).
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

	-- Analytics must never turn a completed grant into an error (receipt code will rely on this).
	local endingBalance = data.cash
	local logged, err = pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			"Cash",
			amount,
			endingBalance,
			Enum.AnalyticsEconomyTransactionType.Gameplay.Name,
			reason
		)
	end)
	if not logged then
		warn(`[Economy] analytics failed: {err}`)
	end
	return true
end

return EconomyService
