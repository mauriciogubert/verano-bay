--!strict
-- Yapp: what the anonymous tipster ("moss"), Rico, the bank and your mother write. A place that comes with a message goes on the map with one tap;
-- Rico's jobs are taken or refused here.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Feed = require(script.Parent.Parent.Feed)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)
local Marker = require(script.Parent.Parent.Marker)
local Threads = require(script.Parent.Parent.Threads)

local MINE = Color3.fromRGB(32, 142, 96)
local offerOpen = false
local TIPS = {
	jewelry = "%s just opened up. Glass cases, one tired guard. Think about it.",
	bank = "%s is open. Bring a drill and a reason to leave quickly.",
	watches = "%s has the watches out. Way up. Bring gloves.",
	casino = "%s is counting tonight. So should you.",
	airport = "Cargo on the ground at %s. Not for long.",
	exotic = "There's a car at %s nobody should leave alone.",
	train = "%s is rolling. It doesn't stop, so don't you.",
}

local function open(page: Frame, phone: any, argument: any): () -> ()
	local showing: string? = if type(argument) == "string" and Threads.get(argument) then argument else nil
	local layer = Kit.frame(page, UDim2.new(), UDim2.fromScale(1, 1))
	local draw: () -> ()

	local function drawList()
		local list = Kit.list(layer, 4, 10)
		if #Threads.all() == 0 then
			Kit.note(list, "No messages yet. Give it a minute; people talk.")
		end
		for _, t in Threads.all() do
			local last = t.list[#t.list]
			local row = Kit.row(list, {
				icon = t.icon,
				title = t.name,
				sub = (if last.mine then "You: " else "") .. last.text,
				subColor = if t.unread > 0 then Kit.WHITE else nil,
				height = 64,
				tap = function()
					showing = t.id
					draw()
				end,
			})
			row.title.Size -= UDim2.fromOffset(56, 0)
			row.sub.Size -= UDim2.fromOffset(20, 0)
			Kit.text(row.frame, last.time, 12, {
				color = Kit.SOFT,
				at = UDim2.new(1, -64, 0, 12),
				size = UDim2.fromOffset(52, 18),
				align = Enum.TextXAlignment.Right,
			})
			if t.unread > 0 then
				Kit.frame(row.frame, UDim2.new(1, -22, 0, 38), UDim2.fromOffset(10, 10), Kit.GREEN, 5)
			end
		end
	end

	local function drawThread(id: string)
		local t = Threads.get(id) :: Threads.Thread
		Threads.read(id)
		local bar = Kit.frame(layer, UDim2.fromOffset(14, 0), UDim2.new(1, -28, 0, 46), Kit.CARD, 14)
		Kit.icon(bar, t.icon, UDim2.fromOffset(44, 6), 34)
		Kit.text(bar, t.name, 17, { font = Kit.BOLD, at = UDim2.fromOffset(88, 13), size = UDim2.new(1, -96, 0, 20) })
		local back = Kit.button(bar, "<", Kit.CARD, function()
			showing = nil
			draw()
		end, UDim2.fromOffset(40, 46), UDim2.new())
		back.TextSize = 22
		local list = Kit.list(layer, 54, 10)
		for i, message in t.list do
			local holder = Kit.frame(list, UDim2.new(), UDim2.fromScale(1, 0))
			holder.AutomaticSize = Enum.AutomaticSize.Y
			holder.LayoutOrder = i
			local bubble =
				Kit.frame(holder, UDim2.new(), UDim2.fromScale(0.84, 0), if message.mine then MINE else Kit.CARD, 16)
			bubble.AutomaticSize = Enum.AutomaticSize.Y
			if message.mine then
				bubble.AnchorPoint = Vector2.new(1, 0)
				bubble.Position = UDim2.fromScale(1, 0)
			end
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 13), UDim.new(0, 12)
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 9), UDim.new(0, 9)
			pad.Parent = bubble
			local stack = Instance.new("UIListLayout")
			stack.Padding = UDim.new(0, 6)
			stack.SortOrder = Enum.SortOrder.LayoutOrder
			stack.Parent = bubble
			Kit.text(bubble, message.text, 15, { auto = true, size = UDim2.fromScale(1, 0) }).LayoutOrder = 1
			if message.at or message.job then
				local at = message.at
				local away = if at then `, {Route.distance((at - Jobs.here()).Magnitude)}` else ""
				local go = Kit.button(bubble, `{message.label or "On the map"}{away}`, Kit.BLUE, function()
					Marker.set(at, message.label, message.job)
					phone.openApp("maps")
				end, UDim2.new(1, 0, 0, 34))
				go.TextSize = 14
				go.TextTruncate = Enum.TextTruncate.AtEnd
				go.LayoutOrder = 2
			end
			if message.offer and offerOpen and i == #t.list then
				local both = Kit.frame(bubble, UDim2.new(), UDim2.new(1, 0, 0, 36))
				both.LayoutOrder = 3
				Kit.button(both, "I'm in", Kit.GREEN, function()
					offerOpen = false
					Net.fireServer("HustleAnswer", true)
					Threads.add("rico", "I'm in.", { mine = true })
				end, UDim2.new(0.5, -4, 1, 0))
				Kit.button(both, "No", Kit.LINE, function()
					offerOpen = false
					Net.fireServer("HustleAnswer", false)
					Threads.add("rico", "Not today.", { mine = true })
				end, UDim2.new(0.5, -4, 1, 0), UDim2.new(0.5, 4, 0, 0))
			end
			local when = Kit.text(
				bubble,
				message.time,
				11,
				{ color = Color3.fromRGB(176, 184, 204), size = UDim2.new(1, 0, 0, 13) }
			)
			when.LayoutOrder = 4
		end
		task.defer(function()
			list.CanvasPosition = Vector2.new(0, 1e6)
		end)
	end

	draw = function()
		layer:ClearAllChildren()
		if showing then
			drawThread(showing)
		else
			drawList()
		end
	end
	draw()
	local link = Threads.changed:Connect(function(_id: string)
		draw()
	end)
	return function()
		(link :: any):Disconnect()
	end
end

local function start(phone: any)
	Threads.changed:Connect(function(id: string, message: Threads.Message)
		if message.mine then
			Sfx.flat(Interface.sent)
		else
			local t = Threads.get(id)
			-- A robbery that just opened stays a little longer.
			phone.notify(
				"messages",
				if t then t.name else "Message",
				message.text,
				if message.job then 9 else nil,
				id,
				if t then t.icon else nil,
				if message.job or id == "rico" then "job" elseif id == "bank" then "money" else "message"
			)
		end
	end)
	Feed.on("hustle", function(p: any)
		offerOpen = p.state == "offer"
		Threads.add("rico", p.text, { at = p.at, label = p.label, offer = p.state == "offer" })
		if p.state == "on" and p.at then
			Marker.set(p.at, p.label)
		end
	end)
	Feed.on("bank", function(p: any)
		if p.n <= -1000 and p.why ~= "savings" then
			Threads.add("bank", `{Kit.cash(-p.n)} left your account. If this was you, wow. If not, also wow.`)
		end
	end)
	-- Somebody keeps an eye on the big ones.
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild("MapBlips")
		local function watch(blip: Instance)
			local id = blip:GetAttribute("RobberyId")
			local tip = TIPS[tostring(blip:GetAttribute("Kind"))]
			if type(id) ~= "string" then
				return
			end
			local was = blip:GetAttribute("State")
			blip:GetAttributeChangedSignal("State"):Connect(function()
				local now = blip:GetAttribute("State")
				if now == "OPEN" and was ~= "OPEN" and tip then
					local name = Marker.spell(tostring(blip:GetAttribute("Label")))
					local left = ((blip:GetAttribute("ClosesAt") :: number?) or 0) - Workspace:GetServerTimeNow()
					local minutes = if left > 0 then ` {math.max(1, math.round(left / 60))} min.` else ""
					if Players.LocalPlayer:GetAttribute("Police") == true then
						phone.notify("dispatch", "Dispatch", `{name} has the valuables out. Stay close.{minutes}`, 9)
					else
						Threads.add("moss", string.format(tip, name) .. minutes, { job = id, label = name })
					end
				end
				if now == "IN_PROGRESS" and was == "OPEN" then
					-- Not to whoever is standing in it.
					local root = Players.LocalPlayer.Character
						and Players.LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
					local spot = blip:GetAttribute("Position")
					if not (root and typeof(spot) == "Vector3" and (root.Position - spot).Magnitude < 220) then
						local name = Marker.spell(tostring(blip:GetAttribute("Label")))
						if Players.LocalPlayer:GetAttribute("Police") == true then
							phone.notify("dispatch", "Dispatch", `Robbery in progress at {name}.`, 8)
						else
							phone.notify(
								"messages",
								"Anonymous",
								`Somebody is hitting {name} right now. Stay clear, or don't.`,
								6,
								"moss",
								Art.apps.handler,
								"message"
							)
						end
					end
				end
				was = now
			end)
		end
		for _, blip in folder:GetChildren() do
			watch(blip)
		end
		task.wait(25)
		Threads.add(
			"moss",
			"You don't know me. When something worth your time opens, I write. Bank what you take: cash machines, or a safehouse for all of it."
		)
		task.wait(70)
		Threads.add("mom", "Are you eating? Your aunt says she saw you on the news. Wear a jacket. Love you")
	end)
end

return {
	id = "messages",
	title = "Yapp",
	icon = Art.apps.messages,
	order = 2,
	open = open,
	start = start,
	badge = Threads.unread,
	widget = function()
		local n = Threads.unread()
		return if n > 0 then { if n == 1 then "1 unread message" else `{n} unread messages` } else {}
	end,
}
