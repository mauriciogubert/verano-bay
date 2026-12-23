--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Impact = loadShared("Logic/Impact")
	local Crumple = loadShared("Vehicles/Crumple")

	return {
		["a jump never hurts, a big fall does, a huge one kills"] = function()
			expect.eq(Impact.fall(53), 0) -- landing from a normal jump
			expect.eq(Impact.fall(Impact.FALL_SAFE), 0)
			expect.truthy(Impact.fall(110) > 0 and Impact.fall(110) < 60)
			expect.truthy(Impact.fall(Impact.FALL_FATAL) >= 100)
		end,
		["faster cars hurt more and slow ones only push"] = function()
			expect.eq(Impact.car(Impact.CAR_MIN - 1), 0)
			expect.truthy(Impact.car(30) < Impact.car(50))
			expect.truthy(Impact.car(75) >= 100)
		end,
		["bodies fly up, harder for bigger guns, never absurdly fast"] = function()
			for _, class in { "pistol", "revolver", "rifle", "shotgun", "sniper", "grenade", "something new" } do
				for _, strength in { 0, 0.5, 1, 9 } do
					local l = Impact.launch(class, strength)
					expect.truthy(l.up > 0 and l.along > 0 and l.along < 200 and l.up < 200, class)
				end
			end
			expect.truthy(Impact.launch("shotgun").along > Impact.launch("pistol").along)
			local l = Impact.carLaunch(500)
			expect.truthy(l.along <= 190 and l.up <= 95 and l.spin <= 40)
		end,
		["an undamaged body keeps its shape"] = function()
			local x, y, z = Crumple.dent(1.2, 2.1, -5.5, Crumple.new(), 3, 6.5, 3, 1.5, 7)
			expect.truthy(math.abs(x - 1.2) < 1e-9 and math.abs(y - 2.1) < 1e-9 and math.abs(z + 5.5) < 1e-9)
		end,
		["a front crash shortens the nose, buckles the hood and leaves the trunk alone"] = function()
			local s = Crumple.new()
			s.Front = 1
			local rise = -math.huge
			for x = -2.5, 2.5, 0.5 do
				local _, _, z = Crumple.dent(x, 1.5, -6.5, s, 3, 6.5, 3, 1.5, 7)
				expect.truthy(z > -5.5 and z < 0, `nose {z}`)
				local _, y = Crumple.dent(x, 2.8, -3.8, s, 3, 6.5, 3, 1.5, 7)
				rise = math.max(rise, y - 2.8)
				local bx, by, bz = Crumple.dent(x, 2, 5, s, 3, 6.5, 3, 1.5, 7)
				expect.truthy(math.abs(bx - x) + math.abs(by - 2) + math.abs(bz - 5) < 1e-9)
			end
			expect.truthy(rise > 0.4, `hood {rise}`)
		end,
	}
end

return makeTests()
