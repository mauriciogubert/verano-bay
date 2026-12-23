--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local DefaultData = loadShared("Logic/DefaultData")

	local function deepCopy(t: any): any
		if type(t) ~= "table" then
			return t
		end
		local c = {}
		for k, v in t do
			c[k] = deepCopy(v)
		end
		return c
	end

	return {
		["template has the starting values"] = function()
			local t = DefaultData.template()
			expect.eq(t.cash, 2500, "cash")
			expect.eq(t.rank, nil, "no ranks, ever")
			expect.eq(t.xp, nil, "no XP, ever")
			expect.eq(t.version, 5, "version")
			expect.eq(next(t.inventory), nil, "inventory empty")
			expect.eq(t.ammo.P9, 48, "ammo.P9")
			expect.eq(t.garageSlots, 12, "garageSlots")
			expect.eq(t.bagTier, 1, "bagTier")
			expect.eq(t.ownedWeapons.P9, true, "ownedWeapons.P9")
			expect.eq(next(t.ownedCars), nil, "ownedCars empty")
			expect.eq(t.createdAt, 0, "createdAt")
		end,
		["templates are independent"] = function()
			local t1 = DefaultData.template()
			local t2 = DefaultData.template()
			t1.ownedWeapons.SMG = true
			expect.eq(t2.ownedWeapons.SMG, nil)
		end,
		["initNew adds the starter car once"] = function()
			local t = DefaultData.template()
			expect.eq(DefaultData.initNew(t, 1700000000, "guid-1"), true, "returned")
			expect.eq(t.createdAt, 1700000000, "createdAt")
			expect.eq(t.ownedCars["guid-1"].modelId, "KaitoMino", "modelId")
			expect.eq(t.inventory.w1.id, "P9", "P9 on the wheel")
			local have = {}
			for _, stack in t.inventory do
				have[stack.id] = (have[stack.id] or 0) + stack.n
			end
			expect.deepEq(have, { P9 = 1, medkit = 1, bandage = 2, bar = 2, bag1 = 1 })
		end,
		["initNew leaves existing saves alone"] = function()
			local t = DefaultData.template()
			DefaultData.initNew(t, 1700000000, "guid-1")
			local before = deepCopy(t)
			expect.eq(DefaultData.initNew(t, 5, "guid-2"), false, "returned")
			expect.deepEq(t, before)
		end,
	}
end

return makeTests()
