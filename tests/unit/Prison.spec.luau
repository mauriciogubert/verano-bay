--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local Prison = loadShared("Logic/Prison")
	return {
		["over, through or under the wall is out; the drain itself is not"] = function()
			expect.eq(Prison.outside(Vector3.new(0, 3, 0)), false)
			expect.eq(Prison.outside(Vector3.new(-129, 3, -53)), false)
			expect.eq(Prison.outside(Vector3.new(-136, 3, -53)), true)
			expect.eq(Prison.outside(Vector3.new(140, -6, 112)), false)
			expect.eq(Prison.outside(Vector3.new(168, 3, 112)), true)
			expect.eq(Prison.outside(Vector3.new(0, 3, -140)), true)
			expect.eq(Prison.outside(Vector3.new(2000, 3, 0)), false)
		end,
		["officers only care about a reason"] = function()
			expect.eq(Prison.reach(false, false, false, false), 0)
			expect.eq(Prison.reach(false, true, false, false), Prison.SIGHT_ITEM)
			expect.eq(Prison.reach(true, false, false, true), Prison.SIGHT_ESCAPE)
			expect.eq(Prison.reach(false, false, true, false), Prison.SIGHT_ESCAPE)
			expect.eq(Prison.reach(false, false, true, true), 0)
		end,
		["pockets are picked from behind"] = function()
			local look = Vector3.new(0, 0, -1)
			expect.eq(Prison.behind(look, Vector3.new(0, 0, 4)), true)
			expect.eq(Prison.behind(look, Vector3.new(0, 0, -4)), false)
			expect.eq(Prison.behind(look, Vector3.new(4, 0, 0)), false)
		end,
		["searchlights stay on the yard and keep moving"] = function()
			for i = 1, 2 do
				for t = 0, 400, 3 do
					local p = Prison.spot(i, t)
					expect.eq(math.abs(p.X) < 126 and math.abs(p.Z) < 126, true)
					expect.eq((Prison.spot(i, t + 1) - p).Magnitude < 40, true)
				end
			end
		end,
		["night and day"] = function()
			expect.eq(Prison.night(Prison.clock(10)), false)
			expect.eq(Prison.night(Prison.clock(420)), false)
			expect.eq(Prison.night(Prison.clock(1000)), true)
		end,
	}
end

return makeTests()
