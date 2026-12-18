--!nonstrict
-- Simulation test for the client bootstrap's load order.
local expect = require("../unit/expect")
local World = require("./World")

return {
	["the client waits for game.Loaded before the first require"] = function()
		local world = World.new({ side = "client", loaded = false })
		pcall(world.runScript, "src/client/Main.client.luau") -- later steps need a real client; only order matters
		expect.truthy(#world.order > 0, "the script ran")
		expect.eq(world.order[1], "waited for game.Loaded", "first step")
	end,
}
