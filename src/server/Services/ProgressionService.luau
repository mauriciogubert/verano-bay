--!strict
-- Rank and XP (GAME_PROMPT 7.9). Clients see the player attributes Rank, XP (into the
-- current rank) and XPNext (needed for the next rank; 0 at the max rank).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Progression = require(ReplicatedStorage.Shared.Logic.Progression)
local DataService = require(script.Parent.DataService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)

local ProgressionService = {}

local function publish(player: Player, xp: number)
	local rank, into, need = Progression.rankForXp(xp)
	player:SetAttribute("Rank", rank)
	player:SetAttribute("XP", into)
	player:SetAttribute("XPNext", need)
end

function ProgressionService:AddXP(player: Player, amount: number, reason: string)
	local data = DataService:GetData(player)
	if data == nil or amount <= 0 or amount ~= amount then
		return
	end
	amount = math.floor(amount)
	local before = data.rank
	data.xp += amount
	data.rank = (Progression.rankForXp(data.xp))
	publish(player, data.xp)
	print(`[XP] +{amount} to {player.Name} ({reason}), rank {data.rank}`)
	if data.rank > before then
		Notify.send(player, `Rank up! You're rank {data.rank}`, "good")
		if data.rank >= 2 then
			Analytics.onboarding(player, 4)
		end
	end
end

function ProgressionService:GetRank(player: Player): number
	local data = DataService:GetData(player)
	return if data then data.rank else 1
end

function ProgressionService:HasRank(player: Player, rank: number): boolean
	return ProgressionService:GetRank(player) >= rank
end

function ProgressionService:Init()
	DataService.Loaded:Connect(function(player: Player, data)
		data.rank = (Progression.rankForXp(data.xp))
		publish(player, data.xp)
	end)
end

return ProgressionService
