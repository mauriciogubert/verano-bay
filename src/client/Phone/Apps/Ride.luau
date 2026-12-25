--!strict
-- Hitch: a car that takes you anywhere on the island. Pick where, pick who, watch it come. Not while you are wanted.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Config = require(ReplicatedStorage.Shared.Config.Phone)
local Logic = require(ReplicatedStorage.Shared.Logic.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Feed = require(script.Parent.Parent.Feed)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)
local Marker = require(script.Parent.Parent.Marker)

local player = Players.LocalPlayer
local CENTRE = Enum.TextXAlignment.Center
local ICONS = { cab = "taxi", hitch = "ride", black = "handler" }
-- What people ask for, by map blip.
local PLACES = {
	"hospital",
	"dealer",
	"casino",
	"bank",
	"jewelry",
	"airport",
	"mods",
	"gunshop",
	"clothes",
	"barber",
	"safehouse",
}

type State = { state: string, kind: string?, tier: string?, model: Model?, why: string? }
local now: State = { state = "idle" }
local changed = Signal.new()

type Goal = { at: Vector3, label: string }

local function awayFrom(at: Vector3): number
	local here = Jobs.here()
	return Vector3.new(at.X - here.X, 0, at.Z - here.Z).Magnitude
end

local function goals(): { Goal }
	local list: { Goal } = {}
	local mark = player:GetAttribute("Waypoint")
	if typeof(mark) == "Vector3" then
		table.insert(list, { at = mark, label = `Your marker: {Logic.area(mark)}` })
	end
	for _, kind in PLACES do
		local at, label = Marker.nearest(kind, Jobs.here())
		if at then
			table.insert(list, { at = at, label = Marker.spell(label) })
		end
	end
	local seen: { [string]: boolean } = {}
	for _, a in Config.areas do
		local name = a[1] :: string
		if not seen[name] then
			seen[name] = true
			table.insert(list, { at = Vector3.new(a[2], 0, a[3]), label = (string.gsub(name, "^%l", string.upper)) })
		end
	end
	return list
end

local function open(page: Frame, _phone: any, argument: any): () -> ()
	local goal: Goal? = nil
	local layer = Kit.frame(page, UDim2.new(), UDim2.fromScale(1, 1))
	local live: TextLabel? = nil
	local draw: () -> ()

	local function drawTrip()
		local words = {
			coming = { "On the way", "Stay near the road." },
			waiting = { "Your ride is here", "It glows blue. Get in on the passenger side." },
			driving = { "On the road", "Sit back." },
			there = { "Almost there", "Mind the door." },
		}
		local w = words[now.state] or { "On the way", "" }
		if now.kind == "tow" then
			w = { "Tow Bros are coming", "They bring it to the road next to you." }
		end
		local icon = if now.kind == "tow" then Art.apps.delivery else Art.apps[ICONS[now.tier or "hitch"]]
		Kit.icon(layer, icon, UDim2.new(0.5, -55, 0, 40), 110)
		Kit.text(layer, w[1], 24, {
			font = Kit.HEAVY,
			align = CENTRE,
			at = UDim2.fromOffset(10, 170),
			size = UDim2.new(1, -20, 0, 30),
		})
		Kit.text(layer, w[2], 16, {
			color = Kit.SOFT,
			align = CENTRE,
			wrap = true,
			at = UDim2.fromOffset(24, 204),
			size = UDim2.new(1, -48, 0, 44),
		})
		live = Kit.text(layer, "", 40, {
			font = Kit.HEAVY,
			color = Kit.BLUE,
			align = CENTRE,
			at = UDim2.fromOffset(10, 262),
			size = UDim2.new(1, -20, 0, 48),
		})
		if now.kind ~= "tow" and (now.state == "coming" or now.state == "waiting") then
			Kit.button(layer, "Cancel", Kit.LINE, function()
				Net.fireServer("RideCancel")
			end, UDim2.new(1, -60, 0, 46), UDim2.fromOffset(30, 340))
		end
	end

	local function drawTiers(to: Goal)
		local list = Kit.list(layer, 4, 10)
		local away = awayFrom(to.at)
		Kit.row(list, {
			icon = Art.apps.maps,
			title = to.label,
			sub = Route.distance(away),
			buttons = {
				{
					text = "Change",
					color = Kit.LINE,
					tap = function()
						goal = nil
						draw()
					end,
				},
			},
		})
		Kit.heading(list, "Who takes you")
		for _, tier in Config.tiers do
			Kit.row(list, {
				icon = Art.apps[ICONS[tier.id]],
				title = `{tier.name}  {Kit.cash(Logic.fare(tier, away))}`,
				sub = tier.sub,
				height = 64,
				buttons = {
					{
						text = "Book",
						color = if tier.id == argument then Kit.GREEN else Kit.BLUE,
						tap = function()
							Net.fireServer("RideBook", tier.id, to.at)
						end,
					},
				},
			})
		end
		Kit.note(list, "You pay when you get in. The driver waits a minute. Friends can ride along.")
	end

	local function drawGoals()
		local list = Kit.list(layer, 4, 10)
		Kit.heading(list, "Where to?")
		if typeof(player:GetAttribute("Waypoint")) ~= "Vector3" then
			Kit.note(list, "Tip: put a marker on the map and it shows up here.")
		end
		for _, g in goals() do
			local away = awayFrom(g.at)
			if away >= Config.ride.least then
				Kit.row(list, {
					title = g.label,
					sub = Route.distance(away),
					height = 50,
					tap = function()
						goal = g
						draw()
					end,
				})
			end
		end
	end

	draw = function()
		layer:ClearAllChildren()
		live = nil
		if now.state ~= "idle" and now.state ~= "over" then
			drawTrip()
		elseif goal then
			drawTiers(goal)
		else
			drawGoals()
		end
	end
	draw()
	local link = changed:Connect(draw)
	local beat = RunService.Heartbeat:Connect(function()
		local label = live
		if label then
			local root = if now.model then now.model.PrimaryPart else nil
			label.Text = if root and now.state == "coming" then Route.distance(awayFrom(root.Position)) else ""
		end
	end)
	return function()
		(link :: any):Disconnect()
		beat:Disconnect()
	end
end

local function start(phone: any)
	Feed.on("ride", function(p: any)
		now = p
		if p.state == "over" then
			if p.why then
				phone.notify("ride", if p.kind == "tow" then "Tow Bros" else "Hitch", p.why)
			end
		elseif p.state == "waiting" then
			phone.notify("ride", "Hitch", "Your ride is here. It glows blue.", 8)
		end
		changed:Fire()
	end)
end

return { id = "ride", title = "Hitch", icon = Art.apps.ride, order = 9, open = open, start = start }
