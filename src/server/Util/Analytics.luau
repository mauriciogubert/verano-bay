--!strict
-- Analytics (GAME_PROMPT 7.13): the only code that calls AnalyticsService. Every call
-- is wrapped so analytics can never break gameplay. Events only record from a
-- published server; Studio playtests are no-ops.
--   * Economy: one currency, "Cash". transactionType comes from
--     Config/Economy.transactionTypes[reason] (Gameplay or Shop), itemSku = reason.
--   * Onboarding funnel (one-time): 1 Joined, 2 First robbery step, 3 First deposit,
--     4 Reached rank 2.
--   * Robbery funnel (recurring, one session per robbery run per player):
--     1 Started, 2 Alarm, 3 Paid, 4 Banked.
--   * Custom counters, batched every 30 s: Arrest, JailEscape, PoliceJoin, CarBought,
--     CrewJoined (CustomField01 = detail).

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)

local CURRENCY = "Cash"
local FLUSH_SECONDS = 30
local ONBOARDING = { "Joined", "First robbery step", "First deposit", "Reached rank 2" }
local ROBBERY_STEPS = { "Started", "Alarm", "Paid", "Banked" }

local Analytics = {}

local robberySessions: { [Player]: string } = {}
local pending: { [Player]: { [string]: { value: number, detail: string? } } } = {}

local function safely(what: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn(`[Analytics] {what} failed: {err}`)
	end
end

local function fields(detail: string?): { [string]: string }?
	if detail == nil then
		return nil
	end
	return { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = detail }
end

-- A change to banked cash. amount > 0; balance is the cash AFTER the change.
function Analytics.economy(player: Player, source: boolean, amount: number, balance: number, reason: string)
	local kind = (Economy.transactionTypes :: { [string]: string })[reason] or (if source then "Gameplay" else "Shop")
	safely("economy", function()
		AnalyticsService:LogEconomyEvent(
			player,
			if source then Enum.AnalyticsEconomyFlowType.Source else Enum.AnalyticsEconomyFlowType.Sink,
			CURRENCY,
			amount,
			balance,
			(Enum.AnalyticsEconomyTransactionType :: any)[kind].Name,
			reason
		)
	end)
end

function Analytics.onboarding(player: Player, step: number)
	local name = ONBOARDING[step]
	if name == nil then
		return
	end
	safely("onboarding", function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

-- Robbery funnel. Step 1 opens a new session; later steps use the open one.
function Analytics.robbery(player: Player, step: number, robbery: string?)
	if step == 1 then
		robberySessions[player] = HttpService:GenerateGUID(false)
	end
	local session = robberySessions[player]
	local name = ROBBERY_STEPS[step]
	if session == nil or name == nil then
		return
	end
	safely("robbery funnel", function()
		AnalyticsService:LogFunnelStepEvent(player, "Robbery", session, step, name, fields(robbery))
	end)
	if step == #ROBBERY_STEPS then
		robberySessions[player] = nil
	end
end

-- A batched counter (flushed every 30 s and when the player leaves).
function Analytics.count(player: Player, event: string, detail: string?)
	pending[player] = pending[player] or {}
	local key = event .. "|" .. (detail or "")
	local bucket = pending[player][key]
	if bucket == nil then
		bucket = { value = 0, detail = detail }
		pending[player][key] = bucket
	end
	bucket.value += 1
end

local function flush(player: Player)
	local buckets = pending[player]
	pending[player] = nil
	if buckets == nil then
		return
	end
	for key, bucket in buckets do
		local event = string.split(key, "|")[1]
		safely("custom", function()
			AnalyticsService:LogCustomEvent(player, event, bucket.value, fields(bucket.detail))
		end)
	end
end

Players.PlayerAdded:Connect(function(player: Player)
	Analytics.onboarding(player, 1)
end)
Players.PlayerRemoving:Connect(function(player: Player)
	flush(player)
	robberySessions[player] = nil
end)
task.spawn(function()
	while true do
		task.wait(FLUSH_SECONDS)
		for player in pending do
			flush(player)
		end
	end
end)

return Analytics
