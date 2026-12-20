--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function near(actual: number, expected: number, tolerance: number, label: string?)
	if math.abs(actual - expected) > tolerance then
		error(`{label or "value"}: expected {expected} +/- {tolerance}, got {actual}`, 2)
	end
end

local function makeTests(): { [string]: () -> () }
	local Crumple = loadShared("Vehicles/Crumple")

	return {
		["weights: straight hits load one zone"] = function()
			local cases = {
				{ dir = { X = 0, Y = 0, Z = -1 }, zone = "Front" },
				{ dir = { X = 0, Y = 0, Z = 1 }, zone = "Rear" },
				{ dir = { X = -1, Y = 0, Z = 0 }, zone = "Left" },
				{ dir = { X = 1, Y = 0, Z = 0 }, zone = "Right" },
				{ dir = { X = 0, Y = 1, Z = 0 }, zone = "Top" },
			}
			for _, case in cases do
				local w = Crumple.weights(case.dir)
				for _, zone in Crumple.ZONES do
					near(w[zone], if zone == case.zone then 1 else 0, 1e-9, `{case.zone} -> {zone}`)
				end
			end
		end,
		["weights: diagonals share, squared and scaled to the strongest"] = function()
			local equal = Crumple.weights({ X = -1, Y = 0, Z = -1 })
			near(equal.Front, 1, 1e-9, "front")
			near(equal.Left, 1, 1e-9, "left")
			near(equal.Rear, 0, 1e-9, "rear")
			local skew = Crumple.weights({ X = -1, Y = 0, Z = -2 })
			near(skew.Front, 1, 1e-9, "2:1 front")
			near(skew.Left, 0.25, 1e-9, "2:1 left")
			local none = Crumple.weights({ X = 0, Y = 0, Z = 0 })
			for _, zone in Crumple.ZONES do
				near(none[zone], 0, 1e-9, "zero dir")
			end
		end,
		["new is all zeros in the fixed zone order"] = function()
			expect.deepEq(Crumple.ZONES, { "Front", "Rear", "Left", "Right", "Top" })
			local s = Crumple.new()
			for _, zone in Crumple.ZONES do
				expect.eq(s[zone], 0, zone)
			end
		end,
		["severity: 10 and below none, 80 and above full"] = function()
			near(Crumple.severity(10), 0, 1e-9, "10")
			near(Crumple.severity(45), 0.5, 1e-9, "45")
			near(Crumple.severity(80), 1, 1e-9, "80")
			near(Crumple.severity(200), 1, 1e-9, "200")
			near(Crumple.severity(0), 0, 1e-9, "0")
		end,
		["add: clamps at 1 and leaves other zones alone"] = function()
			local start = Crumple.new()
			start.Front = 0.8
			start.Right = 0.2
			local after = Crumple.add(start, { X = 0, Y = 0, Z = -1 }, 0.5)
			near(after.Front, 1, 1e-9, "clamped")
			near(after.Right, 0.2, 1e-9, "right kept")
			near(after.Rear, 0, 1e-9, "rear kept")
			near(after.Left, 0, 1e-9, "left kept")
			near(after.Top, 0, 1e-9, "top kept")
			near(start.Front, 0.8, 1e-9, "input not changed")
		end,
		["encode and decode round-trip"] = function()
			local s = Crumple.new()
			s.Front = 0.35
			s.Left = 0.1
			expect.eq(Crumple.encode(s), "0.35,0,0.1,0,0")
			local back = Crumple.decode("0.35,0,0.1,0,0")
			expect.deepEq(back, s)
			expect.eq(Crumple.encode(back), "0.35,0,0.1,0,0")
			expect.eq(Crumple.encode(Crumple.new()), "0,0,0,0,0")
			expect.eq(Crumple.encode(Crumple.decode("0.123,0.5,1,0.999,0.004")), "0.12,0.5,1,1,0")
		end,
		["decode: junk gives zeros, numbers are clamped"] = function()
			local zeros = Crumple.new()
			expect.deepEq(Crumple.decode(nil), zeros, "nil")
			expect.deepEq(Crumple.decode("junk"), zeros, "junk")
			expect.deepEq(Crumple.decode("1,2"), zeros, "two numbers")
			expect.deepEq(Crumple.decode(5), zeros, "number")
			local clamped = Crumple.decode("2,-1,0.5,0,9")
			expect.deepEq(clamped, { Front = 1, Rear = 0, Left = 0.5, Right = 0, Top = 1 })
		end,
		["warpZ: middle untouched, nose pulled back, monotonic"] = function()
			local hl = 8
			near(Crumple.warpZ(0, hl, 1, 1), 0, 1e-9, "middle")
			near(Crumple.warpZ(-hl, hl, 0, 0), -hl, 1e-9, "no crumple")
			near(Crumple.warpZ(-hl, hl, 1, 0) + hl, 0.38 * 0.85 * hl, 1e-9, "nose")
			near(Crumple.warpZ(hl, hl, 0, 1), hl - 0.34 * 0.75 * hl, 1e-9, "tail")
			local previous = -math.huge
			for i = 0, 20 do
				local z = -hl + (2 * hl) * i / 20
				local w = Crumple.warpZ(z, hl, 1, 1)
				expect.truthy(w >= previous, `monotonic at {i}`)
				previous = w
			end
		end,
		["warpX: middle untouched, flanks pulled in, monotonic"] = function()
			local hw = 3
			near(Crumple.warpX(0, hw, 1, 1), 0, 1e-9, "middle")
			near(Crumple.warpX(-hw, hw, 1, 0) + hw, 0.30 * 0.65 * hw, 1e-9, "left")
			near(Crumple.warpX(hw, hw, 0, 1), hw - 0.30 * 0.65 * hw, 1e-9, "right")
			near(Crumple.warpX(hw, hw, 1, 0), hw, 1e-9, "other side untouched")
			local previous = -math.huge
			for i = 0, 20 do
				local x = -hw + (2 * hw) * i / 20
				local w = Crumple.warpX(x, hw, 1, 1)
				expect.truthy(w >= previous, `monotonic at {i}`)
				previous = w
			end
		end,
		["warpY: below the roof untouched, roof pressed down, monotonic"] = function()
			local yStart = 4
			near(Crumple.warpY(2, yStart, 1), 2, 1e-9, "below")
			near(Crumple.warpY(6, yStart, 0), 6, 1e-9, "no crumple")
			near(Crumple.warpY(6, yStart, 1), 4 + 2 * 0.65, 1e-9, "roof")
			local previous = -math.huge
			for i = 0, 20 do
				local w = Crumple.warpY(i * 0.4, yStart, 1)
				expect.truthy(w >= previous, `monotonic at {i}`)
				previous = w
			end
		end,
		["zoneOf: each zone and the core"] = function()
			local hw, hl, ys = 3, 8, 4
			expect.eq(Crumple.zoneOf(0, 0, -5, hw, hl, ys), "Front")
			expect.eq(Crumple.zoneOf(0, 0, 5, hw, hl, ys), "Rear")
			expect.eq(Crumple.zoneOf(-2, 0, 0, hw, hl, ys), "Left")
			expect.eq(Crumple.zoneOf(2, 0, 0, hw, hl, ys), "Right")
			expect.eq(Crumple.zoneOf(0, 5, 0, hw, hl, ys), "Top")
			expect.eq(Crumple.zoneOf(0, 1, 0, hw, hl, ys), "Core")
			expect.eq(Crumple.zoneOf(-2, 5, -5, hw, hl, ys), "Front", "front wins over left and top")
		end,
		["SECTION_ZONE maps section names to zones"] = function()
			expect.eq(Crumple.SECTION_ZONE.Hood, "Front")
			expect.eq(Crumple.SECTION_ZONE.DoorFL, "Left")
			expect.eq(Crumple.SECTION_ZONE.DoorRR, "Right")
			expect.eq(Crumple.SECTION_ZONE.Trunk, "Rear")
			expect.eq(Crumple.SECTION_ZONE.Roof, "Top")
			expect.eq(Crumple.SECTION_ZONE.Mystery, nil, "unknown names are not listed (callers use Core)")
		end,
		["jitter is deterministic and inside -1..1"] = function()
			for index = 1, 60 do
				for salt = 1, 3 do
					local a = Crumple.jitter(index, salt)
					expect.eq(a, Crumple.jitter(index, salt), "same inputs")
					expect.truthy(a >= -1 and a <= 1, `range at {index},{salt}`)
				end
			end
			expect.truthy(Crumple.jitter(1, 1) ~= Crumple.jitter(2, 1), "differs per index")
		end,
	}
end

return makeTests()
