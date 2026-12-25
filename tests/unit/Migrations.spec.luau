--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")

local function makeTests(): { [string]: () -> () }
	local Migrations = loadShared("Logic/Migrations")
	local MigrationSteps = loadShared("Logic/MigrationSteps")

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
			local d: any = { version = 1 }
			local ok = Migrations.migrate(d, steps, 3)
			expect.eq(ok, true, "ok")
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
		["v1 -> v2 adds the starter P9 rounds"] = function()
			local d: any = { version = 1, cash = 5 }
			local ok = Migrations.migrate(d, MigrationSteps, 2)
			expect.eq(ok, true, "ok")
			expect.eq(d.version, 2, "version")
			expect.deepEq(d.ammo, { P9 = 48 })
			expect.eq(d.cash, 5, "cash untouched")
		end,
		["v1 -> v2 keeps ammo that is already there"] = function()
			local d: any = { version = 1, ammo = { P9 = 3 } }
			Migrations.migrate(d, MigrationSteps, 2)
			expect.deepEq(d.ammo, { P9 = 3 })
		end,
		["v2 -> v3 puts owned weapons on the wheel in shop order"] = function()
			local d: any = {
				version = 2,
				cash = 777,
				bagTier = 2,
				ammo = { P9 = 3, MX = 40 },
				ownedWeapons = { K7 = true, P9 = true, MX = true, FRAG = false },
			}
			local ok = Migrations.migrate(d, MigrationSteps, 3)
			expect.eq(ok, true, "ok")
			expect.eq(d.version, 3, "version")
			expect.deepEq(d.inventory, {
				w1 = { id = "P9", n = 1 },
				w2 = { id = "MX", n = 1 },
				w3 = { id = "K7", n = 1 },
				back = { id = "bag2", n = 1 },
			})
			expect.eq(d.cash, 777, "cash untouched")
			expect.eq(d.bagTier, 2, "bagTier untouched")
			expect.deepEq(d.ammo, { P9 = 3, MX = 40 })
			expect.deepEq(d.ownedWeapons, { K7 = true, P9 = true, MX = true, FRAG = false })
		end,
		["v1 -> v3 runs both steps, and an existing inventory stays"] = function()
			local d: any = { version = 1, ownedWeapons = { P9 = true } }
			expect.eq(Migrations.migrate(d, MigrationSteps, 3), true, "ok")
			expect.eq(d.inventory.w1.id, "P9", "wheel")
			local kept: any = { version = 2, ownedWeapons = { P9 = true }, inventory = { b4 = { id = "bar", n = 2 } } }
			Migrations.migrate(kept, MigrationSteps, 3)
			expect.deepEq(kept.inventory, { b4 = { id = "bar", n = 2 } })
		end,
		["v4 -> v5 drops ranks, XP and made-up characters"] = function()
			local d: any = { version = 4, xp = 900, rank = 4, cash = 5, look = { Hat = "cap" }, lookDone = true }
			expect.eq(Migrations.migrate(d, MigrationSteps, 5), true, "ok")
			expect.deepEq(d, { version = 5, cash = 5, look = {} }, "everybody is their own avatar again")
		end,
	}
end

return makeTests()
