--!strict
local expect = require("./expect")
local loadShared = require("./loadShared")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function makeTests(): { [string]: () -> () }
	local Schema = loadShared("Net/Schema")

	-- { name, rules, args, count, ok, err }
	local cases: { { any } } = {
		{ "accepts a valid string", { { type = "string" } }, { "hi" }, 1, true, nil },
		{ "rejects a wrong type", { { type = "string" } }, { 5 }, 1, false, "arg 1: expected string, got number" },
		{
			"rejects a table for a string",
			{ { type = "string" } },
			{ {} },
			1,
			false,
			"arg 1: expected string, got table",
		},
		{ "rejects NaN", { { type = "number" } }, { 0 / 0 }, 1, false, "arg 1: NaN" },
		{ "rejects infinity", { { type = "number" } }, { math.huge }, 1, false, "arg 1: infinite" },
		{ "rejects negative infinity", { { type = "number" } }, { -math.huge }, 1, false, "arg 1: infinite" },
		{
			"rejects too many args",
			{ { type = "string" } },
			{ "a", "b" },
			2,
			false,
			"too many arguments (got 2, max 1)",
		},
		{ "rejects a missing required arg", { { type = "string" } }, {}, 0, false, "arg 1: missing" },
		{ "allows a missing optional arg", { { type = "string", optional = true } }, {}, 0, true, nil },
		{
			"rejects a non-integer",
			{ { type = "number", integer = true } },
			{ 1.5 },
			1,
			false,
			"arg 1: not an integer",
		},
		{ "rejects below min", { { type = "number", min = 0 } }, { -1 }, 1, false, "arg 1: below min 0" },
		{ "rejects above max", { { type = "number", max = 100 } }, { 101 }, 1, false, "arg 1: above max 100" },
		{
			"rejects a string over maxLen",
			{ { type = "string", maxLen = 32 } },
			{ string.rep("a", 33) },
			1,
			false,
			"arg 1: too long (33 > 32)",
		},
		{
			"default maxLen is 200",
			{ { type = "string" } },
			{ string.rep("a", 201) },
			1,
			false,
			"arg 1: too long (201 > 200)",
		},
		{ "rejects invalid UTF-8", { { type = "string" } }, { "\255" }, 1, false, "arg 1: invalid UTF-8" },
		{
			"reports the right arg index",
			{ { type = "string" }, { type = "number" } },
			{ "a", "b" },
			2,
			false,
			"arg 2: expected number, got string",
		},
		-- Vector3/CFrame NaN and infinity (whole-branch review fix)
		{ "rejects a NaN Vector3", { { type = "Vector3" } }, { Vector3.new(0 / 0, 0, 0) }, 1, false, "arg 1: NaN" },
		{
			"rejects an infinite Vector3",
			{ { type = "Vector3" } },
			{ Vector3.new(0, math.huge, 0) },
			1,
			false,
			"arg 1: infinite",
		},
		{ "rejects a NaN CFrame", { { type = "CFrame" } }, { CFrame.new(0, 0 / 0, 0) }, 1, false, "arg 1: NaN" },
		{ "accepts a finite CFrame", { { type = "CFrame" } }, { CFrame.new(1, 2, 3) }, 1, true, nil },
	}

	local tests: { [string]: () -> () } = {}
	for _, c in cases do
		tests[c[1]] = function()
			local ok, err = Schema.validate(c[2], c[3], c[4])
			expect.eq(ok, c[5], "ok")
			expect.eq(err, c[6], "err")
		end
	end
	return tests
end

return makeTests()
