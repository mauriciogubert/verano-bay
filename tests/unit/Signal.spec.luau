--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Signal = loadShared("Util/Signal")

	return {
		["calls handlers in connect order with args"] = function()
			local log = {}
			local s = Signal.new()
			s:Connect(function(n, x)
				table.insert(log, `A:{n}:{x}`)
			end)
			s:Connect(function(n, x)
				table.insert(log, `B:{n}:{x}`)
			end)
			s:Fire(1, "x")
			expect.deepEq(log, { "A:1:x", "B:1:x" })
		end,
		["disconnected handler is not called"] = function()
			local log = {}
			local s = Signal.new()
			local c = s:Connect(function()
				table.insert(log, "A")
			end)
			c:Disconnect()
			s:Fire()
			expect.eq(#log, 0)
		end,
		["disconnect during fire skips that handler"] = function()
			local log = {}
			local s = Signal.new()
			local b: any
			s:Connect(function()
				table.insert(log, "A")
				b:Disconnect()
			end)
			b = s:Connect(function()
				table.insert(log, "B")
			end)
			s:Connect(function()
				table.insert(log, "C")
			end)
			s:Fire()
			expect.deepEq(log, { "A", "C" })
		end,
		["all handlers run, then first error raises"] = function()
			local log = {}
			local s = Signal.new()
			s:Connect(function()
				error("boom")
			end)
			s:Connect(function()
				table.insert(log, "B")
			end)
			expect.errors(function()
				s:Fire()
			end, "boom")
			expect.deepEq(log, { "B" })
		end,
		["DisconnectAll removes every handler"] = function()
			local log = {}
			local s = Signal.new()
			s:Connect(function()
				table.insert(log, "A")
			end)
			s:Connect(function()
				table.insert(log, "B")
			end)
			s:DisconnectAll()
			s:Fire()
			expect.eq(#log, 0)
		end,
	}
end

return makeTests()
