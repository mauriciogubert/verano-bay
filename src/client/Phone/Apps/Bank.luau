--!strict
-- BuckUp: the account, what is still in the bag, the nearest cash machine, an open bill, savings and the statement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Config = require(ReplicatedStorage.Shared.Config.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Feed = require(script.Parent.Parent.Feed)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)
local Marker = require(script.Parent.Parent.Marker)

local player = Players.LocalPlayer
local WHAT: { [string]: string } = {
	bank = "Cash paid in",
	bounty = "Arrest bounty",
	duty = "Police pay",
	recovery = "Recovered cash",
	hospital = "St. Ines Medical Center",
	strike = "Police fine",
	weapon = "Bullet Barn",
	ammo = "Bullet Barn, ammo",
	armor = "Bullet Barn, armor",
	item = "Bullet Barn, supplies",
	bagTier = "Bullet Barn, bigger bag",
	car = "Bayview Motors",
	mods = "Torque Bros",
	repair = "Car repair",
	tracker = "Tracker removal",
	register = "Vehicle papers",
	clothes = "Threadline",
	ride = "Ride",
	tow = "Tow Bros",
	property = "Verano Realty",
	savings = "Family savings",
	bill = "Open bill",
	hustle = "Rico",
	carSale = "Car buyer",
	loot = "Cash found",
	scan = "Landmark found",
	interest = "Savings interest",
	debug = "Test money",
}
local lines: { { n: number, why: string } } = {}
local moved = Signal.new()

local function number(name: string): number
	local v = player:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

local function open(page: Frame, phone: any): () -> ()
	local list = Kit.list(page, 4, 10)
	local function fill()
		local keep = list.CanvasPosition
		Kit.clear(list)
		local card = Kit.frame(list, UDim2.new(), UDim2.new(1, 0, 0, 128), Color3.new(1, 1, 1), 20)
		card.LayoutOrder = 0
		local shade = Instance.new("UIGradient")
		shade.Rotation = 55
		shade.Color = ColorSequence.new(Color3.fromRGB(24, 160, 104), Color3.fromRGB(10, 70, 74))
		shade.Parent = card
		Kit.text(
			card,
			"In the account",
			14,
			{ font = Kit.BOLD, color = Color3.fromRGB(206, 244, 226), at = UDim2.fromOffset(18, 16) }
		)
		Kit.text(
			card,
			Kit.cash(number("Cash")),
			36,
			{ font = Kit.HEAVY, at = UDim2.fromOffset(18, 38), size = UDim2.new(1, -36, 0, 44) }
		)
		Kit.text(card, `{Kit.cash(number("Bag"))} of {Kit.cash(number("BagCap"))} in your bag`, 15, {
			color = Color3.fromRGB(206, 244, 226),
			at = UDim2.fromOffset(18, 92),
			size = UDim2.new(1, -36, 0, 20),
		})
		if number("Owed") > 0 then
			Kit.row(list, {
				icon = Art.apps.hangup,
				title = `Open bill: {Kit.cash(number("Owed"))}`,
				sub = "Takes half of what you make",
				subColor = Kit.ORANGE,
				buttons = {
					{
						text = "Pay",
						color = Kit.RED,
						tap = function()
							Net.fireServer("BankPayBill")
						end,
					},
				},
			})
		end
		local at, _, away = Marker.nearest("atm", Jobs.here())
		if at then
			Kit.row(list, {
				icon = Art.blips.atm,
				iconColor = Color3.fromRGB(130, 220, 130),
				title = "Nearest cash machine",
				sub = `{Route.distance(away)}, takes {Kit.cash(Config.bank.atmMost)} at a time`,
				buttons = {
					{
						text = "Go",
						tap = function()
							Marker.set(at, "Cash machine")
							phone.openApp("maps")
						end,
					},
				},
			})
		end
		Kit.heading(list, "Family savings")
		local box = Kit.frame(list, UDim2.new(), UDim2.new(1, 0, 0, 100), Kit.CARD, 14)
		box.LayoutOrder = 50
		Kit.text(
			box,
			Kit.cash(number("Savings")),
			24,
			{ font = Kit.HEAVY, at = UDim2.fromOffset(14, 10), size = UDim2.new(1, -28, 0, 28) }
		)
		for i, def in { { "+$1k", 1000 }, { "+$10k", 10000 }, { "+ Half", 0 }, { "Take out", -1 } } do
			Kit.button(box, def[1] :: string, if i == 4 then Kit.LINE else Kit.GREEN, function()
				local n = def[2] :: number
				Net.fireServer(
					"BankSave",
					if n == 0 then math.floor(number("Cash") / 2) elseif n < 0 then -number("Savings") else n
				)
			end, UDim2.new(0.25, -9, 0, 34), UDim2.new((i - 1) * 0.25, 7, 0, 52)).TextSize =
				13
		end
		Kit.heading(list, "Statement").LayoutOrder = 60
		if #lines == 0 then
			Kit.note(list, "Nothing yet today.").LayoutOrder = 61
		end
		for i, l in lines do
			local r = Kit.row(list, { title = WHAT[l.why] or l.why, height = 42 })
			r.frame.LayoutOrder = 61 + i
			Kit.text(r.frame, (if l.n < 0 then "-" else "+") .. Kit.cash(math.abs(l.n)), 16, {
				font = Kit.BOLD,
				color = if l.n < 0 then Kit.WHITE else Kit.GREEN,
				at = UDim2.new(0.5, 0, 0.5, -10),
				size = UDim2.new(0.5, -14, 0, 20),
				align = Enum.TextXAlignment.Right,
			})
		end
		list.CanvasPosition = keep
	end
	fill()
	local due = false
	local function soon()
		if not due then
			due = true
			task.defer(function()
				due = false
				if list.Parent and list:IsDescendantOf(game) then
					fill()
				end
			end)
		end
	end
	local links: { any } = { moved:Connect(soon) }
	for _, name in { "Cash", "Bag", "Owed", "Savings" } do
		table.insert(links, player:GetAttributeChangedSignal(name):Connect(soon))
	end
	return function()
		for _, l in links do
			l:Disconnect()
		end
	end
end

local function start(_phone: any)
	Feed.on("bank", function(p: any)
		table.insert(lines, 1, { n = p.n, why = p.why })
		if p.why == "savings" or p.why == "bill" then
			Sfx.flat(Interface.transfer)
		end
		if #lines > 20 then
			table.remove(lines)
		end
		moved:Fire()
	end)
end

return {
	id = "bank",
	title = "BuckUp",
	icon = Art.apps.bank,
	order = 4,
	open = open,
	start = start,
	widget = function()
		return if number("Owed") > 0 then { `Open bill: {Kit.cash(number("Owed"))}` } else {}
	end,
}
