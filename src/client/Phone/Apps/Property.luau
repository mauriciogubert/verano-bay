--!strict
-- Verano Realty: garages all over the island. Each fits more cars, and yours come down for free around it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Art = require(ReplicatedStorage.Shared.Config.Art)
local Config = require(ReplicatedStorage.Shared.Config.Phone)
local Net = require(ReplicatedStorage.Shared.Net.Net)
local Route = require(ReplicatedStorage.Shared.Logic.Route)
local Sfx = require(ReplicatedStorage.Shared.Util.Sfx)
local Interface = require(ReplicatedStorage.Shared.Config.Sounds.Interface)
local Jobs = require(script.Parent.Parent.Jobs)
local Kit = require(script.Parent.Parent.Kit)
local Marker = require(script.Parent.Parent.Marker)

local player = Players.LocalPlayer

local function open(page: Frame, phone: any): () -> ()
	local list = Kit.list(page, 4, 10)
	local sure: string? = nil
	local fill: () -> ()
	fill = function()
		local keep = list.CanvasPosition
		Kit.clear(list)
		local owned: { [string]: boolean } = {}
		for id in string.gmatch((player:GetAttribute("Properties") :: string?) or "", "%w+") do
			owned[id] = true
		end
		local _, count = string.gsub((player:GetAttribute("Garage") :: string?) or "", "modelId", "")
		Kit.note(list, `Your garages hold {count} of {player:GetAttribute("GarageRoom") or 0} cars.`)
		for _, p in Config.properties do
			local mine = owned[p.id] == true
			local f = Kit.frame(list, UDim2.new(), UDim2.new(1, 0, 0, 104), Kit.CARD, 16)
			f.LayoutOrder = 10
			f.Name = p.id
			Kit.icon(f, Art.apps.property, UDim2.fromOffset(12, 12), 44)
			Kit.text(f, p.name, 17, { font = Kit.BOLD, at = UDim2.fromOffset(68, 12), size = UDim2.new(1, -80, 0, 20) })
			Kit.text(f, `{p.area}, {Route.distance((p.at - Jobs.here()).Magnitude)}. Fits {p.slots} cars`, 13, {
				color = Kit.SOFT,
				at = UDim2.fromOffset(68, 34),
				size = UDim2.new(1, -80, 0, 18),
			})
			Kit.button(f, "Show", Kit.LINE, function()
				Marker.set(p.at, p.name)
				phone.openApp("maps")
			end, UDim2.new(0.35, -14, 0, 32), UDim2.new(0, 12, 1, -42))
			local asked = sure == p.id
			local buy = Kit.button(
				f,
				if mine then "Yours" elseif asked then "Tap again to buy" else Kit.cash(p.price),
				if mine then Kit.CARD elseif asked then Kit.ORANGE else Kit.GREEN,
				function()
					if mine then
						return
					end
					sure = if asked then nil else p.id
					if asked then
						if ((player:GetAttribute("Cash") :: number?) or 0) < p.price then
							Sfx.flat(Interface.denied)
						end
						Net.fireServer("BuyProperty", p.id)
					end
					fill()
				end,
				UDim2.new(0.65, -14, 0, 32),
				UDim2.new(0.35, 4, 1, -42)
			)
			if mine then
				buy.TextColor3 = Kit.GREEN
			end
		end
		list.CanvasPosition = keep
	end
	fill()
	local a = player:GetAttributeChangedSignal("Properties"):Connect(fill)
	local b = player:GetAttributeChangedSignal("Properties"):Connect(function()
		Sfx.flat(Interface.buy)
		Sfx.flat(Interface.keys)
	end)
	return function()
		a:Disconnect()
		b:Disconnect()
	end
end

return { id = "property", title = "Realty", icon = Art.apps.property, order = 11, open = open }
