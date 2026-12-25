--!strict
-- Garage rules, pure: when a shutter opens, whether a car stands in the bay, who may sell or claim it and for how much,
-- what a color is called, and which cars Rico can ask for.

local Config = require("../Config/Garages")
local Traffic = require("../Config/Traffic")
local Vehicles = require("../Config/Vehicles")
local CarMods = require("./CarMods")
local TrafficLogic = require("./TrafficLogic")

local Garage = {}

local function tens(n: number): number
	return math.round(n / 10) * 10
end

-- Does somebody here need the shutter up? p: where they are from the middle of the opening on the floor; outside is -Z.
-- foot: this shutter opens for people walking up as well (from the inside every one does, or they would be locked in).
function Garage.opens(p: Vector3, wide: number, deep: number, driving: boolean, speed: number, foot: boolean): boolean
	local s = Config.shutter
	local side = math.abs(p.X)
	if p.Y < -8 or p.Y > 14 then
		return false
	end
	if p.Z >= 0 then
		return p.Z < deep and side < wide / 2 + 0.6
	end
	local away = -p.Z
	if not driving then
		return foot and away < s.foot and side < wide / 2 + 3
	end
	return away < math.min(s.most, s.reach + speed * s.lead) and side < wide / 2 + s.aside + away * s.spread
end

-- Is a car in the bay, not just its nose? p: the car's middle, from the middle of the bay part; size: that part's.
function Garage.inBay(p: Vector3, size: Vector3): boolean
	return math.abs(p.X) < size.X / 2 and math.abs(p.Y) < 9 and math.abs(p.Z) < size.Z / 2 - Config.lip
end

export type Car = {
	class: string,
	bike: boolean,
	ai: boolean, -- traffic, a hired driver, a patrol
	wreck: boolean,
	law: boolean, -- a police or army car, whatever its class
	story: boolean, -- a robbery's or a job's
	personal: boolean,
	owner: number?,
}

-- What a car is to this player: "stolen", "own", or why nobody here touches it ("law" | "story" | "owned" | "junk").
function Garage.kind(car: Car, userId: number): string
	if car.law or car.class == "Police" or car.class == "Military" then
		return "law"
	elseif car.story then
		return "story"
	elseif car.ai or car.wreck or car.bike or car.class == "Aircraft" then
		return "junk"
	elseif car.owner ~= nil or car.personal then
		return if car.owner == userId then "own" else "owned"
	end
	return "stolen"
end

function Garage.value(spec: Vehicles.VehicleSpec): number
	if spec.price <= 0 and spec.class == "Traffic" then
		return Config.sale.work
	end
	return CarMods.worth(spec)
end

-- What the buyer pays for a stolen car. condition: 0..1.
function Garage.salePrice(spec: Vehicles.VehicleSpec, condition: number, tracked: boolean): number
	local s = Config.sale
	local whole = s.base + math.min(Garage.value(spec), s.most) * s.share
	local left = if condition == condition then math.clamp(condition, 0, 1) else 0
	return tens(whole * (s.wreck + (1 - s.wreck) * left) * (if tracked then s.tracked else 1))
end

-- And for one of the player's own. paid: what it cost them; a save from before that was kept counts as registered.
-- Stealing a car, making papers for it and selling it must never beat selling it straight away.
function Garage.ownPrice(spec: Vehicles.VehicleSpec, condition: number, paid: number?): number
	local cost = paid or CarMods.registerPrice(spec)
	return Garage.salePrice(spec, condition, false) + tens(cost * Config.sale.back)
end

function Garage.jobPay(spec: Vehicles.VehicleSpec): number
	return tens(Garage.salePrice(spec, 1, false) * Config.job.times + Config.job.extra)
end

-- What anybody would call this color.
function Garage.colorName(color: Color3): string
	local h, s, v = color:ToHSV()
	h *= 360
	if v < 0.2 then
		return "black"
	elseif s < 0.17 then
		return if v < 0.62 then "gray" elseif v < 0.86 then "silver" else "white"
	elseif h < 14 or h >= 345 then
		return "red"
	elseif h < 42 and v < 0.62 then
		return "brown"
	elseif h < 38 then
		return "orange"
	elseif h < 66 then
		return "yellow"
	elseif h < 168 then
		return "green"
	elseif h < 255 then
		return "blue"
	elseif h < 292 then
		return "purple"
	end
	return "pink"
end

export type Order = { id: string, color: string, looks: { number } } -- looks: color indexes of Logic/TrafficLogic

-- Every car of the traffic somebody would pay for, in each color it comes in.
function Garage.orders(): { Order }
	local list: { Order } = {}
	for _, entry in Traffic.mix do
		local spec = Vehicles[entry.id]
		if spec == nil or spec.price <= 0 or spec.bike then
			continue
		end
		local byName: { [string]: Order } = {}
		for _, look in TrafficLogic.looksOf(entry.paint) do
			local name = Garage.colorName(if look == 0 then spec.color else Traffic.colors[look])
			local order = byName[name]
			if order == nil then
				order = { id = entry.id, color = name, looks = {} }
				byName[name] = order
				table.insert(list, order)
			end
			table.insert(order.looks, look)
		end
	end
	return list
end

return Garage
