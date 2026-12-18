--!strict
local expect = require("./expect")
local roblox = require("@lune/roblox")
local Schema = require("../../src/shared/Net/Schema")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

type Case = { rules: { any }, args: { any }, count: number, ok: boolean, err: string? }

local cases: { [string]: Case } = {
	["accepts a valid string"] = { rules = { { type = "string" } }, args = { "hi" }, count = 1, ok = true, err = nil },
	["rejects a wrong type"] = {
		rules = { { type = "string" } },
		args = { 5 },
		count = 1,
		ok = false,
		err = "arg 1: expected string, got number",
	},
	["rejects a table for a string"] = {
		rules = { { type = "string" } },
		args = { {} },
		count = 1,
		ok = false,
		err = "arg 1: expected string, got table",
	},
	["rejects NaN"] = { rules = { { type = "number" } }, args = { 0 / 0 }, count = 1, ok = false, err = "arg 1: NaN" },
	["rejects infinity"] = {
		rules = { { type = "number" } },
		args = { math.huge },
		count = 1,
		ok = false,
		err = "arg 1: infinite",
	},
	["rejects negative infinity"] = {
		rules = { { type = "number" } },
		args = { -math.huge },
		count = 1,
		ok = false,
		err = "arg 1: infinite",
	},
	["rejects too many args"] = {
		rules = { { type = "string" } },
		args = { "a", "b" },
		count = 2,
		ok = false,
		err = "too many arguments (got 2, max 1)",
	},
	["rejects a missing required arg"] = {
		rules = { { type = "string" } },
		args = {},
		count = 0,
		ok = false,
		err = "arg 1: missing",
	},
	["allows a missing optional arg"] = {
		rules = { { type = "string", optional = true } },
		args = {},
		count = 0,
		ok = true,
		err = nil,
	},
	["rejects a non-integer"] = {
		rules = { { type = "number", integer = true } },
		args = { 1.5 },
		count = 1,
		ok = false,
		err = "arg 1: not an integer",
	},
	["rejects below min"] = {
		rules = { { type = "number", min = 0 } },
		args = { -1 },
		count = 1,
		ok = false,
		err = "arg 1: below min 0",
	},
	["rejects above max"] = {
		rules = { { type = "number", max = 100 } },
		args = { 101 },
		count = 1,
		ok = false,
		err = "arg 1: above max 100",
	},
	["rejects a string over maxLen"] = {
		rules = { { type = "string", maxLen = 32 } },
		args = { string.rep("a", 33) },
		count = 1,
		ok = false,
		err = "arg 1: too long (33 > 32)",
	},
	["default maxLen is 200"] = {
		rules = { { type = "string" } },
		args = { string.rep("a", 201) },
		count = 1,
		ok = false,
		err = "arg 1: too long (201 > 200)",
	},
	["rejects invalid UTF-8"] = {
		rules = { { type = "string" } },
		args = { "\255" },
		count = 1,
		ok = false,
		err = "arg 1: invalid UTF-8",
	},
	["accepts a finite Vector3"] = {
		rules = { { type = "Vector3" } },
		args = { Vector3.new(1, 2, 3) },
		count = 1,
		ok = true,
		err = nil,
	},
	["rejects NaN inside a Vector3"] = {
		rules = { { type = "Vector3" } },
		args = { Vector3.new(0 / 0, 0, 0) },
		count = 1,
		ok = false,
		err = "arg 1: NaN",
	},
	["rejects infinity inside a Vector3"] = {
		rules = { { type = "Vector3" } },
		args = { Vector3.new(0, math.huge, 0) },
		count = 1,
		ok = false,
		err = "arg 1: infinite",
	},
	["accepts a finite CFrame"] = {
		rules = { { type = "CFrame" } },
		args = { CFrame.new(1, 2, 3) },
		count = 1,
		ok = true,
		err = nil,
	},
	["rejects NaN inside a CFrame"] = {
		rules = { { type = "CFrame" } },
		args = { CFrame.new(0, 0 / 0, 0) },
		count = 1,
		ok = false,
		err = "arg 1: NaN",
	},
	["rejects infinity inside a CFrame"] = {
		rules = { { type = "CFrame" } },
		args = { CFrame.new(-math.huge, 0, 0) },
		count = 1,
		ok = false,
		err = "arg 1: infinite",
	},
	["reports the right arg index"] = {
		rules = { { type = "string" }, { type = "number" } },
		args = { "a", "b" },
		count = 2,
		ok = false,
		err = "arg 2: expected number, got string",
	},
}

local tests: { [string]: () -> () } = {}
for name, c in cases do
	tests[name] = function()
		local ok, err = Schema.validate(c.rules :: any, c.args, c.count)
		expect.eq(ok, c.ok, "ok")
		expect.eq(err, c.err, "err")
	end
end

return tests
