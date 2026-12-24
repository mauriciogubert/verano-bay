--!strict
-- Tow Bros: brings a car of yours to the road next to you, out of the police impound too. One payment for the plan, then a
-- few free a day.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Config = require(ReplicatedStorage.Shared.Config.Phone)
local CarMods = require(ReplicatedStorage.Shared.Logic.CarMods)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Logic = require(ReplicatedStorage.Shared.Logic.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Kit = require(script.Parent.Parent.Kit)

local player = Players.LocalPlayer

local function open(page: Frame, phone: any): () -> ()
	local list = Kit.list(page, 4, 10)
	local function fill()
		Kit.clear(list)
		local plan = player:GetAttribute("TowPlan") == true
		local free = (player:GetAttribute("TowFree") :: number?) or 0
		Kit.row(list, {
			icon = Art.apps.delivery,
			title = if plan then "Tow Bros Unlimited*" else "Get the plan",
			sub = if plan
				then `*{free} of {Config.tow.free} free ones left today`
				else `{Config.tow.free} free a day, for good`,
			subColor = if plan and free > 0 then Kit.GREEN else nil,
			height = 64,
			buttons = if plan
				then nil
				else {
					{
						text = Kit.cash(Config.tow.plan),
						color = Kit.ORANGE,
						tap = function()
							if ((player:GetAttribute("Cash") :: number?) or 0) < Config.tow.plan then
								Sfx.flat(Interface.denied)
							end
							Net.fireServer("TowPlan")
						end,
					},
				},
		})
		local ok, cars: any = pcall(function()
			return HttpService:JSONDecode((player:GetAttribute("Garage") :: string?) or "[]")
		end)
		cars = if ok and type(cars) == "table" then cars else {}
		Kit.heading(list, "Your cars")
		if #cars == 0 then
			Kit.note(
				list,
				"You don't own a car. Buy one at Bayview Motors, or have a garage make papers for one you found."
			)
		end
		for _, car in cars do
			local spec = Vehicles[car.modelId]
			if spec then
				local taken = car.impound == true
				local price = if free > 0 then 0 else Logic.towPrice(CarMods.worth(spec), taken, {}, 0)
				Kit.row(list, {
					icon = if taken then Art.blips.police else Art.blips.garage,
					iconColor = if taken then Color3.fromRGB(104, 166, 255) else Color3.fromRGB(196, 160, 255),
					title = spec.displayName,
					sub = if taken then "In the police impound" else "In the garage",
					subColor = if taken then Kit.ORANGE else nil,
					buttons = {
						{
							text = if price == 0 then "Free" else Kit.cash(price),
							color = if taken then Kit.ORANGE else Kit.BLUE,
							tap = function()
								Net.fireServer("Deliver", tostring(car.guid))
								phone.openApp("ride")
							end,
						},
					},
				})
			end
		end
	end
	fill()
	local links = {}
	for _, name in { "Garage", "TowPlan", "TowFree" } do
		table.insert(links, player:GetAttributeChangedSignal(name):Connect(fill))
	end
	local paid = player:GetAttributeChangedSignal("TowPlan"):Connect(function()
		if player:GetAttribute("TowPlan") then
			Sfx.flat(Interface.buy)
		end
	end)
	table.insert(links, paid)
	return function()
		for _, l in links do
			l:Disconnect()
		end
	end
end

return { id = "delivery", title = "Tow Bros", icon = Art.apps.delivery, order = 10, open = open }
