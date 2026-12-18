--!strict
local expect = require("./expect")
local Signal = require("../../src/shared/Util/Signal")

return {
	["calls handlers in connect order with args"] = function()
		local log = {}
		local signal = Signal.new()
		signal:Connect(function(n, s)
			table.insert(log, `A:{n}:{s}`)
		end)
		signal:Connect(function(n, s)
			table.insert(log, `B:{n}:{s}`)
		end)
		signal:Fire(1, "x")
		expect.deepEq(log, { "A:1:x", "B:1:x" })
	end,
	["disconnected handler is not called"] = function()
		local log = {}
		local signal = Signal.new()
		local connection = signal:Connect(function()
			table.insert(log, "A")
		end)
		connection:Disconnect()
		signal:Fire()
		expect.deepEq(log, {})
	end,
	["disconnect during fire skips that handler"] = function()
		local log = {}
		local signal = Signal.new()
		local b
		signal:Connect(function()
			table.insert(log, "A")
			b:Disconnect()
		end)
		b = signal:Connect(function()
			table.insert(log, "B")
		end)
		signal:Connect(function()
			table.insert(log, "C")
		end)
		signal:Fire()
		expect.deepEq(log, { "A", "C" })
	end,
	["all handlers run, then first error raises"] = function()
		local log = {}
		local signal = Signal.new()
		signal:Connect(function()
			error("boom")
		end)
		signal:Connect(function()
			table.insert(log, "B")
		end)
		expect.errors(function()
			signal:Fire()
		end, "boom")
		expect.deepEq(log, { "B" })
	end,
	["DisconnectAll removes every handler"] = function()
		local log = {}
		local signal = Signal.new()
		signal:Connect(function()
			table.insert(log, "A")
		end)
		signal:Connect(function()
			table.insert(log, "B")
		end)
		signal:DisconnectAll()
		signal:Fire()
		expect.deepEq(log, {})
	end,
}
