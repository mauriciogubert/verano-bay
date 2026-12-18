--!strict
local expect = require("./expect")
local DefaultData = require("../../src/shared/Logic/DefaultData")

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

return {
	["template has the starting values"] = function()
		local t = DefaultData.template()
		expect.eq(t.cash, 2500, "cash")
		expect.eq(t.rank, 1, "rank")
		expect.eq(t.version, 1, "version")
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
		expect.eq(t.ownedCars["guid-1"].modelId, "KaitoMino", "starter car")
	end,
	["initNew leaves existing saves alone"] = function()
		local t = DefaultData.template()
		DefaultData.initNew(t, 1700000000, "guid-1")
		local before = deepCopy(t)
		expect.eq(DefaultData.initNew(t, 5, "guid-2"), false, "returned")
		expect.deepEq(t, before)
	end,
}
