--!nonstrict
-- Simulation tests for DataService, EconomyService and DebugService (real code, fake ProfileStore).
local task = require("@lune/task")
local expect = require("../unit/expect")
local loadShared = require("../unit/loadShared")
local World = require("./World")

local DATA = "src/shared/Config/Data.luau"
local VERSION = loadShared("Config/Data").schemaVersion -- what the real code saves as
local STEPS = "src/shared/Logic/MigrationSteps.luau"

local function boot(options)
	local world = World.new(options)
	world.bootServer()
	return world
end

local function joinAndWait(world, player)
	world.join(player)
	task.wait() -- let the PlayerAdded thread finish
	return player
end

local function count(t)
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

local function dataConfig(overrides)
	local config = { schemaVersion = 3, receiptHistory = 50, storeName = "PlayerData", loadTimeoutSeconds = 120 }
	for k, v in overrides do
		config[k] = v
	end
	return config
end

return {
	["a new player loads with the starting save"] = function()
		local world = boot()
		local you = joinAndWait(world, world.newPlayer("You", 1))
		expect.truthy(world.hasLog(`[Data] loaded You v{VERSION} cash=2500`), "loaded line")
		expect.eq(you:GetAttribute("Cash"), 2500, "Cash attribute")
		expect.eq(count(world.require("src/server/Services/DataService.luau"):GetData(you).ownedCars), 1, "starter car")
	end,
	["debug cash persists across a restart without a second starter car"] = function()
		local saved = {}
		local world = boot({ saved = saved })
		local you = joinAndWait(world, world.newPlayer("You", 1))
		world.remote("DebugAddCash").OnServerEvent:Fire(you)
		expect.eq(you:GetAttribute("Cash"), 2600, "after +100")
		expect.truthy(world.hasLog("[Economy] +$100 to You (debug)"), "economy line")
		world.leave(you)
		expect.eq(you.kicked, nil, "a normal leave does not kick")

		local world2 = boot({ saved = saved })
		local again = joinAndWait(world2, world2.newPlayer("You", 1))
		expect.truthy(world2.hasLog(`[Data] loaded You v{VERSION} cash=2600`), "restart keeps 2600")
		expect.eq(count(world2.require("src/server/Services/DataService.luau"):GetData(again).ownedCars), 1, "one car")
	end,
	["the client's copy of Cash is ignored"] = function()
		local world = boot()
		local you = joinAndWait(world, world.newPlayer("You", 1))
		you:SetAttribute("Cash", 999999) -- what a tampering client would see locally
		world.remote("DebugAddCash").OnServerEvent:Fire(you)
		expect.eq(world.require("src/server/Services/DataService.luau"):GetData(you).cash, 2600, "server cash")
		expect.eq(you:GetAttribute("Cash"), 2600, "attribute overwritten by the server")
	end,
	["leaving during the load ends cleanly (Cancel honoured)"] = function()
		local world = boot({ profileStore = { startDelay = 0.05 } })
		local quick = world.newPlayer("Quick", 2)
		world.join(quick)
		world.leave(quick)
		task.wait(0.15)
		expect.eq(#world.logs, 0, "no output at all")
		expect.eq(quick.kicked, nil, "no kick")
	end,
	["leaving during the load ends cleanly (profile arrives after leave)"] = function()
		local world = boot({ profileStore = { startDelay = 0.05, ignoreCancel = true } })
		local quick = world.newPlayer("Quick", 2)
		world.join(quick)
		world.leave(quick)
		task.wait(0.15)
		expect.eq(#world.logs, 0, "no output at all")
		expect.eq(quick.kicked, nil, "no kick")
		expect.truthy(world.saved["2"] ~= nil, "session released (saved once)")
	end,
	["no session kicks with the load-failed message"] = function()
		local world = boot({ profileStore = { returnsNil = true } })
		local p = joinAndWait(world, world.newPlayer("Fail", 3))
		expect.eq(p.kicked, "We couldn't load your save. Please rejoin.")
	end,
	["a save from newer code kicks out-of-date and stays untouched"] = function()
		local saved = { ["4"] = { version = VERSION + 1, cash = 5 } }
		local world = boot({ saved = saved })
		local p = joinAndWait(world, world.newPlayer("Newer", 4))
		expect.eq(p.kicked, "This server is out of date. Please rejoin.", "kick")
		expect.deepEq(saved["4"], { version = VERSION + 1, cash = 5 }, "save untouched")
	end,
	["Grant rejects bad amounts and unloaded players"] = function()
		local world = boot()
		local economy = world.require("src/server/Services/EconomyService.luau")
		local p = joinAndWait(world, world.newPlayer("G", 5))
		for _, bad in { 0, -1, 1.5, 0 / 0, math.huge, 10000001 } do
			expect.eq(economy:Grant(p, bad, "t"), false, `Grant({bad})`)
		end
		expect.eq(economy:Grant(world.newPlayer("Nobody", 6), 100, "t"), false, "unloaded")
	end,
	["a live server ignores DebugAddCash and refuses the test hook"] = function()
		local world = boot({ studio = false })
		local p = joinAndWait(world, world.newPlayer("Live", 7))
		world.remote("DebugAddCash").OnServerEvent:Fire(p)
		expect.eq(p:GetAttribute("Cash"), 2500, "cash unchanged")
		expect.errors(function()
			world.require("src/server/Services/DataService.luau"):_endSessionForTest(p)
		end, "Studio-only")
		expect.eq(world.ServerScriptService.Server:FindFirstChild("DebugEndSession"), nil, "no debug event live")
	end,
	-- Review fixes ---------------------------------------------------------------------------
	["the Studio DebugEndSession event kicks like a stolen session"] = function()
		local world = boot()
		local you = joinAndWait(world, world.newPlayer("You", 1))
		-- The command bar gets its own module copy, so a module-level hook would do nothing:
		world.requireInFreshEnvironment("src/server/Services/DataService.luau")
		local event = world.ServerScriptService.Server:FindFirstChild("DebugEndSession")
		expect.truthy(event ~= nil, "DebugEndSession exists in Studio")
		event:Fire(you)
		expect.eq(you.kicked, "Your save was opened somewhere else. Please rejoin.", "kick text")
	end,
	["a migration step that throws kicks and leaves the save unchanged"] = function()
		local saved = { ["8"] = { version = 1, cash = 700 } }
		local world = boot({
			saved = saved,
			overrides = {
				[DATA] = dataConfig({ schemaVersion = 2 }),
				[STEPS] = {
					[1] = function()
						error("boom")
					end,
				},
			},
		})
		local p = joinAndWait(world, world.newPlayer("Boom", 8))
		expect.eq(p.kicked, "We couldn't load your save. Please rejoin.", "kick")
		expect.deepEq(saved["8"], { version = 1, cash = 700 }, "save unchanged and session ended")
		expect.eq(world.require("src/server/Services/DataService.luau"):GetData(p), nil, "no data served")
	end,
	["a half-finished migration leaves the save unchanged"] = function()
		local saved = { ["9"] = { version = 1, cash = 700 } }
		local world = boot({
			saved = saved,
			overrides = {
				[DATA] = dataConfig({ schemaVersion = 3 }),
				[STEPS] = {
					[1] = function(d)
						d.extra = true
					end,
				},
			},
		})
		local p = joinAndWait(world, world.newPlayer("Half", 9))
		expect.eq(p.kicked, "This server is out of date. Please rejoin.", "kick")
		expect.deepEq(saved["9"], { version = 1, cash = 700 }, "no half-migrated save written")
	end,
	["a save that never loads kicks after the load timeout"] = function()
		local world = boot({
			profileStore = { neverStarts = true },
			overrides = { [DATA] = dataConfig({ loadTimeoutSeconds = 0.05 }) },
		})
		local p = world.newPlayer("Slow", 10)
		world.join(p)
		task.wait(0.3)
		expect.eq(p.kicked, "We couldn't load your save. Please rejoin.")
	end,
	["an analytics failure does not make Grant throw"] = function()
		local world = boot({ analyticsErrors = true })
		local economy = world.require("src/server/Services/EconomyService.luau")
		local p = joinAndWait(world, world.newPlayer("A", 11))
		local ok, result = pcall(function()
			return economy:Grant(p, 100, "t")
		end)
		expect.eq(ok, true, "no throw")
		expect.eq(result, true, "granted")
		expect.eq(p:GetAttribute("Cash"), 2600, "cash")
	end,
}
