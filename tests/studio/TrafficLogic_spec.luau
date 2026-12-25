--!strict
local expect = require("./expect")

return function(Shared: Instance): { [string]: () -> () }
	local TrafficLogic = (require :: any)((Shared :: any).Logic.TrafficLogic)
	local Traffic = (require :: any)((Shared :: any).Config.Traffic)
	local Vehicles = (require :: any)((Shared :: any).Config.Vehicles)
	local idm = Traffic.idm

	local function near(a: number, b: number, tol: number, label: string)
		if math.abs(a - b) > tol then
			error(`{label}: expected {b} +- {tol}, got {a}`, 2)
		end
	end

	local tests: { [string]: () -> () } = {}

	tests["light cycle is 20 green, 3 yellow, 2 all-red per direction"] = function()
		expect.eq(TrafficLogic.CYCLE, 50, "cycle")
		local expected = {
			{ 0, "EWG" },
			{ 19.9, "EWG" },
			{ 20, "EWY" },
			{ 22.9, "EWY" },
			{ 23, "AR" },
			{ 24.9, "AR" },
			{ 25, "NSG" },
			{ 45, "NSY" },
			{ 48, "AR" },
			{ 50, "EWG" },
		}
		for _, e in expected do
			local phase = TrafficLogic.phaseAt(e[1], 0)
			expect.eq(phase, e[2], `t={e[1]}`)
		end
		local phase, left = TrafficLogic.phaseAt(5, 10) -- offset shifts the cycle
		expect.eq(phase, "EWG", "offset phase")
		near(left, 5, 1e-9, "time left")
	end

	tests["signals: only the phase's axis gets green or yellow"] = function()
		expect.eq(TrafficLogic.signalFor("EWG", "EW"), "G")
		expect.eq(TrafficLogic.signalFor("EWG", "NS"), "R")
		expect.eq(TrafficLogic.signalFor("NSY", "NS"), "Y")
		expect.eq(TrafficLogic.signalFor("AR", "EW"), "R")
		expect.eq(TrafficLogic.signalFor("AR", "NS"), "R")
	end

	tests["conflict: people and cars in the way"] = function()
		local function c(along, side, vside, mine, reach)
			return TrafficLogic.conflict(along, side, vside, mine, reach, 2.4)
		end
		expect.eq(c(40, 0, 0, 40, 5), true, "standing in the lane")
		expect.eq(c(40, 9, 0, 40, 5), false, "standing on the pavement")
		expect.eq(c(-3, 0, 0, 40, 5), false, "behind")
		expect.eq(c(40, 11, -9, 30, 5), true, "walking into the lane in time to be hit")
		expect.eq(c(40, 11, 9, 30, 5), false, "walking away")
		expect.eq(c(12, 11, -10, 40, 6.5), true, "cutting in just ahead")
		expect.eq(c(150, 60, -60, 60, 6.5), false, "crosses long before we get there")
		expect.eq(c(60, 4, 12, 20, 5), false, "leaving the lane before we get there")
	end

	tests["walk signal: cross a street only while its traffic is red, early in the green"] = function()
		-- Crossing a north-south street is safe while east-west traffic has green.
		expect.truthy(TrafficLogic.walkAllowed("EWG", "NS", 20), "start of green")
		expect.truthy(TrafficLogic.walkAllowed("EWG", "NS", 6.5), "14 s in")
		expect.falsy(TrafficLogic.walkAllowed("EWG", "NS", 5), "too late")
		expect.falsy(TrafficLogic.walkAllowed("NSG", "NS", 20), "street has green")
		expect.falsy(TrafficLogic.walkAllowed("EWY", "NS", 3), "yellow")
		expect.falsy(TrafficLogic.walkAllowed("AR", "NS", 2), "all red")
	end

	tests["IDM: free road accelerates toward the desired speed and stops there"] = function()
		near(TrafficLogic.idmAccel(0, 48, math.huge, 0, idm), idm.accel, 1e-9, "from rest")
		near(TrafficLogic.idmAccel(48, 48, math.huge, 0, idm), 0, 1e-9, "at desired speed")
		expect.truthy(TrafficLogic.idmAccel(60, 48, math.huge, 0, idm) < 0, "above desired speed")
	end

	tests["IDM: brakes for a stopped car ahead and holds the minimum gap"] = function()
		expect.truthy(TrafficLogic.idmAccel(40, 48, 30, 40, idm) < -idm.decel, "closing fast on a stopped car")
		near(TrafficLogic.idmAccel(0, 48, idm.minGap, 0, idm), 0, 1e-6, "at rest at the minimum gap")
		-- Simulate approaching a stopped obstacle 200 studs away from 48 studs/s.
		local x, v, dt = 0, 48, 1 / 30
		local obstacle = 200
		for _ = 1, 30 * 30 do
			local a = TrafficLogic.idmAccel(v, 48, obstacle - x, v, idm)
			v = math.max(0, v + a * dt)
			x += v * dt
		end
		expect.truthy(x < obstacle, "never hits it")
		near(obstacle - x, idm.minGap, 1.0, "stops at about the minimum gap")
	end

	tests["stop decision: red stops, yellow stops only if comfortable, green goes"] = function()
		expect.falsy(TrafficLogic.shouldStop("G", 20, 48, idm.decel), "green")
		expect.truthy(TrafficLogic.shouldStop("R", 20, 48, idm.decel), "red")
		expect.falsy(TrafficLogic.shouldStop("R", -1, 48, idm.decel), "already past the line")
		-- 48 studs/s needs 96 studs to stop at 12 studs/s^2.
		expect.truthy(TrafficLogic.shouldStop("Y", 120, 48, idm.decel), "yellow, far away")
		expect.falsy(TrafficLogic.shouldStop("Y", 60, 48, idm.decel), "yellow, too close to stop")
	end

	tests["look: deterministic, uses the traffic mix, bus and van keep spec colors"] = function()
		local counts: { [string]: number } = {}
		for id = 1, 2000 do
			local vehicleId, color = TrafficLogic.lookFor(id)
			local again, colorAgain = TrafficLogic.lookFor(id)
			expect.eq(again, vehicleId, "same id, same car")
			expect.eq(colorAgain, color, "same id, same color")
			expect.truthy(Vehicles[vehicleId] ~= nil, `known car {vehicleId}`)
			local paint = nil
			for _, entry in Traffic.mix do
				if entry.id == vehicleId then
					paint = entry.paint
				end
			end
			if paint == "spec" then
				expect.eq(color, 0, "spec color")
			elseif paint == "bright" then
				expect.truthy(color > Traffic.commonColors and color <= #Traffic.colors, "bright color")
			else
				expect.truthy(color >= 1 and color <= Traffic.commonColors, "palette color")
			end
			counts[vehicleId] = (counts[vehicleId] or 0) + 1
		end
		for _, entry in Traffic.mix do
			local share = (counts[entry.id] or 0) / 2000 * 100
			near(share, entry.weight, 5, `share of {entry.id}`)
		end
	end

	tests["snapshot packs 7 bytes per car and round-trips"] = function()
		local cars = {
			{ id = 1, edge = 1, fraction = 0, speed = 0 },
			{ id = 65535, edge = 1920, fraction = 1, speed = 255 },
			{ id = 300, edge = 42, fraction = 0.5, speed = 47.6 },
		}
		local b = TrafficLogic.pack(cars)
		expect.eq(buffer.len(b), 21, "bytes")
		local back = TrafficLogic.unpack(b)
		expect.eq(#back, 3, "count")
		for i, car in cars do
			expect.eq(back[i].id, car.id, "id")
			expect.eq(back[i].edge, car.edge, "edge")
			near(back[i].fraction, car.fraction, 1 / 65535, "fraction")
			expect.eq(back[i].speed, math.round(car.speed), "speed")
		end
		-- Out-of-range values clamp instead of wrapping.
		local clamped =
			TrafficLogic.unpack(TrafficLogic.pack({ { id = 70000, edge = -3, fraction = 1.5, speed = 400 } }))[1]
		expect.eq(clamped.id, 65535, "id clamps")
		expect.eq(clamped.edge, 0, "edge clamps")
		expect.eq(clamped.fraction, 1, "fraction clamps")
		expect.eq(clamped.speed, 255, "speed clamps")
	end

	return tests
end
