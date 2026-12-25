--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local Color3 = roblox.Color3

local function makeTests(): { [string]: () -> () }
	local Garage = loadShared("Logic/Garage")
	local CarMods = loadShared("Logic/CarMods")
	local TrafficLogic = loadShared("Logic/TrafficLogic")
	local Config = loadShared("Config/Garages")
	local Traffic = loadShared("Config/Traffic")
	local Vehicles = loadShared("Config/Vehicles")

	local function car(change: { [string]: any }?): any
		local c: any = {
			class = "Sedan",
			bike = false,
			ai = false,
			wreck = false,
			law = false,
			story = false,
			personal = false,
			owner = nil,
		}
		for k, v in change or {} do
			c[k] = v
		end
		return c
	end

	local tests: { [string]: () -> () } = {}

	tests["shutter: opens for a car coming, sooner for a fast one, not for one passing far off"] = function()
		local function opens(x: number, z: number, speed: number): boolean
			return Garage.opens(Vector3.new(x, 2, z), 13, 40, true, speed, false)
		end
		expect.eq(opens(0, -30, 10), true, "in front")
		expect.eq(opens(0, -70, 0), false, "standing far away")
		expect.eq(opens(0, -70, 60), true, "coming fast")
		expect.eq(opens(0, -400, 500), false, "never from across the city")
		expect.eq(opens(45, -20, 20), false, "beside the building")
		expect.eq(opens(0, 20, 0), true, "from the inside")
		expect.eq(opens(0, 60, 0), false, "behind the building")
		expect.eq(Garage.opens(Vector3.new(0, 40, -10), 13, 40, true, 0, false), false, "on the roof")
	end
	tests["shutter: people on foot only where it is meant for them, but always out"] = function()
		expect.eq(Garage.opens(Vector3.new(0, 3, -8), 13, 40, false, 0, true), true, "a safehouse")
		expect.eq(Garage.opens(Vector3.new(0, 3, -8), 13, 40, false, 0, false), false, "a mod garage")
		expect.eq(Garage.opens(Vector3.new(0, 3, -30), 13, 40, false, 0, true), false, "too far")
		expect.eq(Garage.opens(Vector3.new(4, 3, 10), 13, 40, false, 0, false), true, "from the inside")
	end
	tests["bay: the nose alone does not count"] = function()
		local size = Vector3.new(14, 8, 20)
		expect.eq(Garage.inBay(Vector3.new(0, -2, 0), size), true)
		expect.eq(Garage.inBay(Vector3.new(0, -2, -7), size), false)
		expect.eq(Garage.inBay(Vector3.new(9, -2, 0), size), false)
		expect.eq(Garage.inBay(Vector3.new(0, 30, 0), size), false)
	end
	tests["cars: whose they are"] = function()
		expect.eq(Garage.kind(car(), 7), "stolen")
		expect.eq(Garage.kind(car({ class = "Traffic" }), 7), "stolen")
		expect.eq(Garage.kind(car({ class = "Police" }), 7), "law")
		expect.eq(Garage.kind(car({ class = "Military" }), 7), "law")
		expect.eq(Garage.kind(car({ law = true, owner = 7 }), 7), "law")
		expect.eq(Garage.kind(car({ story = true }), 7), "story")
		expect.eq(Garage.kind(car({ ai = true }), 7), "junk")
		expect.eq(Garage.kind(car({ bike = true }), 7), "junk")
		expect.eq(Garage.kind(car({ owner = 7, personal = true }), 7), "own")
		expect.eq(Garage.kind(car({ owner = 8, personal = true }), 7), "owned")
		expect.eq(Garage.kind(car({ personal = true }), 7), "owned")
	end
	tests["prices: dearer cars bring more, damage and a tracker cost"] = function()
		local cheap, dear = Vehicles.KaitoSora, Vehicles.CorsoVento
		expect.truthy(Garage.salePrice(dear, 1, false) > Garage.salePrice(cheap, 1, false) * 3)
		expect.truthy(Garage.salePrice(dear, 0.2, false) < Garage.salePrice(dear, 1, false))
		expect.truthy(Garage.salePrice(dear, 1, true) < Garage.salePrice(dear, 1, false))
		expect.truthy(Garage.salePrice(cheap, 0, true) > 0)
		expect.eq(Garage.salePrice(cheap, 5, false), Garage.salePrice(cheap, 1, false), "no more than whole")
		expect.eq(Garage.salePrice(cheap, 0 / 0, false), Garage.salePrice(cheap, 0, false), "not a number")
	end
	tests["prices: papers never pay, Rico always does"] = function()
		for _, spec in Vehicles do
			if type(spec) ~= "table" or spec.id == nil then
				continue
			end
			local straight = Garage.salePrice(spec, 1, false)
			local papers = CarMods.registerPrice(spec)
			expect.truthy(Garage.ownPrice(spec, 1, papers) - papers < straight, spec.id)
			expect.truthy(Garage.ownPrice(spec, 1, nil) >= straight, spec.id)
			expect.truthy(Garage.jobPay(spec) >= straight * 1.9, spec.id)
			if spec.price > 0 then
				expect.truthy(Garage.ownPrice(spec, 1, spec.price) < spec.price, spec.id .. " bought and sold")
			end
		end
	end
	tests["colors: the names people use"] = function()
		local expected = {
			{ "silver", 200, 200, 205 },
			{ "black", 30, 30, 35 },
			{ "gray", 120, 125, 135 },
			{ "red", 150, 30, 30 },
			{ "blue", 30, 60, 130 },
			{ "white", 235, 235, 235 },
			{ "green", 60, 90, 60 },
			{ "brown", 140, 110, 70 },
			{ "blue", 90, 150, 190 },
			{ "yellow", 242, 192, 20 },
			{ "orange", 236, 104, 24 },
			{ "purple", 122, 47, 160 },
			{ "pink", 240, 74, 155 },
			{ "red", 200, 20, 28 },
		}
		for _, e in expected do
			expect.eq(Garage.colorName(Color3.fromRGB(e[2], e[3], e[4])), e[1], `{e[2]},{e[3]},{e[4]}`)
		end
	end
	tests["orders: every one can turn up in the traffic"] = function()
		local orders = Garage.orders()
		expect.truthy(#orders > 20)
		for i, order in orders do
			expect.truthy(Vehicles[order.id].price > 0, order.id)
			for _, look in order.looks do
				local color = if look == 0 then Vehicles[order.id].color else Traffic.colors[look]
				expect.eq(Garage.colorName(color), order.color, order.id)
			end
			if i % 6 == 1 then
				local ids = TrafficLogic.idsFor(order.id, order.looks, 60000, 2)
				expect.truthy(#ids > 0, `a {order.color} {order.id}`)
				for _, id in ids do
					local spec, look = TrafficLogic.lookFor(id)
					expect.eq(spec, order.id)
					expect.truthy(table.find(order.looks, look))
					expect.truthy(id >= 1 and id <= 65535)
				end
			end
		end
	end
	tests["config: the shutter is up before a car at a sane speed is there"] = function()
		local s = Config.shutter
		for _, speed in { 10, 30, 60 } do
			expect.truthy(math.min(s.most, s.reach + speed * s.lead) / speed > s.seconds, tostring(speed))
		end
	end

	return tests
end

return makeTests()
