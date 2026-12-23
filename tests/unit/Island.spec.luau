--!nonstrict
-- Port of tests/studio/Island_spec.luau.
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Island = loadShared("Config/Island")

	return {
		["the districts stand on flat ground"] = function()
			for _, at in { { 0, 0 }, { 2772, 980 }, { -2500, -600 }, { 186, -2460 }, { 3400, -1900 } } do
				expect.eq(Island.ground(at[1], at[2]), Island.PAD_TOP, "pad height")
				expect.eq(Island.padDistance(at[1], at[2]), 0, "inside a pad")
			end
		end,
		["Harborside has sea to its west and south, and the old town to its south"] = function()
			expect.truthy(Island.shore(-3400, -600) < 0, "west of the docks")
			expect.truthy(Island.shore(-2700, -1400) < 0, "south of the docks")
			expect.truthy(Island.shore(3400, -2500) < 0, "marina bay")
			expect.truthy(Island.ground(-3400, -600) < Island.WATER_TOP, "sea floor under water")
		end,
		["the land rises away from the pads and the sea floor never drops below its limit"] = function()
			expect.truthy(Island.ground(1800, 3400) > 60, "northern mountain")
			expect.truthy(Island.ground(9500, -6000) >= Island.SEA_FLOOR, "open sea")
			expect.truthy(Island.shore(9500, -6000) < 0, "open sea is sea")
		end,
		["the ground is continuous across a pad edge on land"] = function()
			local inside = Island.ground(1000, 1329)
			local outside = Island.ground(1000, 1334)
			expect.truthy(math.abs(outside - inside) < 0.5, "no step at the pad edge")
		end,
		["every coast road starts and ends level with a street or another road"] = function()
			local samples = Island.roadSamples()
			local count = 0
			for _, road in Island.ROADS do
				local list = samples[road.name]
				count += 1
				expect.truthy(#list > 10, road.name .. " has samples")
				for _, s in { list[1], list[#list] } do
					local street = Island.streetLevel(s.pos.X, s.pos.Z)
					local nearStreet = street ~= nil and math.abs(s.pos.Y + Island.ROAD_LIFT - street) < 0.1
					local onRoad = false
					for name, other in samples do
						if name ~= road.name then
							for _, o in other do
								local dx, dz = o.pos.X - s.pos.X, o.pos.Z - s.pos.Z
								if dx * dx + dz * dz < 40 * 40 and math.abs(o.pos.Y - s.pos.Y) < 0.5 then
									onRoad = true
								end
							end
						end
					end
					expect.truthy(
						nearStreet or onRoad,
						`{road.name} end is level: {s.pos.Y + Island.ROAD_LIFT} against street {street}`
					)
				end
			end
			expect.eq(count, #Island.ROADS, "every road")
		end,
		["coast roads are never steeper than 15 in 100 and never under water"] = function()
			for name, list in Island.roadSamples() do
				for i = 2, #list do
					local rise = math.abs(list[i].pos.Y - list[i - 1].pos.Y)
					expect.truthy(rise / Island.SAMPLE_STEP < 0.15, name .. " gradient")
					expect.truthy(list[i].pos.Y > Island.WATER_TOP, name .. " above water")
				end
			end
		end,
		["height levels the ground under a road and reports pads"] = function()
			local list = Island.roadSamples().EastHills
			local mid = list[math.floor(#list / 2)]
			local h, kind = Island.height(mid.pos.X, mid.pos.Z)
			expect.eq(kind, "road", "road column")
			expect.truthy(h < mid.pos.Y + Island.ROAD_LIFT, "bed under the road surface")
			local _, pad = Island.height(0, 0)
			expect.eq(pad, "pad", "pad column")
		end,
	}
end

return makeTests()
