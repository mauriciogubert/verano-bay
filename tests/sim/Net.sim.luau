--!nonstrict
-- Simulation tests for Net.luau (real code, fake Roblox services).
local expect = require("../unit/expect")
local World = require("./World")

local function boot()
	local world = World.new()
	world.bootServer()
	return world
end

local function warnings(world, prefix)
	local n = 0
	for _, line in world.logs do
		if line == prefix then
			n += 1
		end
	end
	return n
end

return {
	["Ping round trip replies to the sender"] = function()
		local world = boot()
		local you = world.newPlayer("You", 1)
		world.remote("Ping").OnServerEvent:Fire(you, "hello")
		local sent = world.remote("Pong").sent
		expect.eq(#sent, 1, "replies")
		expect.eq(sent[1].to, you, "to sender")
		expect.eq(sent[1].args[1], "hello", "payload")
	end,
	["a wrong type is rejected with the exact warning"] = function()
		local world = boot()
		local you = world.newPlayer("You", 1)
		world.remote("Ping").OnServerEvent:Fire(you, 12345)
		expect.truthy(world.hasLog("WARN [Net] rejected Ping from You: arg 1: expected string, got number"))
		expect.eq(#world.remote("Pong").sent, 0, "handler did not run")
	end,
	["a burst of 10 gives 4 replies then 6 rate-limit rejections"] = function()
		local world = boot()
		local you = world.newPlayer("You", 1)
		for _ = 1, 10 do
			world.remote("Ping").OnServerEvent:Fire(you, "x")
		end
		expect.eq(#world.remote("Pong").sent, 4, "replies")
		expect.eq(warnings(world, "WARN [Net] rejected Ping from You: rate limit"), 6, "rate-limit warnings")
	end,
	["a trailing nil counts as an argument"] = function()
		local world = boot()
		local got
		world.Net.rejected:Connect(function(_player, name, reason)
			got = { name, reason }
		end)
		world.remote("DebugAddCash").OnServerEvent:Fire(world.newPlayer("C", 3), nil)
		expect.deepEq(got, { "DebugAddCash", "too many arguments (got 1, max 0)" })
	end,
	["misuse errors name the remote"] = function()
		local world = boot()
		local you = world.newPlayer("You", 1)
		expect.errors(function()
			world.Net.fireClient("Nope", you)
		end, "[Net] unknown remote: Nope")
		expect.errors(function()
			world.Net.fireClient("Ping", you)
		end, "[Net] wrong direction: Ping")
		expect.errors(function()
			world.Net.onServerEvent("Ping", function() end)
		end, "[Net] handler already set: Ping")
	end,
	["PlayerRemoving resets the player's bucket"] = function()
		local world = boot()
		local you = world.newPlayer("You", 1)
		for _ = 1, 10 do
			world.remote("Ping").OnServerEvent:Fire(you, "x")
		end
		world.Players.PlayerRemoving:Fire(you)
		world.remote("Ping").OnServerEvent:Fire(you, "back")
		expect.eq(#world.remote("Pong").sent, 5, "one more reply after reset")
	end,
	["a client firing a server-to-client remote is rejected"] = function()
		local world = boot()
		local you = world.newPlayer("You", 1)
		local got
		world.Net.rejected:Connect(function(_player, name, reason)
			got = { name, reason }
		end)
		world.remote("Pong").OnServerEvent:Fire(you, "spoof")
		expect.truthy(world.hasLog("WARN [Net] rejected Pong from You: wrong direction"), "warned")
		expect.deepEq(got, { "Pong", "wrong direction" })
	end,
}
