--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local Random = require("./Random")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3

local function makeTests(): { [string]: () -> () }
	local Config = loadShared("Config/Weapons")
	local Weapons = loadShared("Logic/Weapons")

	return {
		["fire interval comes from rpm"] = function()
			expect.eq(Weapons.interval(Config.list.P9), 0.2)
			expect.eq(Weapons.interval(Config.list.MX), 0.08)
		end,
		["headshots do 1.5x"] = function()
			expect.eq(Weapons.damageFor(Config.list.P9, false), 18)
			expect.eq(Weapons.damageFor(Config.list.P9, true), 27)
		end,
		["armor soaks damage first"] = function()
			local hp, left = Weapons.applyArmor(18, 50)
			expect.eq(hp, 0, "hp")
			expect.eq(left, 32, "armor")
			hp, left = Weapons.applyArmor(27, 10)
			expect.eq(hp, 17, "hp through")
			expect.eq(left, 0, "armor gone")
			hp, left = Weapons.applyArmor(12, 0)
			expect.eq(hp, 12, "no armor")
		end,
		["pellets stay inside the cone"] = function()
			local dir = Vector3.new(1, 0.2, -0.5).Unit
			local dirs = Weapons.spread(dir, 8, 5, Random.new(7))
			expect.eq(#dirs, 8, "count")
			for _, d in dirs do
				expect.truthy(math.abs(d.Magnitude - 1) < 1e-6, "unit")
				expect.truthy(math.deg(math.acos(math.clamp(d:Dot(dir), -1, 1))) <= 5.0001, "inside 5 degrees")
			end
		end,
		["spread is repeatable for a seed"] = function()
			local a = Weapons.spread(Vector3.new(0, 0, 1), 3, 5, Random.new(42))
			local b = Weapons.spread(Vector3.new(0, 0, 1), 3, 5, Random.new(42))
			for i = 1, 3 do
				expect.truthy((a[i] - b[i]).Magnitude < 1e-9, "same")
			end
		end,
		["cash is all it takes to buy a gun"] = function()
			local mx = Config.list.MX
			expect.eq((Weapons.canBuy(mx, false, mx.price)), true)
			expect.eq(select(2, Weapons.canBuy(mx, false, mx.price - 1)), "not enough cash")
			expect.eq(select(2, Weapons.canBuy(Config.list.P9, true, 0)), "already owned")
			for id, def in Config.list do
				expect.eq((def :: any).rank, nil, id .. " has no rank: the game has none")
			end
			expect.truthy(Config.list.MINI.price >= 300000 and Config.list.K7.price >= 80000, "good guns are expensive")
		end,
		["police-only weapons are not sold at the counter"] = function()
			local ok, reason = Weapons.canBuy(Config.list.STUN, 1, false, 100000)
			expect.falsy(ok)
			expect.eq(reason, "not sold here")
		end,
		["ammo purchases stop at the cap"] = function()
			local add, cost = Weapons.ammoPurchase(30, 48)
			expect.eq(add, 30)
			expect.eq(cost, 60)
			add, cost = Weapons.ammoPurchase(100, 950)
			expect.eq(add, 49)
			expect.eq(cost, 98)
		end,
		["grenades refill at their own price and cap"] = function()
			local add, cost = Weapons.ammoPurchase(3, 1, Config.list.FRAG)
			expect.eq(add, 3)
			expect.eq(cost, 900)
			add, cost = Weapons.ammoPurchase(3, 4, Config.list.FRAG)
			expect.eq(add, 1, "capped at 5")
			expect.eq(cost, 300)
			add = Weapons.ammoPurchase(100, 0, Config.list.MX)
			expect.eq(add, 100, "guns keep the round price and cap")
		end,
		["every weapon has one of the known classes"] = function()
			local classes = { "pistol", "revolver", "rifle", "sniper", "shotgun", "grenade" }
			for id, def in Config.list do
				expect.eq(def.id, id, id .. ".id")
				expect.truthy(#id <= 8, id .. " fits the 8-byte remote id")
				expect.truthy(table.find(classes, def.class) ~= nil, id .. ".class " .. tostring(def.class))
			end
		end,
		["long classes are rifle, sniper and shotgun"] = function()
			expect.deepEq(Config.longClasses, { rifle = true, sniper = true, shotgun = true })
			expect.eq(Config.list.MX.class, "rifle")
			expect.eq(Config.list.K7.class, "rifle")
			expect.eq(Config.list.SR1.class, "sniper")
			expect.eq(Config.list.R12.class, "shotgun")
			expect.eq(Config.list.P9.class, "pistol")
			expect.eq(Config.list.RV6.class, "revolver")
			expect.eq(Config.list.FRAG.class, "grenade")
		end,
		["the shop sells every gun that is not police kit, shelf by shelf"] = function()
			local shelf: { [string]: number } = {}
			for i, k in Config.kinds do
				shelf[k.id] = i
			end
			local listed, last = 0, 0
			for _, id in Config.order do
				local at = shelf[Config.list[id].kind]
				expect.truthy(at ~= nil and at >= last, id .. " stands on its shelf")
				last = at
				listed += 1
			end
			for id, def in Config.list do
				expect.eq(table.find(Config.order, id) ~= nil, def.policeOnly ~= true, id)
			end
			expect.truthy(listed >= 35, "lots and lots of guns")
			expect.eq((Weapons.canBuy(Config.list.RV6, false, Config.list.RV6.price)), true)
			expect.eq(select(2, Weapons.canBuy(Config.list.STUN, false, 1e9)), "not sold here")
		end,
		["only grenades carry grenade numbers and only the sniper a scope"] = function()
			for id, def in Config.list do
				expect.eq(def.grenade ~= nil, def.class == "grenade", id .. ".grenade")
				expect.eq(def.scope ~= nil, def.class == "sniper", id .. ".scope")
			end
			local g = Config.list.FRAG.grenade
			expect.truthy(g.speed > 0 and g.radius > 0 and g.fuse >= 0, "FRAG numbers")
			expect.truthy(g.fuse < g.maxFlight, "the fuse is shorter than the flight cap")
			expect.deepEq(Config.list.SR1.scope, { 25, 9 })
		end,
		["the first carried long gun not in the hands is slung"] = function()
			expect.eq(Weapons.slungId({ MX = true, K7 = true }, nil), "MX")
			expect.eq(Weapons.slungId({ MX = true, K7 = true }, "MX"), "K7")
			expect.eq(Weapons.slungId({ SR1 = true, R12 = true }, "P9"), "R12")
			expect.eq(Weapons.slungId({ SR1 = true }, "SR1"), nil)
			expect.eq(Weapons.slungId({ P9 = true, RV6 = true, FRAG = true }, nil), nil)
		end,
	}
end

return makeTests()
