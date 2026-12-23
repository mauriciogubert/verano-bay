--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Impact = loadShared("Logic/Impact")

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
	}
end

return makeTests()
