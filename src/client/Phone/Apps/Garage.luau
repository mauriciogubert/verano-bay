--!strict
-- Garage: the cars you own. Near any garage, safehouse or dealer one can be brought up for free; elsewhere Tow Bros do it.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Kit = require(script.Parent.Parent.Kit)

local player = Players.LocalPlayer

local function open(page: Frame, phone: any): () -> ()
	local list = Kit.list(page, 4, 10)
	local function fill()
		Kit.clear(list)
		if player:GetAttribute("Police") == true then
			Kit.row(list, {
				icon = Art.apps.police,
				title = "Police cruiser",
				sub = "On duty",
				buttons = {
					{
						text = "Bring",
						tap = function()
							Net.fireServer("SpawnCruiser")
						end,
					},
				},
			})
		end
		local ok, cars = pcall(function()
			return HttpService:JSONDecode((player:GetAttribute("Garage") :: string?) or "[]")
		end)
		if not ok or type(cars) ~= "table" or #cars == 0 then
			Kit.note(list, "No cars yet. Buy one at Bayview Motors.")
			return
		end
		Kit.note(
			list,
			`{#cars} of {player:GetAttribute("GarageRoom") or #cars} places taken. Bringing one is free around any garage, safehouse or dealer.`
		)
		for _, car in cars do
			local spec = (Vehicles :: any)[car.modelId]
			Kit.row(list, {
				icon = Art.blips.garage,
				iconColor = Color3.fromRGB(196, 160, 255),
				title = if spec then spec.displayName else tostring(car.modelId),
				sub = if car.impound then "In the police impound" elseif spec then spec.class else "",
				subColor = if car.impound then Kit.ORANGE else nil,
				buttons = if car.impound
					then {
						{
							text = "Get it out",
							color = Kit.ORANGE,
							tap = function()
								phone.openApp("delivery")
							end,
						},
					}
					else {
						{
							text = "Bring",
							tap = function()
								Net.fireServer("SpawnCar", tostring(car.guid))
							end,
						},
					},
			})
		end
	end
	fill()
	local a = player:GetAttributeChangedSignal("Garage"):Connect(fill)
	local b = player:GetAttributeChangedSignal("Police"):Connect(fill)
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

return { id = "garage", title = "Garage", icon = Art.apps.garage, order = 6, open = open }
