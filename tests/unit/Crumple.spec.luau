--!nonstrict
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
		["severity: nothing below the threshold, a real dent at it, full at the top"] = function()
			expect.eq(Crumple.severity(0), 0)
			expect.eq(Crumple.severity(Crumple.THRESHOLD - 0.1), 0)
			near(Crumple.severity(Crumple.THRESHOLD), 0.25, 1e-9, "threshold")
			near(Crumple.severity(Crumple.FULL), 1, 1e-9, "full")
			near(Crumple.severity(400), 1, 1e-9, "beyond")
		end,
		["add: a second hit adds part of itself, clamps, leaves other zones alone"] = function()
			local start = Crumple.new()
			start.Front = 0.8
			start.Right = 0.2
			local after = Crumple.add(start, { X = 0, Y = 0, Z = -1 }, 0.4)
			near(after.Front, 0.98, 1e-9, "added")
			near(Crumple.add(start, { X = 0, Y = 0, Z = -1 }, 1).Front, 1, 1e-9, "clamped")
			near(after.Right, 0.2, 1e-9, "right kept")
			near(after.Rear + after.Left + after.Top, 0, 1e-9, "others kept")
			near(start.Front, 0.8, 1e-9, "input not changed")
		end,
		["add: remembers where it was hit"] = function()
			local one = Crumple.add(Crumple.new(), { X = 0, Y = 0, Z = -1 }, 0.5, { X = 0.8, Z = -1 })
			near(one.FrontAt, 0.8, 1e-9, "first")
			local two = Crumple.add(one, { X = 0, Y = 0, Z = -1 }, 0.5, { X = -0.8, Z = -1 })
			near(two.FrontAt, 0, 1e-9, "between the two")
			near(
				Crumple.add(Crumple.new(), { X = 1, Y = 0, Z = 0 }, 0.5, { X = 1, Z = 0.3 }).RightAt,
				0.3,
				1e-9,
				"along the side"
			)
		end,
		["encode and decode round-trip"] = function()
			local s = Crumple.new()
			s.Front = 0.35
			s.Left = 0.1
			s.FrontAt = -0.5
			expect.eq(Crumple.encode(s), "0.35,0,0.1,0,0,-0.5,0,0,0")
			expect.deepEq(Crumple.decode(Crumple.encode(s)), s)
			near(Crumple.decode("0.35,0,0.1,0,0").Front, 0.35, 1e-9, "zones alone are enough")
		end,
		["decode: junk gives zeros, numbers are clamped"] = function()
			local zeros = Crumple.new()
			expect.deepEq(Crumple.decode(nil), zeros, "nil")
			expect.deepEq(Crumple.decode("junk"), zeros, "junk")
			expect.deepEq(Crumple.decode("1,2"), zeros, "two numbers")
			expect.deepEq(Crumple.decode(5), zeros, "number")
			local clamped = Crumple.decode("2,-1,0.5,0,9")
			near(clamped.Front, 1, 1e-9)
			near(clamped.Rear, 0, 1e-9)
			near(clamped.Left, 0.5, 1e-9)
			near(clamped.Top, 1, 1e-9)
		end,
		["move: no dent moves nothing, and the middle of the cabin floor never moves for an end hit"] = function()
			local w, h, l = 3.4, 5, 8.5
			local x, y, z = Crumple.move(2, 3, -8, Crumple.new(), w, h, l)
			near(x, 2, 1e-9)
			near(y, 3, 1e-9)
			near(z, -8, 1e-9)
			local s = Crumple.new()
			s.Front, s.Rear = 1, 1
			local _, _, mid = Crumple.move(0, 1, 0, s, w, h, l)
			near(mid, 0, 1e-9, "cabin")
		end,
		["move: both ends are pushed in and never fold over"] = function()
			local w, h, l = 3.4, 5, 8.5
			local s = Crumple.new()
			s.Front, s.Rear, s.FrontAt = 1, 1, 0.7
			for _, share in { -1, 0, 1 } do
				local last = -math.huge
				for i = -20, 20 do
					local _, _, z = Crumple.move(share * w, 2, i / 20 * l, s, w, h, l)
					expect.truthy(z > last, `order at {share},{i}`)
					last = z
				end
			end
			local _, _, hit = Crumple.move(w * 0.7, 2, -l, s, w, h, l)
			local _, _, other = Crumple.move(-w, 2, -l, s, w, h, l)
			expect.truthy(hit > other and other > -l, "the corner that was hit goes in furthest")
		end,
		["box: fits the dents"] = function()
			local w, h, l = 3.4, 5, 8.5
			local x0, x1, z0, z1 = Crumple.box(Crumple.new(), w, h, l)
			near(x0, -w, 1e-9)
			near(x1, w, 1e-9)
			near(z0, -l, 1e-9)
			near(z1, l, 1e-9)
			local s = Crumple.new()
			s.Front, s.Left = 1, 1
			x0, x1, z0, z1 = Crumple.box(s, w, h, l)
			expect.truthy(x0 > -w + 0.3 and z0 > -l + 1, "pulled in")
			near(z1, l, 1e-9, "tail stays")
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
