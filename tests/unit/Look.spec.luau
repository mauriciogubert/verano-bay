--!nonstrict
local expect = require("./expect")
local loadShared = require("./loadShared")
local Random = require("./Random")

local function makeTests(): { [string]: () -> () }
	local Look = loadShared("Logic/Look")
	local Heat = loadShared("Logic/Heat")
	local function yes()
		return true
	end
	return {
		["a look survives the trip"] = function()
			for seed = 1, 20 do
				local look = Look.random(Random.new(seed))
				look.skin = nil
				expect.deepEq(Look.decode(Look.encode(look)), look)
			end
			expect.eq(Look.decode("nonsense"), nil)
		end,
		["there is plenty of everything"] = function()
			local keys = {}
			for _, kind in Look.KINDS do
				expect.eq(#Look.catalog(kind) >= 25, true, kind)
				for _, item in Look.catalog(kind) do
					expect.eq(Look.kindOf(item.key), kind)
					expect.eq(keys[item.key], nil, "one key, one thing")
					keys[item.key] = true
				end
			end
		end,
		["hair has one of the colors, or its own paint"] = function()
			local colors = loadShared("Config/HairColors")
			expect.eq(Look.clean({}, yes).tint, colors.DEFAULT)
			expect.eq(Look.clean({ tint = "#ff00ff" }, yes).tint, colors.DEFAULT)
			expect.eq(Look.clean({ tint = colors.LIST[9] }, yes).tint, colors.LIST[9])
			expect.eq(Look.clean({ tint = colors.OWN }, yes).tint, colors.OWN)
			for _, tint in colors.NATURAL do
				expect.eq(table.find(colors.LIST, tint) ~= nil, true)
			end
			for key in colors.twins do
				expect.eq(Look.kindOf(key) ~= nil, true, "a twin is still a thing somebody can own")
			end
		end,
		["the longest look fits through the remote"] = function()
			local look = { tint = "#4a3022" }
			for _, kind in Look.KINDS do
				look[kind] = "#1234567890123456"
			end
			expect.eq(#Look.encode(look) <= 320, true)
		end,
		["clean drops what is not theirs and what does not belong"] = function()
			local shirt, hat = Look.catalog("Shirt")[2].key, Look.catalog("Hat")[1].key
			local look = Look.clean(
				{ Shirt = shirt, Pants = hat, Hat = hat, Hair = 4, Back = Look.NONE, Face = Look.NONE },
				function(key)
					return key ~= hat
				end
			)
			expect.eq(look.Shirt, shirt)
			expect.eq(look.Pants, nil)
			expect.eq(look.Hat, nil)
			expect.eq(look.Hair, nil)
			expect.eq(look.Back, Look.NONE, "nothing there, on purpose")
			expect.eq(look.Face, nil, "nobody is without a face")
			expect.eq(Look.clean(nil, yes).Shirt, nil, "their own")
		end,
		["uniforms are not offered"] = function()
			for _, item in Look.catalog("Shirt") do
				expect.eq(item.key ~= "officer" and item.key ~= "inmate", true)
			end
		end,
		["items bought by id are known by the customs list only"] = function()
			local customs = { ["#55"] = { k = "Hat", n = "Crown" } }
			expect.eq(Look.clean({ Hat = "#55" }, yes, customs).Hat, "#55")
			expect.eq(Look.clean({ Hat = "#56" }, yes, customs).Hat, nil)
			expect.eq(Look.clean({ Shirt = "#55" }, yes, customs).Shirt, nil)
			expect.eq(Look.idOf("#55"), 55)
		end,
		["police know a car, clothes and a face"] = function()
			local car, other = {}, {}
			local known = { dress = "a", face = true, car = car }
			local function now(dress, masked, inCar)
				return { dress = dress, masked = masked, car = inCar }
			end
			expect.eq(Heat.recognised(known, now("a", false, nil)), true)
			expect.eq(Heat.recognised(known, now("b", false, nil)), true, "the face")
			expect.eq(Heat.recognised(known, now("b", true, nil)), false)
			expect.eq(Heat.recognised(known, now("b", true, car)), true, "the car")
			expect.eq(Heat.recognised(known, now("a", false, other)), false, "they look at the car")
			expect.eq(Heat.recognised({ face = false }, now("a", false, nil)), true, "nothing known yet")
			expect.eq(Heat.lostFactor(known, now("a", false, car)), 1)
			expect.eq(
				Heat.lostFactor(known, now("b", true, other)) > Heat.lostFactor(known, now("b", false, car)),
				true
			)
		end,
	}
end

return makeTests()
