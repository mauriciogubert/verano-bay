--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local Random = require("./Random")

local function makeTests(): { [string]: () -> () }
	local Loot = loadShared("Logic/Loot")
	local Config = loadShared("Config/Loot")
	local Items = loadShared("Config/Items")
	local Weapons = loadShared("Config/Weapons")

	return {
		["every pocket holds real supplies and little cash"] = function()
			for kind, pockets in Config.pockets do
				assert(#pockets.name > 0, kind)
				assert(pockets.cash[1] >= 1 and pockets.cash[1] <= pockets.cash[2], `{kind} cash`)
				assert(pockets.cash[2] <= 100, `{kind} carries a fortune`)
				for _, item in pockets.items do
					local def = Items.list[item.id]
					assert(def ~= nil and def.kind == "consumable", `{kind}: {item.id}`)
					assert(item.min >= 1 and item.min <= item.max and item.max <= def.stack, `{kind}: {item.id} count`)
					assert(item.chance > 0 and item.chance <= 1, `{kind}: {item.id} chance`)
				end
			end
		end,
		["a citizen's marker goes before the body does, and is worth less than a job"] = function()
			assert(Config.citizen.seconds < 45, "marker outlives the body")
			local perMinute = 60 / Config.citizen.every * Config.pockets.civilian.cash[2]
			assert(perMinute <= 200, `{perMinute} dollars a minute`)
		end,
		["whose pockets: the kit first, then the name"] = function()
			expect.eq(Loot.kindOf("swat", "Officer"), "swat")
			expect.eq(Loot.kindOf(nil, "Clerk"), "clerk")
			expect.eq(Loot.kindOf(nil, nil), "civilian")
			expect.eq(Loot.kindOf("nonsense", "Pedestrian3"), "civilian")
			expect.eq(Loot.kindOf(12, 7), "civilian")
		end,
		["rolls stay inside the table and the same seed gives the same find"] = function()
			for kind, pockets in Config.pockets do
				local a, b = Random.new(99), Random.new(99)
				local cash = 0
				for _ = 1, 300 do
					local find = Loot.roll(kind, nil, a)
					expect.deepEq(Loot.roll(kind, nil, b), find)
					assert(find.cash == 0 or (find.cash >= pockets.cash[1] and find.cash <= pockets.cash[2]), "cash")
					cash += find.cash
					for _, item in find.items do
						local n = item.n
						assert(n >= 1 and n <= Items.list[item.id].stack and n % 1 == 0, `{n} x {item.id}`)
					end
					expect.eq(find.gun, nil, "no gun in the hand")
					expect.eq(find.rounds, 0)
				end
				assert(cash > 0, `{kind} never has any cash`)
			end
		end,
		["the gun they held comes with whole magazines, a stun gun never"] = function()
			local rng = Random.new(5)
			for _ = 1, 50 do
				local find = Loot.roll("swat", "M4", rng)
				expect.eq(find.gun, "M4")
				local mags = find.rounds / Weapons.list.M4.mag
				assert(mags % 1 == 0 and mags >= 1 and mags <= Config.pockets.swat.mags[2], `{mags} magazines`)
			end
			expect.eq(Loot.roll("officer", "STUN", rng).gun, nil)
			expect.eq(Loot.roll("officer", "ghost", rng).gun, nil)
			expect.eq(Loot.roll("nonsense", "P9", rng).gun, "P9", "unknown kind")
		end,
		["rounds stop at what may be carried"] = function()
			expect.eq(Loot.roundsThatFit("M4", 0, 60), 60)
			expect.eq(Loot.roundsThatFit("M4", Weapons.maxAmmo - 10, 60), 10)
			expect.eq(Loot.roundsThatFit("M4", Weapons.maxAmmo, 60), 0)
			expect.eq(Loot.roundsThatFit("FRAG", 4, 9), 1, "its own limit")
			expect.eq(Loot.roundsThatFit("M4", 0, -5), 0)
			expect.eq(Loot.roundsThatFit("ghost", 0, 5), 0)
		end,
	}
end

return makeTests()
