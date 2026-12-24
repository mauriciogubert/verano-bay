--!strict
local expect = require("./expect")

return function(Shared: Instance): { [string]: () -> () }
	local CarMods = (require :: any)((Shared :: any).Logic.CarMods)
	local Vehicles = (require :: any)((Shared :: any).Config.Vehicles)
	local Cabin = (require :: any)((Shared :: any).Vehicles.Cabin)
	local tests: { [string]: () -> () } = {}

	tests["mods: junk becomes a stock car"] = function()
		local m = CarMods.clean({ paint = "Nope", engine = 99, tires = "x", neon = 4 })
		expect.eq(m.paint, "Stock")
		expect.eq(m.engine, 3)
		expect.eq(m.tires, 0)
		expect.eq(m.neon, "Stock")
		expect.truthy(CarMods.isStock(CarMods.clean(nil)))
	end
	tests["mods: survive the attribute"] = function()
		local m = CarMods.clean({ paint = "Red", spoiler = "GT", armor = 2 })
		expect.deepEq(CarMods.decode(CarMods.encode(m)), m)
		expect.truthy(CarMods.isStock(CarMods.decode("{broken")))
	end
	tests["mods: with refuses what is not for sale"] = function()
		local m = CarMods.clean(nil)
		expect.eq(CarMods.with(m, "paint", "Gold").paint, "Gold")
		expect.eq(CarMods.with(m, "paint", "Unobtainium"), nil)
		expect.eq(CarMods.with(m, "engine", 4), nil)
		expect.eq(CarMods.with(m, "wings", "GT"), nil)
		expect.eq(m.paint, "Stock")
	end
	tests["mods: tuning helps and leaves the original alone"] = function()
		for _, spec in Vehicles do
			if type(spec) ~= "table" or spec.id == nil then
				continue
			end
			local tuned = CarMods.tune(spec, CarMods.clean({ engine = 3, brakes = 3, tires = 3, armor = 3 }))
			expect.truthy(tuned.topSpeed > spec.topSpeed)
			expect.truthy(tuned.brakeDecel > spec.brakeDecel)
			expect.truthy(tuned.health > spec.health)
			expect.truthy(tuned.torqueCurve[1].torque >= spec.torqueCurve[1].torque)
			expect.eq(CarMods.tune(spec, CarMods.clean(nil)), spec)
			for kind in CarMods.levels do
				expect.truthy(CarMods.price(spec, kind, 1) < CarMods.price(spec, kind, 3))
			end
		end
	end
	tests["locks: dear cars want their key, the dearest are tracked"] = function()
		local kind, tracker = CarMods.security(Vehicles.CorsoVento)
		expect.eq(kind, "key")
		expect.eq(tracker, true)
		local cheap, tracked = CarMods.security(Vehicles.KaitoHachi)
		expect.eq(cheap, "hotwire")
		expect.eq(tracked, false)
	end
	tests["seats: drivers left, passengers inside the car"] = function()
		for _, spec in Vehicles do
			if type(spec) ~= "table" or spec.id == nil then
				continue
			end
			local names = {}
			local seats: { Vector3 } = {}
			for i, place in Cabin.places(spec) do
				if spec.air then
					for _, other in seats do
						expect.truthy((other - place.root).Magnitude > 2, spec.id .. ": people inside one another")
					end
					table.insert(seats, place.root)
				end
				expect.falsy(names[place.seat])
				names[place.seat] = true
				expect.eq(place.seat == "DriverSeat", i == 1)
				expect.truthy(math.abs(place.root.X) < spec.size.X / 2)
				expect.truthy(math.abs(place.root.Z) < spec.size.Z / 2)
				expect.truthy(math.abs(place.door.X) >= spec.size.X / 2)
			end
		end
	end
	return tests
end
