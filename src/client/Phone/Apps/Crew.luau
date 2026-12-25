--!strict
-- Crew: invite people who are online, answer invites, leave, ask friends to join.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Kit = require(script.Parent.Parent.Kit)

local player = Players.LocalPlayer
local invites: { { id: number, name: string, expires: number } } = {}
local changed = Signal.new()

local function pending(): number
	for i = #invites, 1, -1 do
		if invites[i].expires < os.clock() then
			table.remove(invites, i)
		end
	end
	return #invites
end

local function answer(invite: any, yes: boolean)
	Net.fireServer("CrewAnswer", invite.id, yes)
	local i = table.find(invites, invite)
	if i then
		table.remove(invites, i)
	end
	changed:Fire()
end

local function open(page: Frame): () -> ()
	local list = Kit.list(page, 4, 10)
	local function fill()
		Kit.clear(list)
		pending()
		for _, invite in invites do
			Kit.row(list, {
				icon = Art.apps.crew,
				title = invite.name,
				sub = "wants you in their crew",
				buttons = {
					{
						text = "Join",
						color = Kit.GREEN,
						tap = function()
							answer(invite, true)
						end,
					},
					{
						text = "No",
						color = Kit.LINE,
						tap = function()
							answer(invite, false)
						end,
					},
				},
			})
		end
		local crew = player:GetAttribute("Crew")
		if type(crew) == "string" and crew ~= "" then
			Kit.heading(list, "Your crew")
			for _, p in Players:GetPlayers() do
				if p:GetAttribute("Crew") == crew then
					Kit.row(
						list,
						{ title = p.DisplayName, sub = if tostring(p.UserId) == crew then "Leader" else "Member" }
					)
				end
			end
			Kit.button(list, "Leave the crew", Kit.RED, function()
				Net.fireServer("CrewLeave")
			end, UDim2.new(1, 0, 0, 40)).LayoutOrder =
				500
		end
		Kit.heading(list, "Online now")
		local any = false
		for _, p in Players:GetPlayers() do
			if p ~= player and (p:GetAttribute("Crew") == nil or p:GetAttribute("Crew") == "") then
				any = true
				Kit.row(list, {
					title = p.DisplayName,
					sub = "Free",
					buttons = {
						{
							text = "Invite",
							tap = function()
								Net.fireServer("CrewInvite", p.UserId)
							end,
						},
					},
				})
			end
		end
		if not any then
			Kit.note(list, "Nobody else is free right now.")
		end
		Kit.button(list, "Invite friends to the game", Kit.BLUE, function()
			task.spawn(function()
				local ok, can = pcall(function()
					return SocialService:CanSendGameInviteAsync(player)
				end)
				if ok and can then
					SocialService:PromptGameInvite(player)
				end
			end)
		end, UDim2.new(1, 0, 0, 40)).LayoutOrder =
			501
	end
	fill()
	local connections = {
		changed:Connect(fill),
		Players.PlayerAdded:Connect(fill),
		Players.PlayerRemoving:Connect(function()
			task.defer(fill)
		end),
	}
	for _, p in Players:GetPlayers() do
		table.insert(connections, p:GetAttributeChangedSignal("Crew"):Connect(fill))
	end
	return function()
		for _, c in connections do
			(c :: any):Disconnect()
		end
	end
end

local function start(phone: any)
	Net.onClientEvent("CrewInvited", function(leaderUserId: number, name: string)
		table.insert(invites, { id = leaderUserId, name = name, expires = os.clock() + 60 })
		phone.notify("crew", "Crew", `{name} wants you in their crew`)
		changed:Fire()
	end)
end

return { id = "crew", title = "Crew", icon = Art.apps.crew, order = 8, open = open, badge = pending, start = start }
