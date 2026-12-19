--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Police = loadShared("Logic/Police")

	return {
		["team cap is ceil(players x 0.35)"] = function()
			local want = { [1] = 1, [2] = 1, [3] = 2, [4] = 2, [5] = 2, [6] = 3, [10] = 4, [20] = 7, [30] = 11 }
			for players, cap in want do
				expect.eq(Police.teamCap(players), cap, `{players} players`)
			end
			expect.eq(Police.teamCap(0), 0, "empty")
		end,
		["team cap is enforced for fake servers of 1 to 30"] = function()
			for players = 1, 30 do
				local cap = Police.teamCap(players)
				local ok = Police.canJoin(5, 0, 1000, cap - 1, players, 0, 0)
				expect.eq(ok, true, `room at {players} players`)
				local full, why = Police.canJoin(5, 0, 1000, cap, players, 0, 0)
				expect.eq(full, false, `full at {players} players`)
				expect.eq(why, "The police team is full")
			end
		end,
		["joining needs rank, no ban, no Heat and no bag"] = function()
			local ok, why = Police.canJoin(4, 0, 1000, 0, 10, 0, 0)
			expect.eq(ok, false)
			expect.eq(why, "Police needs rank 5")
			ok, why = Police.canJoin(9, 1300, 1000, 0, 10, 0, 0)
			expect.eq(why, "Banned from police for 5 more min")
			ok, why = Police.canJoin(9, 0, 1000, 0, 10, 2, 0)
			expect.eq(why, "Lose your Heat first")
			ok, why = Police.canJoin(9, 0, 1000, 0, 10, 0, 50)
			expect.eq(why, "Bank your bag first")
			ok, why = Police.canJoin(9, 999, 1000, 0, 10, 0, 0)
			expect.eq(ok, true, "an old ban is over")
		end,
		["bounty is half the bag plus 250 per Heat"] = function()
			local pay, gone = Police.bounty(3000, 3, false)
			expect.eq(pay, 2250)
			expect.eq(gone, 1500)
			pay, gone = Police.bounty(1001, 2, false)
			expect.eq(pay, 1000, "odd bag rounds down for the cop")
			expect.eq(gone, 501)
			pay, gone = Police.bounty(0, 1, false)
			expect.eq(pay, 250)
			expect.eq(gone, 0)
		end,
		["re-arresting an escapee pays double"] = function()
			local pay, gone = Police.bounty(2000, 1, true)
			expect.eq(pay, 2500)
			expect.eq(gone, 1000)
		end,
		["three strikes in 10 minutes ban"] = function()
			local list, banned = Police.strike({}, 0)
			expect.eq(banned, false)
			list, banned = Police.strike(list, 100)
			expect.eq(banned, false)
			list, banned = Police.strike(list, 599)
			expect.eq(banned, true, "third inside the window")
			list, banned = Police.strike({ 0, 100 }, 650)
			expect.eq(banned, false, "the first strike expired")
			expect.eq(#list, 2)
		end,
	}
end

return makeTests()
