--!strict
-- SocialService (GAME_PROMPT 7.12): crews and passive mode.
--   * Crews: a leader plus up to 3 more. CrewInvite(userId) -> the target gets
--     CrewInvited(leaderUserId, leaderName) and answers with CrewAnswer(leaderUserId,
--     accept) within 60 s. A member's Crew attribute is the leader's UserId as a
--     string. Crew members can't hurt each other (HealthService), see each other on the
--     minimap (TeamService blips) and may drive each other's cars (GarageService).
--     When the leader leaves, the longest-standing member leads.
--   * Passive: SetPassive(on). Turning it on needs the Criminals team, Heat 0, not
--     standing in a robbery and 30 s since the last change; turning it off always
--     works. Any Heat or stepping into a robbery turns it off. Players below rank 3
--     join passive. While passive you can't shoot (WeaponService), players can't hurt
--     you (HealthService) and crashes don't damage your car (VehicleService).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Net = require(ReplicatedStorage.Shared.Net.Net)
local DataService = require(script.Parent.DataService)
local ProgressionService = require(script.Parent.ProgressionService)
local Analytics = require(script.Parent.Parent.Util.Analytics)
local Notify = require(script.Parent.Parent.Util.Notify)
local Zones = require(script.Parent.Parent.Util.Zones)

local CREW_MAX = 4
local INVITE_SECONDS = 60
local PASSIVE_COOLDOWN = 30
local NEW_PLAYER_RANK = 3
local COMBAT_LOCK = 10 -- s after hurting or being hurt by a player before passive can go on

local SocialService = {}

-- crews[leaderUserId] = members in join order, leader first
local crews: { [number]: { Player } } = {}
local invites: { [Player]: { [number]: number } } = {} -- target -> leaderUserId -> expires (os.clock)
local passiveChangedAt: { [Player]: number } = {}

local function crewOf(player: Player): (number?, { Player }?)
	local id = tonumber(player:GetAttribute("Crew") :: string?)
	if id and crews[id] then
		return id, crews[id]
	end
	return nil, nil
end

local function publish(id: number)
	local members = crews[id]
	if members == nil then
		return
	end
	for _, p in members do
		p:SetAttribute("Crew", tostring(id))
	end
end

local function leave(player: Player)
	local id, members = crewOf(player)
	player:SetAttribute("Crew", nil)
	if id == nil or members == nil then
		return
	end
	local index = table.find(members, player)
	if index then
		table.remove(members, index)
	end
	crews[id] = nil
	if #members <= 1 then
		for _, p in members do
			p:SetAttribute("Crew", nil)
			Notify.send(p, "Your crew broke up", "info")
		end
		return
	end
	local newLeader = members[1]
	crews[newLeader.UserId] = members
	publish(newLeader.UserId)
	for _, p in members do
		Notify.send(
			p,
			`{player.DisplayName} left the crew`
				.. (if id == player.UserId then `; {newLeader.DisplayName} leads` else ""),
			"info"
		)
	end
end

local function onInvite(player: Player, userId: number)
	local target = Players:GetPlayerByUserId(userId)
	if target == nil or target == player then
		return
	end
	if player:GetAttribute("Police") == true or target:GetAttribute("Police") == true then
		Notify.send(player, "Cops on duty can't be in crews", "bad")
		return
	end
	local id, members = crewOf(player)
	if id and id ~= player.UserId then
		Notify.send(player, "Only your crew leader can invite", "bad")
		return
	end
	if members and #members >= CREW_MAX then
		Notify.send(player, `Crews are {CREW_MAX} players at most`, "bad")
		return
	end
	if crewOf(target) ~= nil then
		Notify.send(player, `{target.DisplayName} is already in a crew`, "bad")
		return
	end
	invites[target] = invites[target] or {}
	local pending = invites[target]
	if pending[player.UserId] and pending[player.UserId] > os.clock() then
		return -- already invited
	end
	pending[player.UserId] = os.clock() + INVITE_SECONDS
	Net.fireClient("CrewInvited", target, player.UserId, player.DisplayName)
	Notify.send(player, `Invited {target.DisplayName}`, "info")
end

local function onAnswer(player: Player, leaderUserId: number, accept: boolean)
	local pending = invites[player]
	local expires = pending and pending[leaderUserId]
	if pending == nil or expires == nil then
		return
	end
	pending[leaderUserId] = nil
	local leader = Players:GetPlayerByUserId(leaderUserId)
	if not accept or leader == nil then
		if leader then
			Notify.send(leader, `{player.DisplayName} declined`, "info")
		end
		return
	end
	if expires < os.clock() then
		Notify.send(player, "That invite ran out", "bad")
		return
	end
	if crewOf(player) ~= nil then
		return
	end
	if player:GetAttribute("Police") == true or leader:GetAttribute("Police") == true then
		Notify.send(player, "Cops on duty can't be in crews", "bad")
		return
	end
	local id, members = crewOf(leader)
	if id and id ~= leader.UserId then
		return -- they joined someone else's crew since
	end
	if members == nil then
		members = { leader }
		crews[leader.UserId] = members
	end
	if #members >= CREW_MAX then
		Notify.send(player, "That crew is full", "bad")
		return
	end
	table.insert(members, player)
	invites[player] = nil
	Analytics.count(player, "CrewJoined", tostring(#members))
	publish(leader.UserId)
	for _, p in members do
		Notify.send(p, `{player.DisplayName} joined the crew`, "good")
	end
end

local function inRobbery(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return false
	end
	for _, volume in CollectionService:GetTagged("RobberyVolume") do
		if volume:IsA("BasePart") and Zones.contains(volume, root.Position) then
			return true
		end
	end
	return false
end

-- Returns whether passive mode is now `on`, and why not.
function SocialService:SetPassive(player: Player, on: boolean, force: boolean?): (boolean, string?)
	if (player:GetAttribute("Passive") == true) == on then
		return true, nil
	end
	if on and not force then
		if player:GetAttribute("Police") == true then
			return false, "Cops can't be passive"
		end
		if ((player:GetAttribute("Heat") :: number?) or 0) > 0 then
			return false, "Lose your Heat first"
		end
		if inRobbery(player) then
			return false, "Not during a robbery"
		end
		local combat = player:GetAttribute("CombatAt")
		if type(combat) == "number" and Workspace:GetServerTimeNow() - combat < COMBAT_LOCK then
			return false, "Not in the middle of a fight"
		end
		local left = PASSIVE_COOLDOWN - (os.clock() - (passiveChangedAt[player] or -math.huge))
		if left > 0 then
			return false, `Wait {math.ceil(left)} s`
		end
	end
	passiveChangedAt[player] = os.clock()
	player:SetAttribute("Passive", on)
	return true, nil
end

-- Debug and tests.
function SocialService:GetCrew(player: Player): { Player }?
	local _, members = crewOf(player)
	return members
end

function SocialService:Init()
	Net.onServerEvent("CrewInvite", onInvite)
	Net.onServerEvent("CrewAnswer", onAnswer)
	Net.onServerEvent("CrewLeave", leave)
	Net.onServerEvent("SetPassive", function(player: Player, on: boolean)
		local ok, why = SocialService:SetPassive(player, on)
		if not ok then
			Notify.send(player, why or "Can't change passive mode", "bad")
		else
			Notify.send(player, if on then "Passive mode on" else "Passive mode off", "info")
		end
	end)
end

function SocialService:Start()
	local function setup(player: Player)
		-- Going on duty leaves your crew.
		player:GetAttributeChangedSignal("Police"):Connect(function()
			if player:GetAttribute("Police") == true and crewOf(player) ~= nil then
				leave(player)
				Notify.send(player, "You left your crew to go on duty", "info")
			end
		end)
		player:GetAttributeChangedSignal("Heat"):Connect(function()
			if ((player:GetAttribute("Heat") :: number?) or 0) > 0 and player:GetAttribute("Passive") == true then
				SocialService:SetPassive(player, false)
				Notify.send(player, "Passive mode off: you're wanted", "heat")
			end
		end)
		task.spawn(function()
			-- New players start passive once their data (and so their rank) is in.
			for _ = 1, 50 do
				if DataService:GetData(player) or player.Parent ~= Players then
					break
				end
				task.wait(0.2)
			end
			if
				player.Parent == Players
				and DataService:GetData(player)
				and ProgressionService:GetRank(player) < NEW_PLAYER_RANK
			then
				SocialService:SetPassive(player, true, true)
				passiveChangedAt[player] = nil -- may turn it off and on freely at first
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		setup(p)
	end
	Players.PlayerAdded:Connect(setup)
	Players.PlayerRemoving:Connect(function(player: Player)
		leave(player)
		invites[player] = nil
		passiveChangedAt[player] = nil
		for _, pending in invites do
			pending[player.UserId] = nil
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("Passive") == true and inRobbery(p) then
					SocialService:SetPassive(p, false)
					Notify.send(p, "Passive mode off: robbery", "heat")
				end
			end
		end
	end)
end

return SocialService
