--!strict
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
			expect.eq(t.rank, 1, "rank")
			expect.eq(t.version, 2, "version")
			expect.eq(t.ammo.P9, 48, "ammo.P9")
			expect.eq(t.garageSlots, 4, "garageSlots")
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
