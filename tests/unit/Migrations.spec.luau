--!strict
local expect = require("./expect")
local Migrations = require("../../src/shared/Logic/Migrations")

return {
	["already current is a no-op"] = function()
		local ok, err = Migrations.migrate({ version = 1 }, {}, 1)
		expect.eq(ok, true, "ok")
		expect.eq(err, nil, "err")
	end,
	["runs steps in order"] = function()
		local steps = {
			[1] = function(d)
				d.a = 1
			end,
			[2] = function(d)
				d.b = d.a + 1
			end,
		}
		local d: { [string]: any } = { version = 1 }
		local ok, err = Migrations.migrate(d, steps, 3)
		expect.eq(ok, true, "ok")
		expect.eq(err, nil, "err")
		expect.eq(d.version, 3, "version")
		expect.eq(d.b, 2, "b")
	end,
	["missing step fails"] = function()
		local ok, err = Migrations.migrate({ version = 1 }, {}, 2)
		expect.eq(ok, false, "ok")
		expect.eq(err, "no migration from version 1", "err")
	end,
	["newer save is refused untouched"] = function()
		local d = { version = 3, cash = 9 }
		local ok, err = Migrations.migrate(d, {}, 2)
		expect.eq(ok, false, "ok")
		expect.eq(err, "save version 3 is newer than code version 2", "err")
		expect.deepEq(d, { version = 3, cash = 9 })
	end,
	["missing version fails"] = function()
		local ok, err = Migrations.migrate({}, {}, 1)
		expect.eq(ok, false, "ok")
		expect.eq(err, "save has no version", "err")
	end,
}
