--!strict
-- Contacts: everybody in the city who picks up. Other players (then you read each other's chat from anywhere), and the
-- people who do things for money.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)
local Line = require(script.Parent.Parent.Line)
local Marker = require(script.Parent.Parent.Marker)
local Threads = require(script.Parent.Parent.Threads)

local player = Players.LocalPlayer
local seen = 0

local function open(page: Frame, phone: any): () -> ()
	seen = #Line.missed
	local list = Kit.list(page, 4, 10)
	local function fill()
		Kit.clear(list)
		if Line.state ~= "idle" then
			Kit.row(list, {
				userId = Line.id,
				title = Line.name,
				sub = if Line.state == "talking" then "On the phone" else "Ringing",
				subColor = Kit.GREEN,
				buttons = {
					{
						text = "Open",
						color = Kit.GREEN,
						tap = function()
							phone.openApp("call")
						end,
					},
				},
			})
		end
		Kit.heading(list, "People")
		local any = false
		for _, p in Players:GetPlayers() do
			if p ~= player then
				any = true
				local missed = 0
				for _, call in Line.missed do
					missed += if call.id == p.UserId then 1 else 0
				end
				Kit.row(list, {
					userId = p.UserId,
					title = p.DisplayName,
					sub = if missed > 0
						then (if missed == 1 then "Missed call" else `{missed} missed calls`)
						elseif p:GetAttribute("Jailed") == true then "In prison"
						else "Available",
					subColor = if missed > 0 then Kit.RED else nil,
					buttons = {
						{
							text = "Call",
							color = Kit.GREEN,
							tap = function()
								Line.dial(p.UserId, p.DisplayName)
								phone.openApp("call")
							end,
						},
					},
				})
			end
		end
		if not any then
			Kit.note(list, "Nobody else is in the city right now.")
		end
		Kit.heading(list, "Services")
		Kit.row(list, {
			icon = Art.apps.taxi,
			title = "Verano Cab",
			sub = "Anywhere, for money",
			buttons = {
				{
					text = "Call",
					color = Kit.GREEN,
					tap = function()
						phone.openApp("ride", "cab")
					end,
				},
			},
		})
		Kit.row(list, {
			icon = Art.apps.mechanic,
			title = "Gil, mechanic",
			sub = "Fixes the car next to you",
			buttons = {
				{
					text = "Call",
					color = Kit.GREEN,
					tap = function()
						Net.fireServer("FixCar")
						phone.close()
					end,
				},
			},
		})
		Kit.row(list, {
			icon = Art.apps.handler,
			title = "Anonymous",
			sub = "Knows what's open",
			buttons = {
				{
					text = "Call",
					color = Kit.GREEN,
					tap = function()
						local best: any = nil
						for _, job in Jobs.all() do
							if job.open and job.state ~= "IN_PROGRESS" then
								best = job
								break
							end
						end
						if best then
							local name = Marker.spell(best.name)
							Threads.add(
								"moss",
								`Closest thing to you is {name}, {Route.distance(best.away)}. {best.status}.`,
								{ job = best.id, label = name }
							)
						else
							Threads.add("moss", "Everything's shut. Go buy a sandwich.")
						end
						phone.openApp("messages", "moss")
					end,
				},
			},
		})
		Kit.row(list, {
			icon = Art.apps.jobs,
			title = "Rico",
			sub = "Cars and packages, no questions",
			buttons = {
				{
					text = "Call",
					color = Kit.GREEN,
					tap = function()
						Threads.add("rico", "Got anything for me?", { mine = true })
						Net.fireServer("HustleAsk")
						phone.openApp("messages", "rico")
					end,
				},
			},
		})
	end
	fill()
	local links: { any } = {
		Line.changed:Connect(fill),
		Players.PlayerAdded:Connect(fill),
		Players.PlayerRemoving:Connect(function()
			task.defer(fill)
		end),
	}
	return function()
		for _, l in links do
			l:Disconnect()
		end
	end
end

return {
	id = "contacts",
	title = "Contacts",
	icon = Art.apps.contacts,
	order = 3,
	open = open,
	badge = function()
		return math.max(#Line.missed - seen, 0)
	end,
	widget = function()
		local n = #Line.missed - seen
		return if n > 0 then { `Missed call from {Line.missed[1].name}` } else {}
	end,
}
