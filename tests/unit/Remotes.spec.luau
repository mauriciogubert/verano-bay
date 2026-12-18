--!strict
local expect = require("./expect")
local Remotes = require("../../src/shared/Net/Remotes")

return {
	["every c2s remote declares args and a rate limit"] = function()
		local count = 0
		for name, def in Remotes do
			if def.dir == "c2s" then
				count += 1
				expect.eq(type(def.args), "table", `{name}.args`)
				expect.truthy((def.ratePerSec or 0) > 0, `{name}.ratePerSec > 0`)
				expect.truthy((def.burst or 0) >= 1, `{name}.burst >= 1`)
			end
		end
		expect.truthy(count > 0, "has c2s remotes")
	end,
	["s2c remotes declare no args or rate limit"] = function()
		local count = 0
		for name, def in Remotes do
			if def.dir == "s2c" then
				count += 1
				expect.eq(def.args, nil, `{name}.args`)
				expect.eq(def.ratePerSec, nil, `{name}.ratePerSec`)
			end
		end
		expect.truthy(count > 0, "has s2c remotes")
	end,
	["Ping takes one string of at most 32 chars"] = function()
		expect.deepEq(Remotes.Ping.args, { { type = "string", maxLen = 32 } })
	end,
}
