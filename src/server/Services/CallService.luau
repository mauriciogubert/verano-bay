--!strict
-- CallService: phone calls between players and who hears whom. Chat only reaches people within Config/Phone.chatRange;
-- two players on a call read each other wherever they are. Attributes: OnCall = the other one's UserId.
-- PhoneSync "call": { state = "ringing" | "incoming" | "talking" | "over", id, name, why? }.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local Config = require(ReplicatedStorage.Shared.Config.Phone)
local Calls = require(ReplicatedStorage.Shared.Logic.Calls)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local PlayerPositions = require(script.Parent.Parent.Util.PlayerPositions)

local CallService = {}
local board = Calls.new()

local function tell(player: Player?, state: string, other: Player?, why: string?)
	if player and player.Parent == Players then
		Net.fireClient("PhoneSync", player, "call", {
			state = state,
			id = if other then other.UserId else 0,
			name = if other then other.DisplayName else "",
			why = why,
		})
	end
end

local function mark(id: number)
	local player = Players:GetPlayerByUserId(id)
	if player then
		player:SetAttribute("OnCall", Calls.with(board, id))
	end
end

local function able(player: Player): boolean
	return player:GetAttribute("Jailed") ~= true and player:GetAttribute("Downed") ~= true
end

function CallService:Dial(player: Player, id: number)
	local other = Players:GetPlayerByUserId(id)
	if other == nil or not able(player) then
		return
	end
	if not able(other) then
		tell(player, "over", other, "Can't come to the phone")
		return
	end
	local why = Calls.dial(board, player.UserId, id, os.clock())
	if why then
		tell(player, "over", other, why)
		return
	end
	tell(player, "ringing", other)
	tell(other, "incoming", player)
end

function CallService:Answer(player: Player, yes: boolean)
	if not yes then
		CallService:End(player, "Declined")
		return
	end
	local caller = Calls.answer(board, player.UserId, os.clock())
	if caller then
		mark(caller)
		mark(player.UserId)
		local from = Players:GetPlayerByUserId(caller)
		tell(player, "talking", from)
		tell(from, "talking", player)
	end
end

function CallService:End(player: Player, why: string?)
	local call = Calls.hang(board, player.UserId)
	if call then
		local otherId = Calls.other(call, player.UserId)
		mark(player.UserId)
		mark(otherId)
		local other = Players:GetPlayerByUserId(otherId)
		tell(player, "over", other)
		tell(other, "over", player, why or (if call.talking then "Hung up" else "Missed call"))
	end
end

function CallService:Hears(from: number, to: number): boolean
	local a, b = Players:GetPlayerByUserId(from), Players:GetPlayerByUserId(to)
	local pa = if a then PlayerPositions.of(a) else nil
	local pb = if b then PlayerPositions.of(b) else nil
	return Calls.hears(board, from, to, if pa and pb then (pa - pb).Magnitude else nil, Config.chatRange)
end

-- For tests in Studio, where there is one player.
function CallService:Board(): Calls.Board
	return board
end

function CallService:Init()
	Net.onServerEvent("CallDial", function(player: Player, id: number)
		CallService:Dial(player, id)
	end)
	Net.onServerEvent("CallAnswer", function(player: Player, yes: boolean)
		CallService:Answer(player, yes)
	end)
	Net.onServerEvent("CallEnd", function(player: Player)
		CallService:End(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		CallService:End(player, "The line went dead")
	end)
	local function watch(player: Player)
		for _, name in { "Jailed", "Downed" } do
			player:GetAttributeChangedSignal(name):Connect(function()
				if player:GetAttribute(name) == true then
					CallService:End(player, "The line went dead")
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

function CallService:Start()
	task.spawn(function()
		local channels = TextChatService:WaitForChild("TextChannels", 30)
		local general = channels and channels:WaitForChild("RBXGeneral", 30)
		if general and general:IsA("TextChannel") then
			general.ShouldDeliverCallback = function(message: TextChatMessage, reader: TextSource)
				local from = message.TextSource
				return from == nil or CallService:Hears(from.UserId, reader.UserId)
			end
		end
	end)
	task.spawn(function()
		while task.wait(1) do
			for _, call in Calls.expire(board, os.clock(), Config.ringSeconds) do
				local a, b = Players:GetPlayerByUserId(call.a), Players:GetPlayerByUserId(call.b)
				tell(a, "over", b, "No answer")
				tell(b, "over", a, "Missed call")
			end
		end
	end)
end

return CallService
