--!strict
-- Settings: which side you are on, passive mode.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Kit = require(script.Parent.Parent.Kit)

local player = Players.LocalPlayer

local function open(page: Frame): () -> ()
	local list = Kit.list(page, 4, 10)
	local function fill()
		Kit.clear(list)
		local cop = player:GetAttribute("Police") == true
		local passive = player:GetAttribute("Passive") == true
		Kit.heading(list, "Your side")
		Kit.row(list, {
			icon = Art.apps.handler,
			title = "Criminal",
			sub = if cop then "Rob, steal, get away" else "That's you",
			buttons = if cop
				then {
					{
						text = "Switch",
						tap = function()
							Net.fireServer("SetTeam", "Criminals")
						end,
					},
				}
				else nil,
		})
		Kit.row(list, {
			icon = Art.apps.team,
			title = "Police officer",
			sub = if cop then "That's you" else "Keep the streets clean",
			buttons = if cop
				then nil
				else {
					{
						text = "Join",
						tap = function()
							Net.fireServer("SetTeam", "Police")
						end,
					},
				},
		})
		Kit.note(
			list,
			"To join the police you need no stars and an empty bag. About a third of the server can be police."
		)
		Kit.heading(list, "Passive mode")
		Kit.row(list, {
			icon = Art.apps.passive,
			title = if passive then "On" else "Off",
			sub = "Players can't shoot you",
			buttons = {
				{
					text = if passive then "Turn off" else "Turn on",
					color = if passive then Kit.LINE else Kit.BLUE,
					tap = function()
						Net.fireServer("SetPassive", not passive)
					end,
				},
			},
		})
		Kit.note(
			list,
			"You can't shoot players either, and crashes don't damage your car. Any star or robbery turns it off."
		)
	end
	fill()
	local a = player:GetAttributeChangedSignal("Police"):Connect(fill)
	local b = player:GetAttributeChangedSignal("Passive"):Connect(fill)
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

return { id = "settings", title = "Settings", icon = Art.apps.settings, order = 14, open = open }
