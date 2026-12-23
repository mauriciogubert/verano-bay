--!strict
-- Dispatch: the police band. Who they are after and where, alarms, arrests; and what they have on you.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Feed = require(script.Parent.Parent.Feed)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)
local Marker = require(script.Parent.Parent.Marker)

local player = Players.LocalPlayer
local NEAR = 1500
local lines: { { text: string, at: Vector3?, level: number, when: number } } = {}
local heard = Signal.new()
local alerts = false

local function open(page: Frame, phone: any): () -> ()
	local list = Kit.list(page, 4, 10)
	local function fill()
		Kit.clear(list)
		local stars = (player:GetAttribute("Heat") :: number?) or 0
		local known = {}
		for key, word in { Know_car = "your car", Know_clothes = "your clothes", Know_face = "your face" } do
			if player:GetAttribute(key) == true then
				table.insert(known, word)
			end
		end
		Kit.row(list, {
			icon = Art.apps.police,
			title = if stars == 0
				then "Nobody is after you"
				else `They want you: {math.min(stars, 5)} star{if stars == 1 then "" else "s"}`,
			sub = if stars == 0
				then "Keep it that way"
				elseif #known > 0 then "They know " .. table.concat(known, ", ")
				else "They don't know what you look like",
			subColor = if stars > 0 then Kit.ORANGE else Kit.GREEN,
			height = 64,
		})
		Kit.row(list, {
			title = "Alerts",
			sub = "Tell me about trouble within a mile",
			buttons = {
				{
					text = if alerts then "On" else "Off",
					color = if alerts then Kit.GREEN else Kit.LINE,
					tap = function()
						alerts = not alerts
						heard:Fire()
					end,
				},
			},
		})
		Kit.heading(list, "On the air")
		if #lines == 0 then
			Kit.note(list, "Static. A quiet night, or a broken antenna.")
		end
		for _, l in lines do
			local f = Kit.frame(list, UDim2.new(), UDim2.fromScale(1, 0), Kit.CARD, 14)
			f.AutomaticSize = Enum.AutomaticSize.Y
			f.LayoutOrder = 100
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 14), UDim.new(0, 12)
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 9), UDim.new(0, 9)
			pad.Parent = f
			local stack = Instance.new("UIListLayout")
			stack.Padding = UDim.new(0, 4)
			stack.Parent = f
			local ago = math.floor(os.clock() - l.when)
			local place = if l.at then `, {Route.distance((l.at - Jobs.here()).Magnitude)}` else ""
			Kit.text(f, (if ago < 60 then "Just now" else `{ago // 60} min ago`) .. place, 12, {
				color = if l.level >= 3 then Kit.RED else Kit.SOFT,
				font = Kit.BOLD,
				size = UDim2.new(1, 0, 0, 15),
			})
			Kit.text(f, l.text, 15, { auto = true, size = UDim2.fromScale(1, 0) })
			if l.at then
				local at = l.at
				Kit.button(f, "Show on the map", Kit.LINE, function()
					Marker.set(at, "Police call")
					phone.openApp("maps")
				end, UDim2.new(1, 0, 0, 30)).TextSize =
					13
			end
		end
	end
	fill()
	local links: { any } = { heard:Connect(fill) }
	for _, name in { "Heat", "Know_car", "Know_clothes", "Know_face" } do
		table.insert(links, player:GetAttributeChangedSignal(name):Connect(fill))
	end
	return function()
		for _, l in links do
			l:Disconnect()
		end
	end
end

local function start(phone: any)
	Feed.on("radio", function(p: any)
		table.insert(lines, 1, { text = p.text, at = p.at, level = p.level or 0, when = os.clock() })
		if #lines > 25 then
			table.remove(lines)
		end
		heard:Fire()
		local close = p.at and (p.at - Jobs.here()).Magnitude < NEAR
		if (alerts and close) or player:GetAttribute("Police") == true then
			phone.notify("dispatch", "Dispatch", p.text)
		end
	end)
end

return { id = "dispatch", title = "Dispatch", icon = Art.apps.police, order = 12, open = open, start = start }
