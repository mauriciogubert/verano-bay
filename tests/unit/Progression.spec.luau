--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local P = loadShared("Logic/Progression")

	return {
		["xp to next rank"] = function()
			expect.eq(P.xpToNext(1), 300)
			expect.eq(P.xpToNext(4), 450)
			expect.eq(P.xpToNext(99), 5200)
			expect.eq(P.xpToNext(100), 0)
		end,
		["totals match the 7.9 table"] = function()
			expect.eq(P.totalForRank(1), 0)
			expect.eq(P.totalForRank(5), 1500)
			expect.eq(P.totalForRank(10), 4500)
			expect.eq(P.totalForRank(20), 14250)
			expect.eq(P.totalForRank(25), 21000)
		end,
		["rank for xp"] = function()
			local r, into, need = P.rankForXp(0)
			expect.deepEq({ r, into, need }, { 1, 0, 300 })
			r, into, need = P.rankForXp(299)
			expect.deepEq({ r, into, need }, { 1, 299, 300 })
			r, into, need = P.rankForXp(300)
			expect.deepEq({ r, into, need }, { 2, 0, 350 })
			r = P.rankForXp(1500)
			expect.eq(r, 5)
			r, into, need = P.rankForXp(1e9)
			expect.deepEq({ r, need }, { 100, 0 })
		end,
		["negative and fractional xp"] = function()
			expect.eq((P.rankForXp(-50)), 1)
			expect.eq((P.rankForXp(1499.9)), 4)
		end,
	}
end

return makeTests()
